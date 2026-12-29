package tab

import (
	"backend/pkg/models"
	"backend/pkg/security"
	"errors"
	"fmt"
	"math"
	"sort"
	"strings"
	"time"
)

type TabService interface {
	CreateTab(tab *models.Tab) error
	GetTab(id uint) (tab *models.Tab, err error)
	GetTabAuth(id uint) (tab *models.Tab, err error)
	UpdateTab(tab *models.Tab) error
	DeleteTab(id uint) error
	AddBillToTab(tabID uint, billID uint, billToken string, memberID *uint) error
	CreateBillInTab(bill *models.Bill) error
	GetBillInTab(tabID uint, billID uint) (*models.Bill, error)
	UpdateBillInTab(tabID uint, billID uint, updates map[string]any) error
	RemoveBillFromTab(tabID uint, billID uint) error
	UpdateBillItemAssignments(tabID uint, billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error
	UpdateBillItemAssignmentsBatch(tabID uint, billID uint, updates []BillItemAssignmentsUpdate) error
	ToggleBillItemClaim(tabID uint, billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error
	SplitBillUnclaimed(tabID uint, billID uint, participants []string) error
	UpdateBillPersonSharePaid(tabID uint, billID uint, shareID uint, paid bool) error
	CreatePayment(payment *models.TabPayment) error
	DeletePayment(tabID uint, paymentID uint) error
	FinalizeTab(id uint) ([]models.TabSettlement, error)
	GetSettlements(tabID uint) ([]models.TabSettlement, error)
	UpdateSettlementPaid(tabID uint, id uint, paid bool) error
	JoinTab(tabID uint, displayName string) (*models.TabMember, error)
	JoinTabAsCreator(tabID uint, displayName string) (*models.TabMember, error)
	GetMemberByToken(token string) (*models.TabMember, error)
	GetMembers(tabID uint) ([]models.TabMember, error)
	DeleteMember(tabID uint, memberID uint) error
}

type tabService struct {
	repo TabRepository
}

func (s *tabService) CreateTab(tab *models.Tab) error {
	return s.repo.Create(tab)
}

func (s *tabService) GetTab(id uint) (tab *models.Tab, err error) {
	tab, err = s.repo.GetById(id)
	if err != nil {
		return nil, err
	}
	ComputeTabSummary(tab)
	for i := range tab.Bills {
		tab.Bills[i].AccessToken = ""
	}
	return tab, nil
}

func (s *tabService) GetTabAuth(id uint) (tab *models.Tab, err error) {
	return s.repo.GetAuthById(id)
}

func (s *tabService) UpdateTab(tab *models.Tab) error {
	return s.repo.Update(tab)
}

func (s *tabService) DeleteTab(id uint) error {
	return s.repo.Delete(id)
}

func (s *tabService) AddBillToTab(tabID uint, billID uint, billToken string, memberID *uint) error {
	return s.repo.AddBill(tabID, billID, billToken, memberID)
}

func (s *tabService) CreateBillInTab(bill *models.Bill) error {
	return s.repo.CreateBillInTab(bill)
}

func (s *tabService) GetBillInTab(tabID uint, billID uint) (*models.Bill, error) {
	return s.repo.GetBillInTab(tabID, billID)
}

func (s *tabService) UpdateBillInTab(tabID uint, billID uint, updates map[string]any) error {
	return s.repo.UpdateBillInTab(tabID, billID, updates)
}

func (s *tabService) RemoveBillFromTab(tabID uint, billID uint) error {
	return s.repo.RemoveBill(tabID, billID)
}

func (s *tabService) UpdateBillItemAssignments(tabID uint, billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error {
	return s.repo.UpdateBillItemAssignments(tabID, billID, itemID, assignments, expectedUpdatedAt)
}

func (s *tabService) UpdateBillItemAssignmentsBatch(tabID uint, billID uint, updates []BillItemAssignmentsUpdate) error {
	return s.repo.UpdateBillItemAssignmentsBatch(tabID, billID, updates)
}

func (s *tabService) ToggleBillItemClaim(tabID uint, billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error {
	return s.repo.ToggleBillItemClaim(tabID, billID, itemID, personName, splitWays, setSplitOnly)
}

func (s *tabService) SplitBillUnclaimed(tabID uint, billID uint, participants []string) error {
	return s.repo.SplitBillUnclaimed(tabID, billID, participants)
}

func (s *tabService) UpdateBillPersonSharePaid(tabID uint, billID uint, shareID uint, paid bool) error {
	return s.repo.UpdateBillPersonSharePaid(tabID, billID, shareID, paid)
}

func (s *tabService) CreatePayment(payment *models.TabPayment) error {
	return s.repo.CreatePayment(payment)
}

func (s *tabService) DeletePayment(tabID uint, paymentID uint) error {
	return s.repo.DeletePayment(tabID, paymentID)
}

func (s *tabService) FinalizeTab(id uint) ([]models.TabSettlement, error) {
	tab, err := s.repo.GetForFinalization(id)
	if err != nil {
		return nil, err
	}

	if tab.Finalized {
		return nil, errors.New("tab is already finalized")
	}

	if len(tab.Bills) == 0 {
		return nil, errors.New("tab has no bills")
	}

	// Compute per-person totals from bill person_shares
	personTotals := make(map[string]int64)
	personDisplayNames := make(map[string]string) // preserve original casing
	for _, bill := range tab.Bills {
		shareCents := allocateUSDShareCents(bill)
		for i, share := range bill.PersonShares {
			key := strings.ToLower(share.PersonName)
			personTotals[key] += shareCents[i]
			if existing, ok := personDisplayNames[key]; !ok {
				personDisplayNames[key] = share.PersonName
			} else if existing == key && share.PersonName != key {
				personDisplayNames[key] = share.PersonName
			}
		}
	}

	var settlements []models.TabSettlement
	for key, amount := range personTotals {
		settlements = append(settlements, models.TabSettlement{
			TabID:      id,
			PersonName: personDisplayNames[key],
			Amount:     float64(amount) / 100,
			Paid:       false,
		})
	}

	if err := s.repo.CreateSettlements(settlements); err != nil {
		return nil, err
	}

	if err := s.repo.Finalize(id); err != nil {
		return nil, err
	}

	return s.repo.GetSettlements(id)
}

func (s *tabService) GetSettlements(tabID uint) ([]models.TabSettlement, error) {
	return s.repo.GetSettlements(tabID)
}

func (s *tabService) UpdateSettlementPaid(tabID uint, id uint, paid bool) error {
	return s.repo.UpdateSettlementPaid(tabID, id, paid)
}

func (s *tabService) JoinTab(tabID uint, displayName string) (*models.TabMember, error) {
	return s.createMember(tabID, displayName, "member")
}

func (s *tabService) JoinTabAsCreator(tabID uint, displayName string) (*models.TabMember, error) {
	return s.createMember(tabID, displayName, "creator")
}

func (s *tabService) createMember(tabID uint, displayName string, role string) (*models.TabMember, error) {
	memberToken, err := security.GenerateSecureToken()
	if err != nil {
		return nil, fmt.Errorf("failed to generate member token: %w", err)
	}
	member := &models.TabMember{
		TabID:       tabID,
		DisplayName: displayName,
		MemberToken: memberToken,
		Role:        role,
		JoinedAt:    time.Now(),
	}
	if err := s.repo.CreateMember(member); err != nil {
		return nil, err
	}
	return member, nil
}

func (s *tabService) GetMemberByToken(token string) (*models.TabMember, error) {
	return s.repo.GetMemberByToken(token)
}

func (s *tabService) GetMembers(tabID uint) ([]models.TabMember, error) {
	return s.repo.GetMembersByTabID(tabID)
}

func (s *tabService) DeleteMember(tabID uint, memberID uint) error {
	return s.repo.DeleteMember(tabID, memberID)
}

func NewTabService(repo TabRepository) TabService {
	return &tabService{repo: repo}
}

func normalizeTabCurrency(code string) string {
	code = strings.ToUpper(strings.TrimSpace(code))
	if len(code) != 3 {
		return "USD"
	}
	return code
}

func billSettlementTargetUnits(bill models.Bill, settlementCurrency string, scale int64) int64 {
	fScale := float64(scale)
	if bill.CardOverrideTotal != nil && *bill.CardOverrideTotal > 0 {
		if strings.EqualFold(bill.SettlementCurrency, settlementCurrency) || bill.SettlementCurrency == "" {
			return int64(math.Round(*bill.CardOverrideTotal * fScale))
		}
	}
	if strings.EqualFold(bill.SettlementCurrency, settlementCurrency) && bill.SettlementTotal > 0 {
		return int64(math.Round(bill.SettlementTotal * fScale))
	}
	if strings.EqualFold(bill.CurrencyCode, settlementCurrency) {
		return int64(math.Round(bill.Total * fScale))
	}
	if settlementCurrency == "USD" && bill.USDTotal > 0 {
		return int64(math.Round(bill.USDTotal * fScale))
	}
	if strings.EqualFold(bill.DisplayCurrency, settlementCurrency) && bill.DisplayTotal != nil && *bill.DisplayTotal > 0 {
		return int64(math.Round(*bill.DisplayTotal * fScale))
	}
	if settlementCurrency == "USD" && bill.USDExchangeRate > 0 {
		return int64(math.Round(bill.Total * bill.USDExchangeRate * fScale))
	}
	return int64(math.Round(bill.Total * fScale))
}

func allocateUSDShareCents(bill models.Bill) []int64 {
	return allocateSettlementShareUnits(bill, "USD")
}

// allocateSettlementShareUnits converts one bill's assigned shares into minor
// units of settlementCurrency. Fully assigned bills reconcile to the frozen
// settlement total; partial bills convert only their assigned portion.
func allocateSettlementShareUnits(bill models.Bill, settlementCurrency string) []int64 {
	settlementCurrency = normalizeTabCurrency(settlementCurrency)
	scale := models.CurrencyScale(settlementCurrency)
	result := make([]int64, len(bill.PersonShares))
	if len(result) == 0 {
		return result
	}

	bill.NormalizeCurrency()
	var shareTotal float64
	for _, share := range bill.PersonShares {
		if share.Total > 0 {
			shareTotal += share.Total
		}
	}
	if shareTotal <= 0 {
		return result
	}

	fullTargetUnits := billSettlementTargetUnits(bill, settlementCurrency, scale)
	var targetUnits int64
	if bill.Total > 0 && math.Abs(shareTotal-bill.Total) < 0.01 {
		targetUnits = fullTargetUnits
	} else if bill.Total > 0 && fullTargetUnits > 0 {
		targetUnits = int64(math.Round((shareTotal / bill.Total) * float64(fullTargetUnits)))
	} else {
		rate := bill.USDExchangeRate
		if strings.EqualFold(bill.CurrencyCode, settlementCurrency) {
			rate = 1
		} else if rate <= 0 {
			rate = 1
		}
		targetUnits = int64(math.Round(shareTotal * rate * float64(scale)))
	}
	if targetUnits <= 0 {
		return result
	}

	type remainder struct {
		index    int
		fraction float64
		name     string
	}
	remainders := make([]remainder, 0, len(bill.PersonShares))
	var allocated int64
	for i, share := range bill.PersonShares {
		exactUnits := 0.0
		if share.Total > 0 {
			exactUnits = float64(targetUnits) * share.Total / shareTotal
		}
		wholeUnits := int64(exactUnits)
		result[i] = wholeUnits
		allocated += wholeUnits
		remainders = append(remainders, remainder{
			index:    i,
			fraction: exactUnits - float64(wholeUnits),
			name:     share.PersonName,
		})
	}

	sort.SliceStable(remainders, func(i, j int) bool {
		if remainders[i].fraction != remainders[j].fraction {
			return remainders[i].fraction > remainders[j].fraction
		}
		if remainders[i].name != remainders[j].name {
			return remainders[i].name < remainders[j].name
		}
		return remainders[i].index < remainders[j].index
	})
	remaining := targetUnits - allocated
	for i := int64(0); i < remaining; i++ {
		result[remainders[int(i%int64(len(remainders)))].index]++
	}

	return result
}

func preferDisplayName(displayNames map[string]string, key, candidate string) {
	candidate = strings.TrimSpace(candidate)
	if candidate == "" {
		return
	}
	if existing, exists := displayNames[key]; !exists || (existing == key && candidate != key) {
		displayNames[key] = candidate
	}
}

// ComputeTabSummary populates TotalAmount, UnclaimedItemCount, UnclaimedTotal,
// PersonLedgers, DirectBalances, and NetBalances (simplified with flow proofs).
func ComputeTabSummary(tab *models.Tab) {
	if tab == nil {
		return
	}
	currency := normalizeTabCurrency(tab.DisplayCurrency)
	scale := models.CurrencyScale(currency)
	fScale := float64(scale)

	memberNames := make(map[uint]string, len(tab.Members))
	displayNames := make(map[string]string)
	for _, m := range tab.Members {
		memberNames[m.ID] = m.DisplayName
		preferDisplayName(displayNames, strings.ToLower(strings.TrimSpace(m.DisplayName)), m.DisplayName)
	}

	// Track most recent payment methods per payer name (lower-case key).
	billsOrdered := make([]models.Bill, len(tab.Bills))
	copy(billsOrdered, tab.Bills)
	sort.SliceStable(billsOrdered, func(i, j int) bool {
		return billsOrdered[i].CreatedAt.Before(billsOrdered[j].CreatedAt)
	})
	paymentMethodsByPerson := make(map[string]map[string]models.PaymentMethod)
	for _, bill := range billsOrdered {
		payerName := strings.TrimSpace(bill.PaidByName)
		if payerName == "" && bill.PaidByMemberID != nil {
			payerName = strings.TrimSpace(memberNames[*bill.PaidByMemberID])
		}
		if payerName == "" || len(bill.PaymentMethods) == 0 {
			continue
		}
		pk := strings.ToLower(payerName)
		if paymentMethodsByPerson[pk] == nil {
			paymentMethodsByPerson[pk] = make(map[string]models.PaymentMethod)
		}
		for _, pm := range bill.PaymentMethods {
			id := strings.TrimSpace(pm.Identifier)
			name := strings.TrimSpace(pm.Name)
			if name == "" || id == "" {
				continue
			}
			paymentMethodsByPerson[pk][strings.ToLower(name)] = models.PaymentMethod{Name: name, Identifier: id}
		}
	}
	getPaymentMethods := func(key string) []models.PaymentMethod {
		m := paymentMethodsByPerson[key]
		if len(m) == 0 {
			return nil
		}
		keys := make([]string, 0, len(m))
		for k := range m {
			keys = append(keys, k)
		}
		sort.Strings(keys)
		out := make([]models.PaymentMethod, 0, len(keys))
		for _, k := range keys {
			out = append(out, m[k])
		}
		return out
	}

	var totalUnits int64
	var unclaimedCount int
	var unclaimedUnits int64

	paidUnits := make(map[string]int64)
	ateUnits := make(map[string]int64)
	settledOutUnits := make(map[string]int64)
	settledInUnits := make(map[string]int64)
	participants := make(map[string]bool)
	// pairDebt[from][to] = units from owes to
	pairDebt := make(map[string]map[string]int64)
	addPairDebt := func(from, to string, amt int64) {
		if from == to || amt == 0 {
			return
		}
		if pairDebt[from] == nil {
			pairDebt[from] = make(map[string]int64)
		}
		pairDebt[from][to] += amt
	}

	for _, bill := range tab.Bills {
		billTargetUnits := billSettlementTargetUnits(bill, currency, scale)
		totalUnits += billTargetUnits

		// Count unclaimed items and approximate unclaimed value in settlement currency.
		if len(bill.Items) > 0 {
			var unclaimedSubtotal float64
			for _, item := range bill.Items {
				var pct float64
				for _, a := range item.Assignments {
					if a.Percentage > 0 {
						pct += a.Percentage
					}
				}
				if pct < 99.99 {
					unclaimedCount++
					rem := (100.0 - pct) / 100.0
					if rem > 0 {
						unclaimedSubtotal += item.Price * rem
					}
				}
			}
			if unclaimedSubtotal > 0 {
				if bill.Subtotal > 0 && billTargetUnits > 0 {
					unclaimedUnits += int64(math.Round((unclaimedSubtotal / bill.Subtotal) * float64(billTargetUnits)))
				} else if bill.Total > 0 && billTargetUnits > 0 {
					unclaimedUnits += int64(math.Round((unclaimedSubtotal / bill.Total) * float64(billTargetUnits)))
				}
			}
		}

		payerName := strings.TrimSpace(bill.PaidByName)
		if payerName == "" && bill.PaidByMemberID != nil {
			payerName = strings.TrimSpace(memberNames[*bill.PaidByMemberID])
		}
		if payerName == "" {
			continue
		}
		payerKey := strings.ToLower(payerName)
		preferDisplayName(displayNames, payerKey, payerName)

		shareUnits := allocateSettlementShareUnits(bill, currency)
		for i, share := range bill.PersonShares {
			consumerName := strings.TrimSpace(share.PersonName)
			if consumerName == "" || shareUnits[i] <= 0 {
				continue
			}
			consumerKey := strings.ToLower(consumerName)
			preferDisplayName(displayNames, consumerKey, consumerName)
			participants[payerKey] = true
			participants[consumerKey] = true
			paidUnits[payerKey] += shareUnits[i]
			ateUnits[consumerKey] += shareUnits[i]
			if consumerKey != payerKey {
				addPairDebt(consumerKey, payerKey, shareUnits[i])
			}
		}
	}

	// Apply recorded settlement payments.
	for _, p := range tab.Payments {
		fromName := strings.TrimSpace(p.FromName)
		toName := strings.TrimSpace(p.ToName)
		if fromName == "" || toName == "" || p.Amount <= 0 {
			continue
		}
		fromKey := strings.ToLower(fromName)
		toKey := strings.ToLower(toName)
		if fromKey == toKey {
			continue
		}
		amtUnits := int64(math.Round(p.Amount * fScale))
		if amtUnits <= 0 {
			continue
		}
		preferDisplayName(displayNames, fromKey, fromName)
		preferDisplayName(displayNames, toKey, toName)
		participants[fromKey] = true
		participants[toKey] = true
		settledOutUnits[fromKey] += amtUnits
		settledInUnits[toKey] += amtUnits
		addPairDebt(fromKey, toKey, -amtUnits)
	}

	// Build exact per-person ledger (Paid - Ate + SettledOut - SettledIn == Net).
	participantKeys := make([]string, 0, len(participants))
	for k := range participants {
		participantKeys = append(participantKeys, k)
	}
	sort.Slice(participantKeys, func(i, j int) bool {
		return strings.ToLower(displayNames[participantKeys[i]]) < strings.ToLower(displayNames[participantKeys[j]])
	})
	ledgers := make([]models.TabPersonLedger, 0, len(participantKeys))
	nets := make(map[string]int64, len(participantKeys))
	for _, k := range participantKeys {
		net := paidUnits[k] - ateUnits[k] + settledOutUnits[k] - settledInUnits[k]
		nets[k] = net
		ledgers = append(ledgers, models.TabPersonLedger{
			PersonName:     displayNames[k],
			Paid:           float64(paidUnits[k]) / fScale,
			Ate:            float64(ateUnits[k]) / fScale,
			SettledOut:     float64(settledOutUnits[k]) / fScale,
			SettledIn:      float64(settledInUnits[k]) / fScale,
			Net:            float64(net) / fScale,
			PaymentMethods: getPaymentMethods(k),
		})
	}

	// Build DirectBalances by netting each unordered pair {a, b}.
	directEdges := make(map[string]map[string]int64)
	directBalances := make([]models.NetBalance, 0)
	for i := 0; i < len(participantKeys); i++ {
		for j := i + 1; j < len(participantKeys); j++ {
			a, b := participantKeys[i], participantKeys[j]
			netAB := pairDebt[a][b] - pairDebt[b][a]
			if netAB > 0 {
				if directEdges[a] == nil {
					directEdges[a] = make(map[string]int64)
				}
				directEdges[a][b] = netAB
				directBalances = append(directBalances, models.NetBalance{
					From:           displayNames[a],
					To:             displayNames[b],
					Amount:         float64(netAB) / fScale,
					PaymentMethods: getPaymentMethods(b),
				})
			} else if netAB < 0 {
				amt := -netAB
				if directEdges[b] == nil {
					directEdges[b] = make(map[string]int64)
				}
				directEdges[b][a] = amt
				directBalances = append(directBalances, models.NetBalance{
					From:           displayNames[b],
					To:             displayNames[a],
					Amount:         float64(amt) / fScale,
					PaymentMethods: getPaymentMethods(a),
				})
			}
		}
	}
	sort.Slice(directBalances, func(i, j int) bool {
		if directBalances[i].Amount != directBalances[j].Amount {
			return directBalances[i].Amount > directBalances[j].Amount
		}
		if directBalances[i].From != directBalances[j].From {
			return directBalances[i].From < directBalances[j].From
		}
		return directBalances[i].To < directBalances[j].To
	})

	// Build Simplified NetBalances using greedy settlement + multi-hop flow proofs.
	type entry struct {
		key    string
		name   string
		amount int64
	}
	var creditors, debtors []entry
	for _, key := range participantKeys {
		net := nets[key]
		if net >= 1 {
			creditors = append(creditors, entry{key, displayNames[key], net})
		} else if net <= -1 {
			debtors = append(debtors, entry{key, displayNames[key], -net})
		}
	}
	sort.Slice(creditors, func(i, j int) bool {
		if creditors[i].amount != creditors[j].amount {
			return creditors[i].amount > creditors[j].amount
		}
		return creditors[i].name < creditors[j].name
	})
	sort.Slice(debtors, func(i, j int) bool {
		if debtors[i].amount != debtors[j].amount {
			return debtors[i].amount > debtors[j].amount
		}
		return debtors[i].name < debtors[j].name
	})

	type simpEdge struct {
		fromKey string
		toKey   string
		amt     int64
	}
	simpEdges := make([]simpEdge, 0)
	ci, di := 0, 0
	for ci < len(creditors) && di < len(debtors) {
		amt := min(creditors[ci].amount, debtors[di].amount)
		if amt > 0 {
			simpEdges = append(simpEdges, simpEdge{
				fromKey: debtors[di].key,
				toKey:   creditors[ci].key,
				amt:     amt,
			})
		}
		creditors[ci].amount -= amt
		debtors[di].amount -= amt
		if creditors[ci].amount == 0 {
			ci++
		}
		if debtors[di].amount == 0 {
			di++
		}
	}

	// Copy directEdges to mutable residual graph for flow decomposition proofs.
	residual := make(map[string]map[string]int64, len(directEdges))
	for from, targets := range directEdges {
		residual[from] = make(map[string]int64, len(targets))
		for to, amt := range targets {
			residual[from][to] = amt
		}
	}

	simplified := make([]models.NetBalance, 0, len(simpEdges))
	for _, se := range simpEdges {
		rem := se.amt
		if residual[se.fromKey][se.toKey] > 0 {
			used := min(rem, residual[se.fromKey][se.toKey])
			residual[se.fromKey][se.toKey] -= used
			rem -= used
		}
		hopTotals := make(map[[2]string]int64)
		hopOrder := make([][2]string, 0)
		for rem > 0 {
			path := bfsPath(residual, se.fromKey, se.toKey)
			if len(path) < 2 {
				break
			}
			bottleneck := rem
			for i := 0; i < len(path)-1; i++ {
				if cap := residual[path[i]][path[i+1]]; cap < bottleneck {
					bottleneck = cap
				}
			}
			if bottleneck <= 0 {
				break
			}
			for i := 0; i < len(path)-1; i++ {
				edge := [2]string{path[i], path[i+1]}
				residual[path[i]][path[i+1]] -= bottleneck
				if hopTotals[edge] == 0 {
					hopOrder = append(hopOrder, edge)
				}
				hopTotals[edge] += bottleneck
			}
			rem -= bottleneck
		}
		var replaces []string
		if len(hopOrder) > 0 {
			replaces = make([]string, 0, len(hopOrder))
			for _, edge := range hopOrder {
				amtFloat := float64(hopTotals[edge]) / fScale
				replaces = append(replaces, fmt.Sprintf("%s → %s (%s)", displayNames[edge[0]], displayNames[edge[1]], models.FormatCurrencyAmount(amtFloat, currency)))
			}
		}
		simplified = append(simplified, models.NetBalance{
			From:           displayNames[se.fromKey],
			To:             displayNames[se.toKey],
			Amount:         float64(se.amt) / fScale,
			Replaces:       replaces,
			PaymentMethods: getPaymentMethods(se.toKey),
		})
	}

	tab.TotalAmount = float64(totalUnits) / fScale
	tab.UnclaimedItemCount = unclaimedCount
	tab.UnclaimedTotal = float64(unclaimedUnits) / fScale
	tab.PersonLedgers = ledgers
	tab.DirectBalances = directBalances
	tab.NetBalances = simplified
}

func bfsPath(graph map[string]map[string]int64, start, goal string) []string {
	type node struct {
		key  string
		path []string
	}
	visited := map[string]bool{start: true}
	queue := []node{{key: start, path: []string{start}}}
	for len(queue) > 0 {
		cur := queue[0]
		queue = queue[1:]
		if cur.key == goal {
			return cur.path
		}
		// Iterate neighbors deterministically.
		targets := graph[cur.key]
		keys := make([]string, 0, len(targets))
		for k, amt := range targets {
			if amt > 0 && !visited[k] {
				keys = append(keys, k)
			}
		}
		sort.Strings(keys)
		for _, k := range keys {
			visited[k] = true
			nextPath := append(append([]string(nil), cur.path...), k)
			queue = append(queue, node{key: k, path: nextPath})
		}
	}
	return nil
}

// ComputeNetBalances takes a Tab (with Members, Bills, PersonShares preloaded)
// and returns simplified "who owes whom" transactions using greedy settlement.
func ComputeNetBalances(tab *models.Tab) []models.NetBalance {
	ComputeTabSummary(tab)
	return tab.NetBalances
}
