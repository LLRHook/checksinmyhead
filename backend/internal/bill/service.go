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
)

var currencyCodePattern = regexp.MustCompile(`^[A-Z]{3}$`)

var supportedCurrencyCodes = map[string]struct{}{
	"USD": {},
	"EUR": {},
	"GBP": {},
	"CAD": {},
	"AUD": {},
	"MXN": {},
	"BRL": {},
	"JPY": {},
	"CNY": {},
	"INR": {},
	"CHF": {},
}

type ExchangeRateProvider interface {
	LatestUSD(ctx context.Context, currency string) (models.ExchangeRateQuote, error)
}

type BillService interface {
	CreateBill(ctx context.Context, bill *models.Bill) error
	GetUSDExchangeRate(ctx context.Context, currency string) (models.ExchangeRateQuote, error)
	GetBill(id uint) (bill *models.Bill, err error)
	UpdatePersonSharePaid(billID uint, personName string, paid bool) error
	UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error
	UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error
}

type billService struct {
	repo         BillRepository
	rateProvider ExchangeRateProvider
}

func roundCents(value float64) float64 {
	return math.Round(value*100) / 100
}

func (b *billService) CreateBill(ctx context.Context, bill *models.Bill) error {
	quote, err := b.GetUSDExchangeRate(ctx, bill.CurrencyCode)
	if err != nil {
		return err
	}
	bill.Subtotal = roundCents(bill.Subtotal)
	bill.Tax = roundCents(bill.Tax)
	bill.TipAmount = roundCents(bill.TipAmount)
	bill.Total = roundCents(bill.Total)
	bill.CurrencyCode = quote.Base
	bill.USDExchangeRate = quote.Rate
	bill.ExchangeRateDate = quote.Date
	bill.ExchangeRateSource = quote.Source
	bill.USDTotal = roundCents(bill.Total * quote.Rate)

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
	currency = strings.ToUpper(strings.TrimSpace(currency))
	if currency == "" {
		currency = "USD"
	}
	if !currencyCodePattern.MatchString(currency) {
		return models.ExchangeRateQuote{}, ErrInvalidCurrency
	}
	if _, supported := supportedCurrencyCodes[currency]; !supported {
		return models.ExchangeRateQuote{}, ErrInvalidCurrency
	}
	if currency == "USD" {
		return models.ExchangeRateQuote{Base: "USD", Quote: "USD", Rate: 1, Source: "native-usd"}, nil
	}
	if b.rateProvider == nil {
		return models.ExchangeRateQuote{}, ErrExchangeRateUnavailable
	}
	quote, err := b.rateProvider.LatestUSD(ctx, currency)
	if err != nil {
		return models.ExchangeRateQuote{}, fmt.Errorf("%w: %v", ErrExchangeRateUnavailable, err)
	}
	if quote.Base != currency || quote.Quote != "USD" || quote.Date == "" || quote.Source == "" || quote.Rate <= 0 || math.IsNaN(quote.Rate) || math.IsInf(quote.Rate, 0) {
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

func (b *billService) UpdatePersonSharePaid(billID uint, personName string, paid bool) error {
	return b.repo.UpdatePersonSharePaid(billID, personName, paid)
}

func (b *billService) UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error {
	return b.repo.UpdateItemAssignments(billID, itemID, assignments, expectedUpdatedAt)
}

func (b *billService) UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error {
	return b.repo.UpdateItemAssignmentsBatch(billID, updates)
}

func NewBillService(repo BillRepository, providers ...ExchangeRateProvider) BillService {
	var provider ExchangeRateProvider
	if len(providers) > 0 {
		provider = providers[0]
	}
	return &billService{repo: repo, rateProvider: provider}
}
