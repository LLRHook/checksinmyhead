package tab

import (
	"backend/pkg/models"
	"errors"
	"testing"
)

type mockTabRepository struct {
	tabs map[uint]*models.Tab

	createErr     error
	getByIdErr    error
	updateErr     error
	addBillErr    error
	removeBillErr error

	addBillTabID     uint
	addBillBillID    uint
	addBillBillToken string
	removedBillTabID uint
	removedBillID    uint
	deletedTabID     uint
	createdPayments  []models.TabPayment
}

func newMockRepo() *mockTabRepository {
	return &mockTabRepository{
		tabs: make(map[uint]*models.Tab),
	}
}

func (m *mockTabRepository) Create(tab *models.Tab) error {
	if m.createErr != nil {
		return m.createErr
	}
	tab.ID = uint(len(m.tabs) + 1)
	m.tabs[tab.ID] = tab
	return nil
}

func (m *mockTabRepository) GetById(id uint) (*models.Tab, error) {
	if m.getByIdErr != nil {
		return nil, m.getByIdErr
	}
	tab, ok := m.tabs[id]
	if !ok {
		return nil, errors.New("record not found")
	}
	return tab, nil
}

func (m *mockTabRepository) GetAuthById(id uint) (*models.Tab, error) {
	return m.GetById(id)
}

func (m *mockTabRepository) Update(tab *models.Tab) error { return m.updateErr }

func (m *mockTabRepository) Delete(id uint) error {
	m.deletedTabID = id
	delete(m.tabs, id)
	return nil
}

func (m *mockTabRepository) AddBill(tabID uint, billID uint, billToken string) error {
	m.addBillTabID = tabID
	m.addBillBillID = billID
	m.addBillBillToken = billToken
	return m.addBillErr
}

func (m *mockTabRepository) CreateBillInTab(bill *models.Bill) error {
	if bill.TabID != nil {
		if tab, ok := m.tabs[*bill.TabID]; ok {
			bill.ID = uint(len(tab.Bills) + 1)
			tab.Bills = append(tab.Bills, *bill)
		}
	}
	return nil
}

func (m *mockTabRepository) GetBillInTab(tabID uint, billID uint) (*models.Bill, error) {
	if tab, ok := m.tabs[tabID]; ok {
		for i := range tab.Bills {
			if tab.Bills[i].ID == billID {
				return &tab.Bills[i], nil
			}
		}
	}
	return nil, errors.New("bill not found")
}

func (m *mockTabRepository) UpdateBillInTab(_ uint, _ uint, _ map[string]any) error {
	return nil
}

func (m *mockTabRepository) RemoveBill(tabID uint, billID uint) error {
	m.removedBillTabID = tabID
	m.removedBillID = billID
	return m.removeBillErr
}

func (m *mockTabRepository) ToggleBillItemClaim(_ uint, _ uint, _ uint, _ string, _ *int, _ bool) error {
	return nil
}

func (m *mockTabRepository) SplitBillUnclaimed(_ uint, _ uint, _ []string) error {
	return nil
}

func (m *mockTabRepository) CreatePayment(payment *models.TabPayment) error {
	payment.ID = uint(len(m.createdPayments) + 1)
	m.createdPayments = append(m.createdPayments, *payment)
	if tab, ok := m.tabs[payment.TabID]; ok {
		tab.Payments = append(tab.Payments, *payment)
	}
	return nil
}

func (m *mockTabRepository) DeletePayment(tabID uint, paymentID uint) error {
	if tab, ok := m.tabs[tabID]; ok {
		filtered := tab.Payments[:0]
		for _, p := range tab.Payments {
			if p.ID != paymentID {
				filtered = append(filtered, p)
			}
		}
		tab.Payments = filtered
	}
	return nil
}

func TestGetTab_UsesFrozenUSDTotalAndLegacyUSDFallback(t *testing.T) {
	repo := newMockRepo()
	repo.tabs[1] = &models.Tab{
		ID: 1,
		Bills: []models.Bill{
			{ID: 1, CurrencyCode: "EUR", Total: 80, USDExchangeRate: 1.25, USDTotal: 100},
			{ID: 2, Total: 25},
		},
	}

	got, err := NewTabService(repo).GetTab(1)
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if got.TotalAmount != 125 {
		t.Fatalf("expected USD tab total 125, got %.2f", got.TotalAmount)
	}
}

func TestAddBillToTab_AllowsMissingBillTokenForLegacyClients(t *testing.T) {
	repo := newMockRepo()
	svc := NewTabService(repo)

	if err := svc.AddBillToTab(1, 42, ""); err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if repo.addBillBillToken != "" {
		t.Fatalf("expected empty bill token to be forwarded, got %q", repo.addBillBillToken)
	}
}

func TestComputeNetBalances_SingleBill(t *testing.T) {
	tab := &models.Tab{
		ID: 1,
		Bills: []models.Bill{
			{
				ID: 1, Total: 100, PaidByName: "Alice",
				PersonShares: []models.PersonShare{
					{PersonName: "Alice", Total: 30},
					{PersonName: "Bob", Total: 40},
					{PersonName: "Charlie", Total: 30},
				},
			},
		},
	}

	balances := ComputeNetBalances(tab)
	if len(balances) != 2 {
		t.Fatalf("expected 2 balances, got %d: %+v", len(balances), balances)
	}

	balanceMap := make(map[string]float64)
	for _, b := range balances {
		balanceMap[b.From+"→"+b.To] = b.Amount
	}
	if balanceMap["Bob→Alice"] != 40 || balanceMap["Charlie→Alice"] != 30 {
		t.Fatalf("unexpected balances: %+v", balanceMap)
	}
}

func TestComputeNetBalances_MultipleBills(t *testing.T) {
	tab := &models.Tab{
		ID: 1,
		Bills: []models.Bill{
			{
				ID: 1, Total: 100, PaidByName: "Alice",
				PersonShares: []models.PersonShare{
					{PersonName: "Alice", Total: 30},
					{PersonName: "Bob", Total: 40},
					{PersonName: "Charlie", Total: 30},
				},
			},
			{
				ID: 2, Total: 60, PaidByName: "Bob",
				PersonShares: []models.PersonShare{
					{PersonName: "Alice", Total: 20},
					{PersonName: "Bob", Total: 20},
					{PersonName: "Charlie", Total: 20},
				},
			},
		},
	}

	balances := ComputeNetBalances(tab)
	if len(balances) != 1 || balances[0].From != "Charlie" || balances[0].To != "Alice" || balances[0].Amount != 50 {
		t.Fatalf("unexpected balances: %+v", balances)
	}
}

func TestComputeNetBalances_AllEven(t *testing.T) {
	tab := &models.Tab{
		ID: 1,
		Bills: []models.Bill{
			{ID: 1, Total: 50, PaidByName: "Alice", PersonShares: []models.PersonShare{{PersonName: "Alice", Total: 50}}},
		},
	}
	if balances := ComputeNetBalances(tab); len(balances) != 0 {
		t.Errorf("expected 0 balances when even, got %d: %+v", len(balances), balances)
	}
}

func TestComputeNetBalances_NoPayer(t *testing.T) {
	tab := &models.Tab{
		ID: 1,
		Bills: []models.Bill{
			{ID: 1, Total: 100, PersonShares: []models.PersonShare{{PersonName: "Alice", Total: 60}, {PersonName: "Bob", Total: 40}}},
		},
	}
	if balances := ComputeNetBalances(tab); len(balances) != 0 {
		t.Errorf("expected 0 balances for unattributed bills, got %d", len(balances))
	}
}

func TestComputeNetBalances_CaseInsensitive(t *testing.T) {
	tab := &models.Tab{
		ID: 1,
		Bills: []models.Bill{
			{
				ID: 1, Total: 100, PaidByName: "Alice",
				PersonShares: []models.PersonShare{
					{PersonName: "alice", Total: 30},
					{PersonName: "bob", Total: 70},
				},
			},
		},
	}
	balances := ComputeNetBalances(tab)
	if len(balances) != 1 || balances[0].From != "bob" || balances[0].To != "Alice" || balances[0].Amount != 70 {
		t.Fatalf("unexpected balances: %+v", balances)
	}
}

func TestComputeNetBalances_ReconcilesFractionalCents(t *testing.T) {
	tab := &models.Tab{
		Bills: []models.Bill{{
			PaidByName:      "Alice",
			CurrencyCode:    "EUR",
			USDExchangeRate: 1.25,
			Total:           0.80,
			USDTotal:        1.00,
			PersonShares: []models.PersonShare{
				{PersonName: "Bob", Total: 0.80 / 3},
				{PersonName: "Cara", Total: 0.80 / 3},
				{PersonName: "Dana", Total: 0.80 / 3},
			},
		}},
	}
	balances := ComputeNetBalances(tab)
	var sum float64
	amounts := map[string]float64{}
	for _, b := range balances {
		sum += b.Amount
		amounts[b.From] = b.Amount
	}
	if sum != 1.00 || amounts["Bob"] != 0.34 || amounts["Cara"] != 0.33 || amounts["Dana"] != 0.33 {
		t.Fatalf("expected deterministic cent allocation totaling 1.00, got %#v (sum=%.2f)", amounts, sum)
	}
}

func TestComputeTabSummary_SimplifiedVsDirectWithProofAndPayments(t *testing.T) {
	tab := &models.Tab{
		ID:              1,
		DisplayCurrency: "USD",
		Bills: []models.Bill{
			{
				ID:             1,
				Total:          30,
				Subtotal:       30,
				PaidByName:     "Alice",
				PaymentMethods: []models.PaymentMethod{{Name: "Venmo", Identifier: "@alice"}},
				PersonShares:   []models.PersonShare{{PersonName: "Bob", Total: 30}},
			},
			{
				ID:           2,
				Total:        30,
				Subtotal:     30,
				PaidByName:   "Bob",
				PersonShares: []models.PersonShare{{PersonName: "Charlie", Total: 30}},
			},
		},
	}

	ComputeTabSummary(tab)
	if len(tab.DirectBalances) != 2 || len(tab.NetBalances) != 1 {
		t.Fatalf("unexpected direct=%+v simplified=%+v", tab.DirectBalances, tab.NetBalances)
	}
	sb := tab.NetBalances[0]
	if sb.From != "Charlie" || sb.To != "Alice" || sb.Amount != 30 || len(sb.Replaces) != 2 {
		t.Fatalf("unexpected simplified transfer: %+v", sb)
	}
	if len(sb.PaymentMethods) != 1 || sb.PaymentMethods[0].Identifier != "@alice" {
		t.Fatalf("expected Alice's Venmo attached, got %+v", sb.PaymentMethods)
	}

	tab.Payments = []models.TabPayment{{ID: 1, TabID: 1, FromName: "Charlie", ToName: "Alice", Amount: 30}}
	ComputeTabSummary(tab)
	if len(tab.NetBalances) != 0 {
		t.Fatalf("expected 0 simplified balances after payment, got %+v", tab.NetBalances)
	}
}

func TestComputeTabSummary_CardOverrideAndUnclaimedTracking(t *testing.T) {
	override := 64.18
	tab := &models.Tab{
		ID:              1,
		DisplayCurrency: "USD",
		Bills: []models.Bill{
			{
				ID:                 1,
				Name:               "Lima Dinner",
				PaidByName:         "Gagan",
				CurrencyCode:       "PEN",
				SettlementCurrency: "USD",
				Subtotal:           200,
				Total:              200,
				CardOverrideTotal:  &override,
				SettlementTotal:    override,
				Items: []models.BillItem{
					{Name: "Ceviche", Price: 100, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100}}},
					{Name: "Pisco", Price: 100},
				},
				PersonShares: []models.PersonShare{{PersonName: "Alex", Total: 100}},
			},
		},
	}
	ComputeTabSummary(tab)
	if tab.TotalAmount != 64.18 || tab.UnclaimedItemCount != 1 || tab.UnclaimedTotal != 32.09 || len(tab.NetBalances) != 1 || tab.NetBalances[0].Amount != 32.09 {
		t.Fatalf("unexpected summary: total=%.2f unclaimed=%d/%.2f net=%+v", tab.TotalAmount, tab.UnclaimedItemCount, tab.UnclaimedTotal, tab.NetBalances)
	}
}
