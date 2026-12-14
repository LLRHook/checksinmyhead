package bill

import (
	"backend/pkg/models"
	"backend/pkg/mutation"
	"context"
	"errors"
	"testing"
	"time"
)

type fakeExchangeRateProvider struct {
	quote models.ExchangeRateQuote
	err   error
	calls int
}

func (f *fakeExchangeRateProvider) Latest(_ context.Context, _, _ string) (models.ExchangeRateQuote, error) {
	f.calls++
	return f.quote, f.err
}

// ── Mock BillRepository ─────────────────────────────────────────

type mockBillRepository struct {
	bills map[uint]*models.Bill

	createErr          error
	getByIdErr         error
	updateSharePaidErr error

	updatedShareBill uint
	updatedShareID   uint
	updatedSharePaid bool
	updatedBillID    uint
	updatedItemID    uint
	updatedItems     []models.ItemAssignment
	updatedBatch     []ItemAssignmentsUpdate
	assignmentErr    error
}

func newMockRepo() *mockBillRepository {
	return &mockBillRepository{
		bills: make(map[uint]*models.Bill),
	}
}

func (m *mockBillRepository) Create(_ context.Context, c CreationInsert) (CreationRecord, error) {
	if m.createErr != nil {
		return CreationRecord{}, m.createErr
	}
	bill := c.Bill
	bill.ID = uint(len(m.bills) + 1)
	if c.Replay != nil {
		bill.CreationKeyDigest = append([]byte(nil), c.Replay.KeyDigest[:]...)
		bill.CreationFingerprint = append([]byte(nil), c.Replay.Fingerprint[:]...)
		v := c.Replay.Version
		bill.CreationFingerprintVersion = &v
	}
	m.bills[bill.ID] = bill
	return creationRow{ID: bill.ID, AccessToken: bill.AccessToken, CurrencyCode: bill.CurrencyCode, USDExchangeRate: bill.USDExchangeRate, USDTotal: bill.USDTotal, ExchangeRateDate: bill.ExchangeRateDate, ExchangeRateSource: bill.ExchangeRateSource, CreationFingerprint: bill.CreationFingerprint, CreationFingerprintVersion: bill.CreationFingerprintVersion}.record(), nil
}
func (m *mockBillRepository) LookupCreation(_ context.Context, digest [32]byte) (*CreationRecord, error) {
	for _, v := range m.bills {
		if string(v.CreationKeyDigest) == string(digest[:]) {
			r := creationRow{ID: v.ID, AccessToken: v.AccessToken, CurrencyCode: v.CurrencyCode, USDExchangeRate: v.USDExchangeRate, USDTotal: v.USDTotal, ExchangeRateDate: v.ExchangeRateDate, ExchangeRateSource: v.ExchangeRateSource, CreationFingerprint: v.CreationFingerprint, CreationFingerprintVersion: v.CreationFingerprintVersion}.record()
			return &r, nil
		}
	}
	return nil, nil
}

func (m *mockBillRepository) GetById(id uint) (*models.Bill, error) {
	if m.getByIdErr != nil {
		return nil, m.getByIdErr
	}
	bill, ok := m.bills[id]
	if !ok {
		return nil, errors.New("record not found")
	}
	copy := *bill
	return &copy, nil
}

func (m *mockBillRepository) UpdatePersonSharePaid(_ context.Context, c BillSharePaidCommand) error {
	if b, ok := m.bills[c.Access.BillID]; ok && c.Access.BillToken != b.AccessToken {
		return mutation.Forbidden
	}
	m.updatedShareBill = c.Access.BillID
	m.updatedShareID = c.ShareID
	m.updatedSharePaid = c.Paid
	return m.updateSharePaidErr
}
func (m *mockBillRepository) UpdateItemAssignmentsBatch(_ context.Context, c ClaimCommand) error {
	if b, ok := m.bills[c.Access.BillID]; ok {
		if b.AccessToken != c.Access.BillToken {
			return mutation.Forbidden
		}
		if !b.LazyMode || b.TabID != nil {
			return mutation.StandaloneOnly
		}
	}
	m.updatedBillID = c.Access.BillID
	m.updatedBatch = c.Updates
	if len(c.Updates) > 0 {
		m.updatedItemID = c.Updates[0].ItemID
		m.updatedItems = c.Updates[0].Assignments
	}
	return m.assignmentErr
}

// ── Tests ───────────────────────────────────────────────────────

func TestUpdatePersonSharePaidForwardsCommandAndError(t *testing.T) {
	for _, repoErr := range []error{nil, errors.New("db error")} {
		repo := newMockRepo()
		repo.updateSharePaidErr = repoErr
		svc := NewBillService(repo, &fakeExchangeRateProvider{})
		err := svc.UpdatePersonSharePaid(context.Background(), BillSharePaidCommand{Access: BillAccess{BillID: 27, BillToken: "source"}, ShareID: 159, Paid: true})
		if !errors.Is(err, repoErr) || (repoErr != nil) != (err != nil) {
			t.Fatalf("expected %v, got %v", repoErr, err)
		}
		if repo.updatedShareBill != 27 || repo.updatedShareID != 159 || !repo.updatedSharePaid {
			t.Errorf("unexpected share command: bill=%d share=%d paid=%v", repo.updatedShareBill, repo.updatedShareID, repo.updatedSharePaid)
		}
	}
}

func TestCreateBill_FreezesLatestDailyConversion(t *testing.T) {
	repo := newMockRepo()
	provider := &fakeExchangeRateProvider{quote: models.ExchangeRateQuote{RetrievedAt: quoteReceiptTime(),
		Base: "EUR", Quote: "USD", Rate: 1.1652, Date: time.Now().UTC().Format(time.DateOnly), Source: "frankfurter-v2-blended",
	}}
	svc := NewBillService(repo, provider)
	b := &models.Bill{Name: "Cafe", Subtotal: 85.82, CurrencyCode: "eur", Total: 85.82}

	_, err := svc.CreateBill(context.Background(), CreateBillCommand{Content: b})
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	b = repo.bills[1]
	if b.CurrencyCode != "EUR" || b.USDExchangeRate != 1.1652 || b.ExchangeRateDate != provider.quote.Date || b.ExchangeRateSource != "frankfurter-v2-blended" {
		t.Fatalf("unexpected frozen conversion: %+v", b)
	}
	if b.USDTotal != 100.00 {
		t.Fatalf("expected converted USD total 100.00, got %.2f", b.USDTotal)
	}
	if b.ID == 0 {
		t.Fatal("expected bill to be persisted")
	}
}

func TestCreateBill_RejectsUnsupportedCurrencyWithoutCallingProvider(t *testing.T) {
	repo := newMockRepo()
	provider := &fakeExchangeRateProvider{quote: models.ExchangeRateQuote{RetrievedAt: quoteReceiptTime(),
		Base: "ZZZ", Quote: "USD", Rate: 2, Date: time.Now().UTC().Format(time.DateOnly), Source: "unexpected",
	}}
	svc := NewBillService(repo, provider)
	b := &models.Bill{Name: "Cafe", Subtotal: 25, CurrencyCode: "ZZZ", Total: 25}

	if _, err := svc.CreateBill(context.Background(), CreateBillCommand{Content: b}); !errors.Is(err, ErrInvalidCurrency) {
		t.Fatalf("expected unsupported currency error, got %v", err)
	}
	if len(repo.bills) != 0 {
		t.Fatal("unsupported currency bill must not be persisted")
	}
	if provider.calls != 0 {
		t.Fatalf("unsupported currency reached provider %d time(s)", provider.calls)
	}
}
