package bill

import (
	"backend/pkg/models"
	"context"
	"errors"
	"fmt"
	"math"
	"regexp"
	"strings"
	"time"
)

var (
	ErrInvalidCurrency         = errors.New("invalid currency code")
	ErrExchangeRateUnavailable = errors.New("exchange rate unavailable")
	ErrAssignmentConflict      = errors.New("item changed; refresh and try again")
	ErrItemAlreadyPaid         = errors.New("item belongs to a paid share")
	ErrPersonShareNotFound     = errors.New("person share not found")
	ErrNoParticipants          = errors.New("at least one participant required")
)

var currencyCodePattern = regexp.MustCompile(`^[A-Z]{3}$`)

type ExchangeRateProvider interface {
	LatestUSD(ctx context.Context, currency string) (models.ExchangeRateQuote, error)
}

type PairExchangeRateProvider interface {
	ExchangeRateProvider
	LatestRate(ctx context.Context, base, quote string) (models.ExchangeRateQuote, error)
}

type BillService interface {
	CreateBill(ctx context.Context, bill *models.Bill) error
	GetUSDExchangeRate(ctx context.Context, currency string) (models.ExchangeRateQuote, error)
	GetExchangeRate(ctx context.Context, base, quote string) (models.ExchangeRateQuote, error)
	GetBill(id uint) (bill *models.Bill, err error)
	DeleteBill(id uint) error
	UpdatePersonSharePaid(billID uint, personName string, paid bool) error
	UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error
	UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error
	ToggleItemClaim(billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error
	SplitUnclaimed(billID uint, participants []string) error
}

type billService struct {
	repo         BillRepository
	rateProvider ExchangeRateProvider
}

func (b *billService) CreateBill(ctx context.Context, bill *models.Bill) error {
	quote, err := b.GetUSDExchangeRate(ctx, bill.CurrencyCode)
	if err != nil {
		return err
	}
	bill.Subtotal = models.RoundCurrency(bill.Subtotal, quote.Base)
	bill.Tax = models.RoundCurrency(bill.Tax, quote.Base)
	bill.ServiceCharge = models.RoundCurrency(bill.ServiceCharge, quote.Base)
	bill.TipAmount = models.RoundCurrency(bill.TipAmount, quote.Base)
	bill.Total = models.RoundCurrency(bill.Total, quote.Base)
	bill.CurrencyCode = quote.Base
	bill.USDExchangeRate = quote.Rate
	bill.ExchangeRateDate = quote.Date
	bill.ExchangeRateSource = quote.Source
	bill.USDTotal = models.RoundCurrency(bill.Total*quote.Rate, "USD")

	for i := range bill.Items {
		bill.Items[i].SplitWays = models.NormalizeSplitWays(bill.Items[i].SplitWays)
	}

	if bill.ExpiresAt == nil {
		expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
		bill.ExpiresAt = &expires
	}

	if bill.LazyMode && hasItemAssignments(bill.Items) {
		paidByName := make(map[string]bool, len(bill.PersonShares))
		for _, share := range bill.PersonShares {
			key := strings.ToLower(strings.TrimSpace(share.PersonName))
			if key != "" && share.Paid {
				paidByName[key] = true
			}
		}
		shares := BuildLazyPersonShares(bill)
		for i := range shares {
			shares[i].Paid = paidByName[strings.ToLower(strings.TrimSpace(shares[i].PersonName))]
		}
		bill.PersonShares = shares
	}

	return b.repo.Create(bill)
}

func hasItemAssignments(items []models.BillItem) bool {
	for _, item := range items {
		if len(item.Assignments) > 0 {
			return true
		}
	}
	return false
}

func (b *billService) GetUSDExchangeRate(ctx context.Context, currency string) (models.ExchangeRateQuote, error) {
	return b.GetExchangeRate(ctx, currency, "USD")
}

func (b *billService) GetExchangeRate(ctx context.Context, base, quoteCurrency string) (models.ExchangeRateQuote, error) {
	base = strings.ToUpper(strings.TrimSpace(base))
	quoteCurrency = strings.ToUpper(strings.TrimSpace(quoteCurrency))
	if base == "" {
		base = "USD"
	}
	if quoteCurrency == "" {
		quoteCurrency = "USD"
	}
	if !currencyCodePattern.MatchString(base) || !currencyCodePattern.MatchString(quoteCurrency) {
		return models.ExchangeRateQuote{}, ErrInvalidCurrency
	}
	if base == quoteCurrency {
		return models.ExchangeRateQuote{
			Base:   base,
			Quote:  quoteCurrency,
			Rate:   1,
			Date:   time.Now().UTC().Format("2006-01-02"),
			Source: "same-currency",
		}, nil
	}
	if b.rateProvider == nil {
		return models.ExchangeRateQuote{}, ErrExchangeRateUnavailable
	}

	var quote models.ExchangeRateQuote
	var err error
	if pairProvider, ok := b.rateProvider.(PairExchangeRateProvider); ok {
		quote, err = pairProvider.LatestRate(ctx, base, quoteCurrency)
	} else if quoteCurrency == "USD" {
		quote, err = b.rateProvider.LatestUSD(ctx, base)
	} else {
		return models.ExchangeRateQuote{}, ErrExchangeRateUnavailable
	}
	if err != nil {
		return models.ExchangeRateQuote{}, fmt.Errorf("%w: %v", ErrExchangeRateUnavailable, err)
	}
	if quote.Base != base || quote.Quote != quoteCurrency || quote.Date == "" || quote.Source == "" || quote.Rate <= 0 || math.IsNaN(quote.Rate) || math.IsInf(quote.Rate, 0) {
		return models.ExchangeRateQuote{}, ErrExchangeRateUnavailable
	}
	return quote, nil
}

func (b *billService) GetBill(id uint) (bill *models.Bill, err error) {
	bill, err = b.repo.GetById(id)
	if err == nil {
		bill.NormalizeCurrency()
	}
	return bill, err
}

func (b *billService) DeleteBill(id uint) error {
	return b.repo.Delete(id)
}

func (b *billService) UpdatePersonSharePaid(billID uint, personName string, paid bool) error {
	return b.repo.UpdatePersonSharePaid(billID, personName, paid)
}

func (b *billService) UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error {
	return b.repo.UpdateItemAssignments(billID, itemID, assignments, expectedUpdatedAt)
}

func (b *billService) UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error {
	return b.repo.UpdateItemAssignmentsBatch(billID, updates)
}

func (b *billService) ToggleItemClaim(billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error {
	return b.repo.ToggleItemClaim(billID, itemID, personName, splitWays, setSplitOnly)
}

func (b *billService) SplitUnclaimed(billID uint, participants []string) error {
	return b.repo.SplitUnclaimed(billID, participants)
}

func NewBillService(repo BillRepository, providers ...ExchangeRateProvider) BillService {
	var provider ExchangeRateProvider
	if len(providers) > 0 {
		provider = providers[0]
	}
	return &billService{repo: repo, rateProvider: provider}
}
