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

	shares, err := BuildLazyPersonShares(bill)
	if err != nil {
		t.Fatal(err)
	}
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
	for _, tc := range []struct {
		name               string
		subtotal, tax, tip float64
		firstPrice, second float64
		firstAt, secondAt  time.Time
		itemIDs            [2]uint
	}{
		// A one-third tax share leaves a cent remainder that must not move.
		{"timed_claims_with_tax_remainder", 3, 1, 0, 1, 1, firstClaimAt, firstClaimAt.Add(time.Minute), [2]uint{}},
		// Untimed claims with tax and tip keep every component of the earlier due.
		{"untimed_claims_with_tip", 30, 3, 6, 10, 20, time.Time{}, time.Time{}, [2]uint{1, 2}},
	} {
		t.Run(tc.name, func(t *testing.T) {
			bill := &models.Bill{Subtotal: tc.subtotal, Tax: tc.tax, TipAmount: tc.tip, Items: []models.BillItem{
				{ID: tc.itemIDs[0], Name: "First", Price: tc.firstPrice, Assignments: []models.ItemAssignment{{PersonName: "Alex", Percentage: 100, CreatedAt: tc.firstAt}}},
			}}
			firstShares, err := BuildLazyPersonShares(bill)
			if err != nil || len(firstShares) != 1 {
				t.Fatalf("initial shares=%+v err=%v", firstShares, err)
			}
			first := firstShares[0]
			bill.Items = append(bill.Items, models.BillItem{ID: tc.itemIDs[1], Name: "Second", Price: tc.second, Assignments: []models.ItemAssignment{{PersonName: "Blair", Percentage: 100, CreatedAt: tc.secondAt}}})
			shares, err := BuildLazyPersonShares(bill)
			if err != nil {
				t.Fatal(err)
			}
			found := false
			for _, share := range shares {
				if share.PersonName == "Alex" {
					found = true
					if share.TaxShare != first.TaxShare || share.TipShare != first.TipShare || share.Total != first.Total {
						t.Fatalf("earlier share changed: before=%+v after=%+v", first, share)
					}
				}
			}
			if !found {
				t.Fatal("expected Alex's share to remain present")
			}
		})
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

	shares, err := BuildLazyPersonShares(bill)
	if err != nil {
		t.Fatal(err)
	}
	var subtotal float64
	for _, share := range shares {
		subtotal += share.Subtotal
	}
	if subtotal != bill.Subtotal {
		t.Fatalf("allocated subtotals = %.2f, want %.2f", subtotal, bill.Subtotal)
	}
}
