package bill

import (
	"backend/pkg/models"
	"errors"
	"math"
	"sort"
	"strings"
	"time"
)

type roundedShare struct {
	key       string
	units     int64
	lastClaim time.Time
}

func allocateRoundedUnits(raw map[string]float64, lastClaimByPerson map[string]time.Time, scale int64) map[string]float64 {
	if scale <= 0 {
		scale = 100
	}
	fScale := float64(scale)
	shares := make([]roundedShare, 0, len(raw))
	var rawTotal float64
	var allocated int64
	keys := make([]string, 0, len(raw))
	for key := range raw {
		keys = append(keys, key)
	}
	sort.Strings(keys)
	for _, key := range keys {
		amount := raw[key]
		rawTotal += amount
		baseUnits := int64(math.Round(amount * fScale))
		shares = append(shares, roundedShare{
			key: key, units: baseUnits, lastClaim: lastClaimByPerson[key],
		})
		allocated += baseUnits
	}
	if len(shares) == 0 {
		return map[string]float64{}
	}

	remaining := int64(math.Round(rawTotal*fScale)) - allocated
	sort.Slice(shares, func(i, j int) bool {
		if shares[i].lastClaim.Equal(shares[j].lastClaim) {
			return shares[i].key < shares[j].key
		}
		return shares[i].lastClaim.After(shares[j].lastClaim)
	})
	for index := int64(0); index < absInt64(remaining); index++ {
		if remaining > 0 {
			shares[index%int64(len(shares))].units++
		} else if remaining < 0 {
			shares[index%int64(len(shares))].units--
		}
	}
	result := make(map[string]float64, len(shares))
	for _, share := range shares {
		result[share.key] = float64(share.units) / fScale
	}
	return result
}

func absInt64(value int64) int64 {
	if value < 0 {
		return -value
	}
	return value
}

// BuildPersonShares derives the bill's current shares from its item assignments.
// It is shared by standalone lazy bills and bills attached to a trip.
func BuildPersonShares(bill *models.Bill) []models.PersonShare {
	return buildPersonShares(bill, false)
}

// BuildLazyPersonShares keeps tax, service charge, and tip apportioned against
// the complete receipt subtotal so later item claims do not shift earlier dues.
func BuildLazyPersonShares(bill *models.Bill) []models.PersonShare {
	return buildPersonShares(bill, true)
}

func buildPersonShares(bill *models.Bill, useReceiptSubtotal bool) []models.PersonShare {
	if bill == nil {
		return nil
	}

	currencyCode := strings.ToUpper(strings.TrimSpace(bill.CurrencyCode))
	if currencyCode == "" {
		currencyCode = "USD"
	}
	scale := models.CurrencyScale(currencyCode)

	personItemTotals := make(map[string]float64)
	personDisplayNames := make(map[string]string)
	lastClaimByPerson := make(map[string]time.Time)
	for _, item := range bill.Items {
		for _, assignment := range item.Assignments {
			personName := strings.TrimSpace(assignment.PersonName)
			if personName == "" || assignment.Percentage <= 0 {
				continue
			}
			key := strings.ToLower(personName)
			personItemTotals[key] += item.Price * assignment.Percentage / 100
			if assignment.CreatedAt.After(lastClaimByPerson[key]) {
				lastClaimByPerson[key] = assignment.CreatedAt
			}
			if existing, ok := personDisplayNames[key]; !ok || (existing == key && personName != key) {
				personDisplayNames[key] = personName
			}
		}
	}
	if len(personItemTotals) == 0 {
		return nil
	}

	assignedAmount := 0.0
	for _, total := range personItemTotals {
		assignedAmount += total
	}
	proportionBase := assignedAmount
	if useReceiptSubtotal && bill.Subtotal > 0 {
		proportionBase = bill.Subtotal
	}

	// Never double-tax receipts whose printed prices already include VAT/MwSt/IGV/内税.
	effectiveTaxAndFees := bill.ServiceCharge
	if !bill.TaxIncluded {
		effectiveTaxAndFees += bill.Tax
	}

	keys := make([]string, 0, len(personItemTotals))
	for key := range personItemTotals {
		keys = append(keys, key)
	}
	sort.Strings(keys)

	subtotalShares := allocateRoundedUnits(personItemTotals, lastClaimByPerson, scale)
	taxRaw := make(map[string]float64, len(keys))
	tipRaw := make(map[string]float64, len(keys))
	for _, key := range keys {
		proportion := 0.0
		if proportionBase > 0 {
			proportion = personItemTotals[key] / proportionBase
		}
		taxRaw[key] = effectiveTaxAndFees * proportion
		tipRaw[key] = bill.TipAmount * proportion
	}
	taxShares := allocateRoundedUnits(taxRaw, lastClaimByPerson, scale)
	tipShares := allocateRoundedUnits(tipRaw, lastClaimByPerson, scale)

	shares := make([]models.PersonShare, 0, len(keys))
	for _, key := range keys {
		subtotal := subtotalShares[key]
		taxShare := taxShares[key]
		tipShare := tipShares[key]
		shares = append(shares, models.PersonShare{
			BillID: bill.ID, PersonName: personDisplayNames[key],
			Subtotal: subtotal, TaxShare: taxShare, TipShare: tipShare,
			Total: models.RoundCurrency(subtotal+taxShare+tipShare, currencyCode),
		})
	}
	return shares
}

// ToggleSlotClaim computes the updated assignments and normalized split_ways for
// unified 1/N tap-to-join + ÷N spot claiming while keeping paid shares locked.
func ToggleSlotClaim(
	current []models.ItemAssignment,
	splitWays int,
	personName string,
	toggle bool,
	paidByName map[string]bool,
) ([]models.ItemAssignment, int, error) {
	splitWays = models.NormalizeSplitWays(splitWays)
	trimmed := strings.TrimSpace(personName)
	key := strings.ToLower(trimmed)

	if toggle && key == "" {
		return nil, splitWays, errors.New("person_name is required")
	}

	// Copy current assignments so callers' slices are never mutated.
	next := make([]models.ItemAssignment, 0, len(current)+1)
	foundIdx := -1
	for _, a := range current {
		name := strings.TrimSpace(a.PersonName)
		if name == "" || a.Percentage <= 0 {
			continue
		}
		cp := a
		cp.PersonName = name
		if key != "" && strings.EqualFold(name, trimmed) {
			foundIdx = len(next)
		}
		next = append(next, cp)
	}

	if toggle {
		if paidByName[key] {
			return nil, splitWays, ErrItemAlreadyPaid
		}
		if foundIdx >= 0 {
			next = append(next[:foundIdx], next[foundIdx+1:]...)
		} else {
			next = append(next, models.ItemAssignment{
				PersonName: trimmed,
				CreatedAt:  time.Now(),
			})
		}
	}

	var paidClaimers, unpaidClaimers []models.ItemAssignment
	var paidPct float64
	for _, a := range next {
		if paidByName[strings.ToLower(a.PersonName)] {
			paidClaimers = append(paidClaimers, a)
			paidPct += a.Percentage
		} else {
			unpaidClaimers = append(unpaidClaimers, a)
		}
	}

	totalClaimers := len(paidClaimers) + len(unpaidClaimers)
	effectiveSlots := splitWays
	if totalClaimers > effectiveSlots {
		effectiveSlots = totalClaimers
	}

	if len(unpaidClaimers) > 0 {
		availPct := math.Max(0, 100.0-paidPct)
		unpaidSlots := effectiveSlots - len(paidClaimers)
		if unpaidSlots < len(unpaidClaimers) {
			unpaidSlots = len(unpaidClaimers)
		}
		var sumPrior float64
		for i := range unpaidClaimers {
			if unpaidSlots == len(unpaidClaimers) && i == len(unpaidClaimers)-1 {
				pct := availPct - sumPrior
				if pct < 0 {
					pct = 0
				}
				unpaidClaimers[i].Percentage = pct
			} else {
				pct := availPct / float64(unpaidSlots)
				unpaidClaimers[i].Percentage = pct
				sumPrior += pct
			}
		}
	}

	result := make([]models.ItemAssignment, 0, totalClaimers)
	result = append(result, paidClaimers...)
	result = append(result, unpaidClaimers...)
	return result, splitWays, nil
}

// DistributeUnclaimedEvenly distributes any unclaimed portion (< 99.99%) of an
// item evenly across eligible unpaid participants, leaving paid assignments locked.
func DistributeUnclaimedEvenly(
	current []models.ItemAssignment,
	participants []string,
	paidByName map[string]bool,
) ([]models.ItemAssignment, bool) {
	// Deduplicate eligible unpaid participants.
	eligible := make([]string, 0, len(participants))
	seenEligible := make(map[string]bool, len(participants))
	for _, raw := range participants {
		name := strings.TrimSpace(raw)
		k := strings.ToLower(name)
		if name == "" || seenEligible[k] || paidByName[k] {
			continue
		}
		seenEligible[k] = true
		eligible = append(eligible, name)
	}

	next := make([]models.ItemAssignment, 0, len(current)+len(eligible))
	idxByKey := make(map[string]int, len(current))
	var assignedPct float64
	for _, a := range current {
		if strings.TrimSpace(a.PersonName) == "" || a.Percentage <= 0 {
			continue
		}
		k := strings.ToLower(strings.TrimSpace(a.PersonName))
		idxByKey[k] = len(next)
		next = append(next, a)
		assignedPct += a.Percentage
	}

	unclaimed := 100.0 - assignedPct
	if unclaimed <= 0.01 || len(eligible) == 0 {
		return next, false
	}

	var sumAdded float64
	now := time.Now()
	for i, name := range eligible {
		share := unclaimed / float64(len(eligible))
		if i == len(eligible)-1 {
			share = unclaimed - sumAdded
			if share < 0 {
				share = 0
			}
		} else {
			sumAdded += share
		}
		k := strings.ToLower(name)
		if idx, exists := idxByKey[k]; exists {
			next[idx].Percentage += share
		} else {
			idxByKey[k] = len(next)
			next = append(next, models.ItemAssignment{
				PersonName: name,
				Percentage: share,
				CreatedAt:  now,
			})
		}
	}
	return next, true
}
