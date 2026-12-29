package bill

import (
	"backend/pkg/models"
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

func (f *fakeExchangeRateProvider) LatestUSD(_ context.Context, _ string) (models.ExchangeRateQuote, error) {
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
	updatedShareName string
	updatedSharePaid bool
	updatedBillID    uint
	updatedItemID    uint
	updatedItems     []models.ItemAssignment
	updatedBatch     []ItemAssignmentsUpdate
	assignmentErr    error
	deletedID        uint
	claimedName      string
	claimedSplitWays *int
	splitUnclaimedBy []string
}

func newMockRepo() *mockBillRepository {
	return &mockBillRepository{
		bills: make(map[uint]*models.Bill),
	}
}

func (m *mockBillRepository) Create(bill *models.Bill) error {
	if m.createErr != nil {
		return m.createErr
	}
	bill.ID = uint(len(m.bills) + 1)
	m.bills[bill.ID] = bill
	return nil
}

func (m *mockBillRepository) GetById(id uint) (*models.Bill, error) {
	if m.getByIdErr != nil {
		return nil, m.getByIdErr
	}
	bill, ok := m.bills[id]
	if !ok {
		return nil, errors.New("record not found")
	}
	return bill, nil
}

func (m *mockBillRepository) UpdatePersonSharePaid(billID uint, personName string, paid bool) error {
	m.updatedShareBill = billID
	m.updatedShareName = personName
	m.updatedSharePaid = paid
	return m.updateSharePaidErr
}

func (m *mockBillRepository) UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, _ *time.Time) error {
	m.updatedBillID = billID
	m.updatedItemID = itemID
	m.updatedItems = assignments
	return m.assignmentErr
}

func (m *mockBillRepository) UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error {
	m.updatedBillID = billID
	m.updatedBatch = updates
	return m.assignmentErr
}

func (m *mockBillRepository) Delete(id uint) error {
	m.deletedID = id
	delete(m.bills, id)
	return nil
}

func (m *mockBillRepository) ToggleItemClaim(billID uint, itemID uint, personName string, splitWays *int, _ bool) error {
	m.updatedBillID = billID
	m.updatedItemID = itemID
	m.claimedName = personName
	m.claimedSplitWays = splitWays
	return m.assignmentErr
}

func (m *mockBillRepository) SplitUnclaimed(billID uint, participants []string) error {
	m.updatedBillID = billID
	m.splitUnclaimedBy = participants
	return nil
}

// ── Tests ───────────────────────────────────────────────────────

func TestUpdatePersonSharePaid_Success(t *testing.T) {
	repo := newMockRepo()
	svc := NewBillService(repo)

	err := svc.UpdatePersonSharePaid(27, "Alex", true)
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if repo.updatedShareBill != 27 || repo.updatedShareName != "Alex" {
		t.Errorf("unexpected share identity: bill=%d person=%q", repo.updatedShareBill, repo.updatedShareName)
	}
	if !repo.updatedSharePaid {
		t.Error("expected paid to be true")
	}
}

func TestUpdatePersonSharePaid_Error(t *testing.T) {
	repo := newMockRepo()
	repo.updateSharePaidErr = errors.New("db error")
	svc := NewBillService(repo)

	err := svc.UpdatePersonSharePaid(27, "Alex", true)
	if err == nil {
		t.Fatal("expected error, got nil")
	}
}

func TestUpdateItemAssignmentsBatch_PassesAllItemsTogether(t *testing.T) {
	repo := newMockRepo()
	svc := NewBillService(repo)
	updates := []ItemAssignmentsUpdate{
		{ItemID: 8, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100}}},
		{ItemID: 9, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100}}},
	}

	if err := svc.UpdateItemAssignmentsBatch(33, updates); err != nil {
		t.Fatalf("expected batch update success, got %v", err)
	}
	if repo.updatedBillID != 33 || len(repo.updatedBatch) != 2 {
		t.Fatalf("unexpected batch write: bill=%d updates=%#v", repo.updatedBillID, repo.updatedBatch)
	}
}

func TestBuildLazyPersonShares_KeepEarlierSharesStableAsItemsAreClaimed(t *testing.T) {
	bill := &models.Bill{
		ID:        42,
		Subtotal:  30,
		Tax:       3,
		TipAmount: 6,
		Items: []models.BillItem{
			{ID: 1, Price: 10, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100}}},
		},
	}
	firstClaim := BuildLazyPersonShares(bill)
	if len(firstClaim) != 1 {
		t.Fatalf("expected one initial share, got %d", len(firstClaim))
	}

	bill.Items = append(bill.Items, models.BillItem{
		ID: 2, Price: 20,
		Assignments: []models.ItemAssignment{{PersonName: "Bob", Percentage: 100}},
	})
	allClaims := BuildLazyPersonShares(bill)
	var alex *models.PersonShare
	for i := range allClaims {
		if allClaims[i].PersonName == "Alex" {
			alex = &allClaims[i]
		}
	}
	if alex == nil {
		t.Fatal("expected Alex's share to remain present")
	}
	if alex.TaxShare != firstClaim[0].TaxShare || alex.TipShare != firstClaim[0].TipShare || alex.Total != firstClaim[0].Total {
		t.Fatalf("Alex's due changed after Bob claimed an item: before=%+v after=%+v", firstClaim[0], *alex)
	}
}

func TestCreateBill_FreezesLatestDailyConversion(t *testing.T) {
	repo := newMockRepo()
	provider := &fakeExchangeRateProvider{quote: models.ExchangeRateQuote{
		Base: "EUR", Quote: "USD", Rate: 1.1652, Date: "2026-08-29", Source: "frankfurter-v2-blended",
	}}
	svc := NewBillService(repo, provider)
	b := &models.Bill{CurrencyCode: "eur", Total: 85.82}

	err := svc.CreateBill(context.Background(), b)
	if err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if b.CurrencyCode != "EUR" || b.USDExchangeRate != 1.1652 || b.ExchangeRateDate != "2026-08-29" || b.ExchangeRateSource != "frankfurter-v2-blended" {
		t.Fatalf("unexpected frozen conversion: %+v", b)
	}
	if b.USDTotal != 100.00 {
		t.Fatalf("expected converted USD total 100.00, got %.2f", b.USDTotal)
	}
	if b.ID == 0 {
		t.Fatal("expected bill to be persisted")
	}
}

func TestCreateBill_ProviderFailureDoesNotPersistForeignCurrencyBill(t *testing.T) {
	repo := newMockRepo()
	provider := &fakeExchangeRateProvider{err: errors.New("provider unavailable")}
	svc := NewBillService(repo, provider)
	b := &models.Bill{CurrencyCode: "CAD", Total: 25}

	if err := svc.CreateBill(context.Background(), b); err == nil {
		t.Fatal("expected explicit exchange-rate error")
	}
	if len(repo.bills) != 0 {
		t.Fatal("foreign-currency bill must not be persisted without a verified rate")
	}
}

func TestCreateBill_RejectsMalformedCurrencyWithoutCallingProvider(t *testing.T) {
	repo := newMockRepo()
	provider := &fakeExchangeRateProvider{quote: models.ExchangeRateQuote{
		Base: "12A", Quote: "USD", Rate: 2, Date: "2026-08-29", Source: "unexpected",
	}}
	svc := NewBillService(repo, provider)
	b := &models.Bill{CurrencyCode: "12A", Total: 25}

	if err := svc.CreateBill(context.Background(), b); !errors.Is(err, ErrInvalidCurrency) {
		t.Fatalf("expected invalid currency error, got %v", err)
	}
	if len(repo.bills) != 0 {
		t.Fatal("invalid currency bill must not be persisted")
	}
	if provider.calls != 0 {
		t.Fatalf("invalid currency reached provider %d time(s)", provider.calls)
	}
}

func TestCreateBill_AllowsPeruvianSolPEN(t *testing.T) {
	repo := newMockRepo()
	provider := &fakeExchangeRateProvider{quote: models.ExchangeRateQuote{
		Base: "PEN", Quote: "USD", Rate: 0.28, Date: "2026-12-28", Source: "frankfurter-v2-blended",
	}}
	svc := NewBillService(repo, provider)
	b := &models.Bill{CurrencyCode: "pen", Total: 100}

	if err := svc.CreateBill(context.Background(), b); err != nil {
		t.Fatalf("expected PEN to be supported, got %v", err)
	}
	if b.CurrencyCode != "PEN" || b.USDTotal != 28 {
		t.Fatalf("unexpected PEN conversion: %+v", b)
	}
	if b.ExpiresAt == nil {
		t.Fatal("expected 60-day ExpiresAt to be set on new bill")
	}
}

func TestCreateBill_LegacyUSDUsesStableIdentityConversion(t *testing.T) {
	repo := newMockRepo()
	svc := NewBillService(repo, nil)
	b := &models.Bill{Total: 42.37}

	if err := svc.CreateBill(context.Background(), b); err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if b.CurrencyCode != "USD" || b.USDExchangeRate != 1 || b.USDTotal != 42.37 {
		t.Fatalf("unexpected USD defaults: %+v", b)
	}
}

func TestCreateBill_LazyModePreservesItemsAndRecomputesPaidHostShare(t *testing.T) {
	repo := newMockRepo()
	svc := NewBillService(repo, nil)
	b := &models.Bill{
		LazyMode:  true,
		Subtotal:  152.60,
		Tax:       15.26,
		TipAmount: 27.468,
		Total:     195.328,
		Items: []models.BillItem{
			{Name: "COKE", Price: 4.25},
			{
				Name:  "FRIES",
				Price: 6.00,
				Assignments: []models.ItemAssignment{
					{PersonName: "Gurj", Percentage: 100},
				},
			},
			{
				Name:  "BACON BURGER SOLO",
				Price: 8.65,
				Assignments: []models.ItemAssignment{
					{PersonName: "Gurj", Percentage: 100},
				},
			},
		},
		PersonShares: []models.PersonShare{
			{PersonName: "Gurj", Paid: true},
		},
	}

	if err := svc.CreateBill(context.Background(), b); err != nil {
		t.Fatalf("expected no error, got %v", err)
	}
	if len(b.Items) != 3 {
		t.Fatalf("expected all 3 items preserved, got %d", len(b.Items))
	}
	if b.TipAmount != 27.47 || b.Total != 195.33 || b.USDTotal != 195.33 {
		t.Fatalf("expected rounded totals (tip=27.47, total=195.33), got tip=%.4f total=%.4f usd=%.4f", b.TipAmount, b.Total, b.USDTotal)
	}
	if len(b.PersonShares) != 1 {
		t.Fatalf("expected 1 recomputed person share, got %d", len(b.PersonShares))
	}
	share := b.PersonShares[0]
	if share.PersonName != "Gurj" || !share.Paid {
		t.Fatalf("expected Gurj paid=true, got %+v", share)
	}
	if share.Subtotal != 14.65 || share.TaxShare != 1.47 || share.TipShare != 2.64 || share.Total != 18.76 {
		t.Fatalf("unexpected share math: %+v", share)
	}
}
