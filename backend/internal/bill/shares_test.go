package bill

import (
	"backend/pkg/models"
	"math"
	"testing"
	"time"
)

func TestBuildLazyPersonSharesDistributesTaxAndTipRemainders(t *testing.T) {
	bill := &models.Bill{
		Subtotal:  3,
		Tax:       1,
		TipAmount: 1,
		Items: []models.BillItem{
			{Name: "A", Price: 1, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100, CreatedAt: time.Date(2026, 1, 1, 0, 0, 0, 0, time.UTC)}}},
			{Name: "B", Price: 1, Assignments: []models.ItemAssignment{{PersonName: "Blair", Percentage: 100, CreatedAt: time.Date(2026, 1, 2, 0, 0, 0, 0, time.UTC)}}},
			{Name: "C", Price: 1, Assignments: []models.ItemAssignment{{PersonName: "Casey", Percentage: 100, CreatedAt: time.Date(2026, 1, 3, 0, 0, 0, 0, time.UTC)}}},
		},
	}

	shares := BuildLazyPersonShares(bill)
	var tax, tip, total float64
	for _, share := range shares {
		tax += share.TaxShare
		tip += share.TipShare
		total += share.Total
	}
	if math.Abs(tax-bill.Tax) > 0.001 {
		t.Errorf("allocated tax = %.2f, want %.2f", tax, bill.Tax)
	}
	if math.Abs(tip-bill.TipAmount) > 0.001 {
		t.Errorf("allocated tip = %.2f, want %.2f", tip, bill.TipAmount)
	}
	if math.Abs(total-(bill.Subtotal+bill.Tax+bill.TipAmount)) > 0.001 {
		t.Errorf("share totals = %.2f, want bill total %.2f", total, bill.Subtotal+bill.Tax+bill.TipAmount)
	}
}

func TestBuildLazyPersonSharesKeepsEarlierClaimTaxStable(t *testing.T) {
	firstClaimAt := time.Date(2026, 1, 1, 0, 0, 0, 0, time.UTC)
	secondClaimAt := firstClaimAt.Add(time.Minute)
	bill := &models.Bill{
		Subtotal: 3,
		Tax:      1,
		Items: []models.BillItem{{
			Name:  "First",
			Price: 1,
			Assignments: []models.ItemAssignment{{
				PersonName: "Alex", Percentage: 100, CreatedAt: firstClaimAt,
			}},
		}},
	}
	first := BuildLazyPersonShares(bill)[0]
	bill.Items = append(bill.Items, models.BillItem{
		Name: "Second", Price: 1,
		Assignments: []models.ItemAssignment{{
			PersonName: "Blair", Percentage: 100, CreatedAt: secondClaimAt,
		}},
	})

	shares := BuildLazyPersonShares(bill)
	for _, share := range shares {
		if share.PersonName == "Alex" && share.TaxShare != first.TaxShare {
			t.Fatalf("earlier share changed from %.2f to %.2f", first.TaxShare, share.TaxShare)
		}
	}
}

func TestBuildLazyPersonSharesDoesNotCreateOrLoseSplitItemPennies(t *testing.T) {
	bill := &models.Bill{
		Subtotal: 0.01,
		Total:    0.01,
		Items: []models.BillItem{{
			Name:  "One-cent item",
			Price: 0.01,
			Assignments: []models.ItemAssignment{
				{PersonName: "Alex", Percentage: 50, CreatedAt: time.Date(2026, 1, 1, 0, 0, 0, 0, time.UTC)},
				{PersonName: "Blair", Percentage: 50, CreatedAt: time.Date(2026, 1, 2, 0, 0, 0, 0, time.UTC)},
			},
		}},
	}

	shares := BuildLazyPersonShares(bill)
	var subtotal float64
	for _, share := range shares {
		subtotal += share.Subtotal
	}
	if subtotal != bill.Subtotal {
		t.Fatalf("allocated subtotals = %.2f, want %.2f", subtotal, bill.Subtotal)
	}
}

func TestToggleSlotClaim_UberSplitThreeWithEarlyPaidRider(t *testing.T) {
	// First rider claims 1 of 3 spots on a $45 Uber and immediately marks paid.
	afterAlex, ways, err := ToggleSlotClaim(nil, 3, "Alex", true, map[string]bool{})
	if err != nil {
		t.Fatalf("unexpected error: %v", err)
	}
	if ways != 3 || len(afterAlex) != 1 || math.Abs(afterAlex[0].Percentage-100.0/3.0) > 1e-6 {
		t.Fatalf("expected Alex at 33.33%% with split_ways=3, got ways=%d %+v", ways, afterAlex)
	}

	// Alex pays; Bob taps in and must also get 1/3 ($15) without changing Alex.
	paid := map[string]bool{"alex": true}
	afterBob, _, err := ToggleSlotClaim(afterAlex, ways, "Bob", true, paid)
	if err != nil {
		t.Fatalf("unexpected error for Bob: %v", err)
	}
	if len(afterBob) != 2 {
		t.Fatalf("expected 2 claimers, got %+v", afterBob)
	}
	if math.Abs(afterBob[0].Percentage-afterAlex[0].Percentage) > 1e-9 {
		t.Fatalf("Alex paid percentage shifted: before=%v after=%v", afterAlex[0].Percentage, afterBob[0].Percentage)
	}
	if math.Abs(afterBob[1].Percentage-100.0/3.0) > 1e-6 {
		t.Fatalf("expected Bob at 33.33%%, got %v", afterBob[1].Percentage)
	}

	// Cara takes the final 3rd spot; total must equal exactly 100%.
	afterCara, _, err := ToggleSlotClaim(afterBob, ways, "Cara", true, paid)
	if err != nil {
		t.Fatalf("unexpected error for Cara: %v", err)
	}
	var sum float64
	for _, a := range afterCara {
		sum += a.Percentage
	}
	if math.Abs(sum-100.0) > 1e-9 {
		t.Fatalf("expected exact 100%% total, got %.12f", sum)
	}

	// Alex (paid) cannot unclaim.
	if _, _, err := ToggleSlotClaim(afterCara, ways, "Alex", true, paid); err != ErrItemAlreadyPaid {
		t.Fatalf("expected ErrItemAlreadyPaid for paid rider, got %v", err)
	}
}

func TestToggleSlotClaim_AutoExpandsWhenSplitWaysIsOne(t *testing.T) {
	a1, _, _ := ToggleSlotClaim(nil, 1, "Alex", true, map[string]bool{})
	a2, _, _ := ToggleSlotClaim(a1, 1, "Blair", true, map[string]bool{})
	a3, _, _ := ToggleSlotClaim(a2, 1, "Cara", true, map[string]bool{})
	if len(a3) != 3 {
		t.Fatalf("expected 3 claimers, got %+v", a3)
	}
	for _, a := range a3 {
		if math.Abs(a.Percentage-100.0/3.0) > 1e-6 {
			t.Fatalf("expected equal 1/3 split, got %+v", a3)
		}
	}
}

func TestDistributeUnclaimedEvenly_RespectsPaidShares(t *testing.T) {
	current := []models.ItemAssignment{
		{PersonName: "Alex", Percentage: 50},
	}
	paid := map[string]bool{"alex": true}
	next, changed := DistributeUnclaimedEvenly(current, []string{"Alex", "Bob", "Cara"}, paid)
	if !changed {
		t.Fatal("expected unclaimed portion to be distributed")
	}
	var sum float64
	for _, a := range next {
		sum += a.Percentage
		if a.PersonName == "Alex" && a.Percentage != 50 {
			t.Fatalf("paid share changed: %+v", next)
		}
	}
	if math.Abs(sum-100.0) > 1e-9 {
		t.Fatalf("expected 100%% after splitting unclaimed, got %.9f", sum)
	}
}

func TestBuildLazyPersonShares_TaxIncludedAndJPYRounding(t *testing.T) {
	swiss := &models.Bill{
		CurrencyCode:  "CHF",
		Subtotal:      100,
		Tax:           8.1,
		TaxIncluded:   true,
		ServiceCharge: 5,
		TipAmount:     0,
		Total:         105,
		Items: []models.BillItem{
			{Name: "Fondue", Price: 60, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100}}},
			{Name: "Rosti", Price: 40, Assignments: []models.ItemAssignment{{PersonName: "Bob", Percentage: 100}}},
		},
	}
	shares := BuildLazyPersonShares(swiss)
	var sum float64
	for _, s := range shares {
		sum += s.Total
	}
	if math.Abs(sum-105) > 0.001 {
		t.Fatalf("expected tax-included Swiss total 105 (not 113.10), got %.2f (%+v)", sum, shares)
	}

	jp := &models.Bill{
		CurrencyCode: "JPY",
		Subtotal:     1000,
		Tax:          100,
		TaxIncluded:  true,
		Total:        1000,
		Items: []models.BillItem{
			{Name: "Ramen", Price: 1000, Assignments: []models.ItemAssignment{
				{PersonName: "Alex", Percentage: 33.333333333333336},
				{PersonName: "Bob", Percentage: 33.333333333333336},
				{PersonName: "Cara", Percentage: 33.333333333333336},
			}},
		},
	}
	jpShares := BuildLazyPersonShares(jp)
	var jpSum float64
	for _, s := range jpShares {
		if math.Mod(s.Total, 1) != 0 {
			t.Fatalf("expected whole-yen JPY share, got %v", s.Total)
		}
		jpSum += s.Total
	}
	if jpSum != 1000 {
		t.Fatalf("expected JPY shares to sum to 1000, got %.2f", jpSum)
	}
}
