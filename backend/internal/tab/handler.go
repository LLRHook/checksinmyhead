package tab

import (
	billpkg "backend/internal/bill"
	"backend/pkg/config"
	"backend/pkg/models"
	"backend/pkg/safehttp"
	"backend/pkg/security"
	"context"
	"crypto/subtle"
	"errors"
	"fmt"
	"log"
	"math"
	"strconv"
	"strings"
	"time"

	"github.com/gin-gonic/gin"
	"gorm.io/gorm"
)

type RateLookup interface {
	GetExchangeRate(ctx context.Context, base, quote string) (models.ExchangeRateQuote, error)
}

type TabHandler struct {
	service TabService
	rates   RateLookup
}

func NewTabHandler(service TabService, rates ...RateLookup) *TabHandler {
	var rateLookup RateLookup
	if len(rates) > 0 {
		rateLookup = rates[0]
	}
	return &TabHandler{service: service, rates: rateLookup}
}

func (h *TabHandler) getTabAndValidate(c *gin.Context) *models.Tab {
	return h.getTabWithLookup(c, h.service.GetTab)
}

func (h *TabHandler) getTabAuthAndValidate(c *gin.Context) *models.Tab {
	return h.getTabWithLookup(c, h.service.GetTabAuth)
}

func (h *TabHandler) getTabWithLookup(
	c *gin.Context,
	lookup func(uint) (*models.Tab, error),
) *models.Tab {
	id := c.Param("id")
	token := safehttp.AccessToken(c)
	if id == "" {
		c.JSON(400, gin.H{"error": "bad id"})
		return nil
	}
	idUint, err := strconv.ParseUint(id, 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid id format"})
		return nil
	}
	tab, err := lookup(uint(idUint))
	if err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "tab not found"})
			return nil
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return nil
	}
	if subtle.ConstantTimeCompare([]byte(token), []byte(tab.AccessToken)) != 1 {
		c.JSON(403, gin.H{"error": "token mismatch"})
		return nil
	}
	return tab
}

func (h *TabHandler) getMemberFromQuery(c *gin.Context, tabID uint) *models.TabMember {
	memberToken := c.GetHeader("X-Member-Token")
	if memberToken == "" {
		memberToken = c.Query("m")
	}
	if memberToken == "" {
		return nil
	}
	member, err := h.service.GetMemberByToken(memberToken)
	if err != nil || member.TabID != tabID {
		return nil
	}
	return member
}

func (h *TabHandler) CreateTab(c *gin.Context) {
	var body struct {
		Name               string `json:"name"`
		Description        string `json:"description"`
		CreatorDisplayName string `json:"creator_display_name"`
		DisplayCurrency    string `json:"display_currency"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}

	displayCurrency := normalizeTabCurrency(body.DisplayCurrency)
	expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
	tab := models.Tab{
		Name:            security.SanitizeString(body.Name),
		Description:     security.SanitizeString(body.Description),
		DisplayCurrency: displayCurrency,
		ExpiresAt:       &expires,
	}

	token, err := security.GenerateSecureToken()
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	tab.AccessToken = token

	if err := h.service.CreateTab(&tab); err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}

	resp := gin.H{
		"tab_id":           tab.ID,
		"access_token":     token,
		"display_currency": tab.DisplayCurrency,
		"expires_at":       tab.ExpiresAt,
		"share_url":        fmt.Sprintf("%s/t/%d?t=%s", config.AppDomain(), tab.ID, token),
	}

	creatorName := security.SanitizeString(body.CreatorDisplayName)
	if creatorName != "" {
		if member, err := h.service.JoinTabAsCreator(tab.ID, creatorName); err == nil {
			resp["member_token"] = member.MemberToken
			resp["member_id"] = member.ID
		}
	}

	c.JSON(201, resp)
}

func (h *TabHandler) GetTab(c *gin.Context) {
	tab := h.getTabAndValidate(c)
	if tab == nil {
		return
	}
	tab.AccessToken = ""
	c.JSON(200, tab)
}

func (h *TabHandler) DeleteTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	if err := h.service.DeleteTab(tab.ID); err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "tab not found"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "deleted"})
}

func (h *TabHandler) AddBillToTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}

	var body struct {
		BillID            uint                   `json:"bill_id"`
		BillToken         string                 `json:"bill_token"`
		Name              string                 `json:"name"`
		PaidByName        string                 `json:"paid_by_name"`
		CurrencyCode      string                 `json:"currency_code"`
		Subtotal          float64                `json:"subtotal"`
		Tax               float64                `json:"tax"`
		TaxIncluded       bool                   `json:"tax_included"`
		ServiceCharge     float64                `json:"service_charge"`
		TipAmount         float64                `json:"tip_amount"`
		TipPercentage     float64                `json:"tip_percentage"`
		Total             float64                `json:"total"`
		CardOverrideTotal *float64               `json:"card_override_total"`
		SplitWays         int                    `json:"split_ways"`
		LazyMode          *bool                  `json:"lazy_mode"`
		PaymentMethods    []models.PaymentMethod `json:"payment_methods"`
		PreAssignedNames  []string               `json:"pre_assigned_names"`
		Items             []struct {
			Name      string  `json:"name"`
			Price     float64 `json:"price"`
			SplitWays int     `json:"split_ways"`
		} `json:"items"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}

	// Legacy path: attach an existing standalone bill.
	if body.BillID > 0 {
		var memberID *uint
		if member := h.getMemberFromQuery(c, tab.ID); member != nil {
			memberID = &member.ID
		}
		if err := h.service.AddBillToTab(tab.ID, body.BillID, body.BillToken, memberID); err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				c.JSON(404, gin.H{"error": "bill not found"})
				return
			}
			log.Printf("internal error: %v", err)
			c.JSON(500, gin.H{"error": "an internal error occurred"})
			return
		}
		c.JSON(200, gin.H{"status": "ok"})
		return
	}

	// Direct zero-roster path: create a bill inline inside the trip tab.
	name := security.SanitizeString(body.Name)
	paidBy := security.SanitizeString(body.PaidByName)
	if runes := []rune(paidBy); len(runes) > 30 {
		paidBy = strings.TrimSpace(string(runes[:30]))
	}
	if name == "" || paidBy == "" || body.Total <= 0 || math.IsNaN(body.Total) || math.IsInf(body.Total, 0) {
		c.JSON(400, gin.H{"error": "name, paid_by_name, and positive total are required"})
		return
	}

	billCurrency := normalizeTabCurrency(body.CurrencyCode)
	settlementCurrency := normalizeTabCurrency(tab.DisplayCurrency)
	lazyMode := true
	if body.LazyMode != nil {
		lazyMode = *body.LazyMode
	}

	subtotal := body.Subtotal
	if subtotal <= 0 {
		if len(body.Items) > 0 {
			for _, it := range body.Items {
				subtotal += it.Price
			}
		} else {
			subtotal = body.Total - body.ServiceCharge - body.TipAmount
			if !body.TaxIncluded {
				subtotal -= body.Tax
			}
			if subtotal <= 0 {
				subtotal = body.Total
			}
		}
	}

	items := make([]models.BillItem, 0, max(1, len(body.Items)))
	if len(body.Items) == 0 {
		ways := models.NormalizeSplitWays(body.SplitWays)
		item := models.BillItem{
			Name:      name,
			Price:     models.RoundCurrency(subtotal, billCurrency),
			SplitWays: ways,
		}
		if len(body.PreAssignedNames) > 0 {
			var assignments []models.ItemAssignment
			for _, raw := range body.PreAssignedNames {
				n := security.SanitizeString(raw)
				if n == "" || len([]rune(n)) > 30 {
					continue
				}
				next, newWays, err := billpkg.ToggleSlotClaim(assignments, ways, n, true, nil)
				if err == nil {
					assignments = next
					ways = newWays
				}
			}
			item.SplitWays = ways
			item.Assignments = assignments
		}
		items = append(items, item)
	} else {
		for _, it := range body.Items {
			itName := security.SanitizeString(it.Name)
			if itName == "" {
				continue
			}
			items = append(items, models.BillItem{
				Name:      itName,
				Price:     models.RoundCurrency(it.Price, billCurrency),
				SplitWays: models.NormalizeSplitWays(it.SplitWays),
			})
		}
	}

	billToken, err := security.GenerateSecureToken()
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}

	methods := make([]models.PaymentMethod, 0, len(body.PaymentMethods))
	for _, pm := range body.PaymentMethods {
		pmName := security.SanitizeString(pm.Name)
		pmID := security.SanitizeString(pm.Identifier)
		if pmName != "" && pmID != "" {
			methods = append(methods, models.PaymentMethod{Name: pmName, Identifier: pmID})
		}
	}

	expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
	tabIDCopy := tab.ID
	newBill := models.Bill{
		TabID:              &tabIDCopy,
		LazyMode:           lazyMode,
		Name:               name,
		PaidByName:         paidBy,
		Subtotal:           models.RoundCurrency(subtotal, billCurrency),
		Tax:                models.RoundCurrency(body.Tax, billCurrency),
		TaxIncluded:        body.TaxIncluded,
		ServiceCharge:      models.RoundCurrency(body.ServiceCharge, billCurrency),
		TipAmount:          models.RoundCurrency(body.TipAmount, billCurrency),
		TipPercentage:      body.TipPercentage,
		Total:              models.RoundCurrency(body.Total, billCurrency),
		CurrencyCode:       billCurrency,
		DisplayCurrency:    settlementCurrency,
		SettlementCurrency: settlementCurrency,
		PaymentMethods:     methods,
		Items:              items,
		AccessToken:        billToken,
		Date:               time.Now(),
		ExpiresAt:          &expires,
	}

	// Lock settlement conversion rate (exact card-post override wins over FX API).
	today := time.Now().UTC().Format("2006-01-02")
	if body.CardOverrideTotal != nil && *body.CardOverrideTotal > 0 {
		override := models.RoundCurrency(*body.CardOverrideTotal, settlementCurrency)
		rate := override / newBill.Total
		newBill.CardOverrideTotal = &override
		newBill.SettlementTotal = override
		newBill.SettlementExchangeRate = rate
		newBill.DisplayTotal = &override
		newBill.ExchangeRate = &rate
		newBill.ExchangeRateSource = "card-override"
		newBill.ExchangeRateDate = today
	} else if billCurrency == settlementCurrency {
		st := models.RoundCurrency(newBill.Total, settlementCurrency)
		rate := 1.0
		newBill.SettlementTotal = st
		newBill.SettlementExchangeRate = rate
		newBill.DisplayTotal = &st
		newBill.ExchangeRate = &rate
		newBill.ExchangeRateSource = "same-currency"
		newBill.ExchangeRateDate = today
	} else {
		if h.rates == nil {
			c.JSON(503, gin.H{"error": "currency conversion is temporarily unavailable"})
			return
		}
		quote, err := h.rates.GetExchangeRate(c.Request.Context(), billCurrency, settlementCurrency)
		if err != nil {
			if errors.Is(err, billpkg.ErrInvalidCurrency) {
				c.JSON(400, gin.H{"error": "unsupported currency code"})
				return
			}
			c.JSON(503, gin.H{"error": "daily exchange rate is unavailable; enter exact card amount"})
			return
		}
		st := models.RoundCurrency(newBill.Total*quote.Rate, settlementCurrency)
		rate := quote.Rate
		newBill.SettlementTotal = st
		newBill.SettlementExchangeRate = rate
		newBill.DisplayTotal = &st
		newBill.ExchangeRate = &rate
		newBill.ExchangeRateSource = quote.Source
		newBill.ExchangeRateDate = quote.Date
	}

	// Populate legacy USD audit columns cleanly.
	if settlementCurrency == "USD" {
		newBill.USDTotal = newBill.SettlementTotal
		if newBill.Total > 0 {
			newBill.USDExchangeRate = newBill.SettlementTotal / newBill.Total
		} else {
			newBill.USDExchangeRate = 1
		}
	} else if billCurrency == "USD" {
		newBill.USDExchangeRate = 1
		newBill.USDTotal = newBill.Total
	} else if h.rates != nil {
		if usdQuote, err := h.rates.GetExchangeRate(c.Request.Context(), billCurrency, "USD"); err == nil {
			newBill.USDExchangeRate = usdQuote.Rate
			newBill.USDTotal = models.RoundCurrency(newBill.Total*usdQuote.Rate, "USD")
		}
	}

	if newBill.LazyMode {
		newBill.PersonShares = billpkg.BuildLazyPersonShares(&newBill)
	}

	if err := h.service.CreateBillInTab(&newBill); err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}

	updatedTab, err := h.service.GetTab(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab.AccessToken = ""
	c.JSON(201, gin.H{
		"status":  "ok",
		"bill_id": newBill.ID,
		"tab":     updatedTab,
	})
}

func (h *TabHandler) UpdateBillInTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	existing, err := h.service.GetBillInTab(tab.ID, uint(billID))
	if err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "bill not found in tab"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}

	var body struct {
		Name              *string                 `json:"name"`
		PaidByName        *string                 `json:"paid_by_name"`
		CardOverrideTotal *float64                `json:"card_override_total"`
		PaymentMethods    *[]models.PaymentMethod `json:"payment_methods"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}
	updates := make(map[string]any)
	if body.Name != nil {
		if n := security.SanitizeString(*body.Name); n != "" {
			updates["name"] = n
		}
	}
	if body.PaidByName != nil {
		p := security.SanitizeString(*body.PaidByName)
		if runes := []rune(p); len(runes) > 30 {
			p = strings.TrimSpace(string(runes[:30]))
		}
		if p != "" {
			updates["paid_by_name"] = p
		}
	}
	if body.CardOverrideTotal != nil && *body.CardOverrideTotal > 0 {
		sc := normalizeTabCurrency(tab.DisplayCurrency)
		override := models.RoundCurrency(*body.CardOverrideTotal, sc)
		updates["card_override_total"] = override
		updates["settlement_currency"] = sc
		updates["settlement_total"] = override
		updates["display_total"] = override
		updates["exchange_rate_source"] = "card-override"
		updates["exchange_rate_date"] = time.Now().UTC().Format("2006-01-02")
		if existing.Total > 0 {
			rate := override / existing.Total
			updates["settlement_exchange_rate"] = rate
			updates["exchange_rate"] = rate
			if sc == "USD" {
				updates["usd_total"] = override
				updates["usd_exchange_rate"] = rate
			}
		}
	}
	if body.PaymentMethods != nil {
		methods := make([]models.PaymentMethod, 0, len(*body.PaymentMethods))
		for _, pm := range *body.PaymentMethods {
			if pmName := security.SanitizeString(pm.Name); pmName != "" {
				if pmID := security.SanitizeString(pm.Identifier); pmID != "" {
					methods = append(methods, models.PaymentMethod{Name: pmName, Identifier: pmID})
				}
			}
		}
		updates["payment_methods"] = methods
	}
	if len(updates) > 0 {
		if err := h.service.UpdateBillInTab(tab.ID, uint(billID), updates); err != nil {
			log.Printf("internal error: %v", err)
			c.JSON(500, gin.H{"error": "an internal error occurred"})
			return
		}
	}
	updatedTab, err := h.service.GetTab(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab.AccessToken = ""
	c.JSON(200, updatedTab)
}

func (h *TabHandler) RemoveBillFromTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	if err := h.service.RemoveBillFromTab(tab.ID, uint(billID)); err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "bill not found in tab"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) UpdateBillItemAssignments(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	itemID, err := strconv.ParseUint(c.Param("itemId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid item id"})
		return
	}
	var body struct {
		ExpectedUpdatedAt *string                     `json:"expected_updated_at"`
		Assignments       []models.RawAssignmentInput `json:"assignments"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}
	assignments, errMsg := models.ValidateAssignmentInputs(body.Assignments)
	if errMsg != "" {
		c.JSON(400, gin.H{"error": errMsg})
		return
	}
	expectedUpdatedAt, parseErr := models.ParseExpectedUpdatedAt(body.ExpectedUpdatedAt)
	if parseErr != nil {
		c.JSON(400, gin.H{"error": "invalid expected_updated_at"})
		return
	}
	if err := h.service.UpdateBillItemAssignments(tab.ID, uint(billID), uint(itemID), assignments, expectedUpdatedAt); err != nil {
		if errors.Is(err, ErrAssignmentConflict) {
			c.JSON(409, gin.H{"error": "item changed; refresh and try again"})
			return
		}
		if errors.Is(err, ErrItemAlreadyPaid) {
			c.JSON(409, gin.H{"error": "paid shares cannot be changed"})
			return
		}
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "bill item not found"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) UpdateBillItemAssignmentsBatch(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	var body struct {
		Updates []struct {
			ItemID            uint                        `json:"item_id"`
			SplitWays         *int                        `json:"split_ways"`
			ExpectedUpdatedAt *string                     `json:"expected_updated_at"`
			Assignments       []models.RawAssignmentInput `json:"assignments"`
		} `json:"updates"`
	}
	if err := c.ShouldBindJSON(&body); err != nil || len(body.Updates) == 0 {
		c.JSON(400, gin.H{"error": "item updates are required"})
		return
	}
	updates := make([]BillItemAssignmentsUpdate, 0, len(body.Updates))
	seenItems := make(map[uint]struct{}, len(body.Updates))
	for _, itemUpdate := range body.Updates {
		if itemUpdate.ItemID == 0 {
			c.JSON(400, gin.H{"error": "invalid item id"})
			return
		}
		if _, exists := seenItems[itemUpdate.ItemID]; exists {
			c.JSON(400, gin.H{"error": "duplicate item update"})
			return
		}
		seenItems[itemUpdate.ItemID] = struct{}{}
		assignments, errMsg := models.ValidateAssignmentInputs(itemUpdate.Assignments)
		if errMsg != "" {
			c.JSON(400, gin.H{"error": errMsg})
			return
		}
		expectedUpdatedAt, parseErr := models.ParseExpectedUpdatedAt(itemUpdate.ExpectedUpdatedAt)
		if parseErr != nil {
			c.JSON(400, gin.H{"error": "invalid expected_updated_at"})
			return
		}
		updates = append(updates, BillItemAssignmentsUpdate{
			ItemID: itemUpdate.ItemID, SplitWays: itemUpdate.SplitWays, Assignments: assignments, ExpectedUpdatedAt: expectedUpdatedAt,
		})
	}
	if err := h.service.UpdateBillItemAssignmentsBatch(tab.ID, uint(billID), updates); err != nil {
		switch {
		case errors.Is(err, ErrAssignmentConflict):
			c.JSON(409, gin.H{"error": "item changed; refresh and try again"})
		case errors.Is(err, ErrItemAlreadyPaid):
			c.JSON(409, gin.H{"error": "paid shares cannot be changed"})
		case errors.Is(err, gorm.ErrRecordNotFound):
			c.JSON(404, gin.H{"error": "bill item not found"})
		default:
			log.Printf("internal error: %v", err)
			c.JSON(500, gin.H{"error": "an internal error occurred"})
		}
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) ToggleBillItemClaim(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	itemID, err := strconv.ParseUint(c.Param("itemId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid item id"})
		return
	}
	var body struct {
		PersonName   string `json:"person_name"`
		SplitWays    *int   `json:"split_ways"`
		SetSplitOnly bool   `json:"set_split_only"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}
	name := security.SanitizeString(body.PersonName)
	if !body.SetSplitOnly && (name == "" || len([]rune(name)) > 30) {
		c.JSON(400, gin.H{"error": "person_name must be 1-30 characters"})
		return
	}
	if err := h.service.ToggleBillItemClaim(tab.ID, uint(billID), uint(itemID), name, body.SplitWays, body.SetSplitOnly); err != nil {
		switch {
		case errors.Is(err, ErrItemAlreadyPaid):
			c.JSON(409, gin.H{"error": "paid shares cannot be changed"})
		case errors.Is(err, gorm.ErrRecordNotFound):
			c.JSON(404, gin.H{"error": "bill item not found"})
		default:
			log.Printf("internal error: %v", err)
			c.JSON(500, gin.H{"error": "an internal error occurred"})
		}
		return
	}
	updatedTab, err := h.service.GetTab(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab.AccessToken = ""
	c.JSON(200, updatedTab)
}

func (h *TabHandler) SplitBillUnclaimed(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	var body struct {
		Participants []string `json:"participants"`
	}
	_ = c.ShouldBindJSON(&body)
	sanitized := make([]string, 0, len(body.Participants))
	for _, p := range body.Participants {
		if n := security.SanitizeString(p); n != "" && len([]rune(n)) <= 30 {
			sanitized = append(sanitized, n)
		}
	}
	if err := h.service.SplitBillUnclaimed(tab.ID, uint(billID), sanitized); err != nil {
		switch {
		case errors.Is(err, ErrNoParticipants):
			c.JSON(400, gin.H{"error": "at least one participant required"})
		case errors.Is(err, gorm.ErrRecordNotFound):
			c.JSON(404, gin.H{"error": "bill not found in tab"})
		default:
			log.Printf("internal error: %v", err)
			c.JSON(500, gin.H{"error": "an internal error occurred"})
		}
		return
	}
	updatedTab, err := h.service.GetTab(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab.AccessToken = ""
	c.JSON(200, updatedTab)
}

func (h *TabHandler) UpdateBillPersonSharePaid(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	billID, err := strconv.ParseUint(c.Param("billId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid bill id"})
		return
	}
	shareID, err := strconv.ParseUint(c.Param("shareId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid share id"})
		return
	}
	var body struct {
		Paid *bool `json:"paid"`
	}
	if err := c.ShouldBindJSON(&body); err != nil || body.Paid == nil {
		c.JSON(400, gin.H{"error": "paid field required"})
		return
	}
	if err := h.service.UpdateBillPersonSharePaid(tab.ID, uint(billID), uint(shareID), *body.Paid); err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "share not found"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) CreatePayment(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	var body struct {
		From   string  `json:"from"`
		To     string  `json:"to"`
		Amount float64 `json:"amount"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}
	from := security.SanitizeString(body.From)
	to := security.SanitizeString(body.To)
	if from == "" || to == "" || strings.EqualFold(from, to) || body.Amount <= 0 || math.IsNaN(body.Amount) || math.IsInf(body.Amount, 0) {
		c.JSON(400, gin.H{"error": "valid from, to, and positive amount are required"})
		return
	}
	payment := models.TabPayment{
		TabID:    tab.ID,
		FromName: from,
		ToName:   to,
		Amount:   models.RoundCurrency(body.Amount, tab.DisplayCurrency),
	}
	if err := h.service.CreatePayment(&payment); err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab, err := h.service.GetTab(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab.AccessToken = ""
	c.JSON(201, updatedTab)
}

func (h *TabHandler) DeletePayment(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	paymentID, err := strconv.ParseUint(c.Param("paymentId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid payment id"})
		return
	}
	if err := h.service.DeletePayment(tab.ID, uint(paymentID)); err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "payment not found"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab, err := h.service.GetTab(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	updatedTab.AccessToken = ""
	c.JSON(200, updatedTab)
}

func (h *TabHandler) UpdateTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	var body struct {
		Name            *string `json:"name"`
		Description     *string `json:"description"`
		DisplayCurrency *string `json:"display_currency"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}
	update := &models.Tab{ID: tab.ID}
	if body.Name != nil {
		update.Name = security.SanitizeString(*body.Name)
	}
	if body.Description != nil {
		update.Description = security.SanitizeString(*body.Description)
	}
	if body.DisplayCurrency != nil {
		currency := strings.ToUpper(strings.TrimSpace(*body.DisplayCurrency))
		if len(currency) != 3 {
			c.JSON(400, gin.H{"error": "invalid display currency"})
			return
		}
		update.DisplayCurrency = currency
	}
	if err := h.service.UpdateTab(update); err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) FinalizeTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	settlements, err := h.service.FinalizeTab(tab.ID)
	if err != nil {
		c.JSON(400, gin.H{"error": err.Error()})
		return
	}
	c.JSON(200, settlements)
}

func (h *TabHandler) GetSettlements(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	settlements, err := h.service.GetSettlements(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, settlements)
}

func (h *TabHandler) UpdateSettlement(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	settlementID, err := strconv.ParseUint(c.Param("settlementId"), 10, 32)
	if err != nil {
		c.JSON(400, gin.H{"error": "invalid settlement id"})
		return
	}
	var body struct {
		Paid *bool `json:"paid"`
	}
	if err := c.ShouldBindJSON(&body); err != nil || body.Paid == nil {
		c.JSON(400, gin.H{"error": "paid field required"})
		return
	}
	if err := h.service.UpdateSettlementPaid(tab.ID, uint(settlementID), *body.Paid); err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "settlement not found"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) JoinTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	if existing := h.getMemberFromQuery(c, tab.ID); existing != nil {
		c.JSON(200, gin.H{
			"member_id":    existing.ID,
			"member_token": existing.MemberToken,
			"display_name": existing.DisplayName,
			"role":         existing.Role,
		})
		return
	}
	var body struct {
		DisplayName string `json:"display_name"`
	}
	if err := c.ShouldBindJSON(&body); err != nil {
		c.JSON(400, gin.H{"error": "bad request"})
		return
	}
	name := security.SanitizeString(body.DisplayName)
	if name == "" || len([]rune(name)) > 30 {
		c.JSON(400, gin.H{"error": "display_name must be 1-30 characters"})
		return
	}
	member, err := h.service.JoinTab(tab.ID, name)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(201, gin.H{
		"member_id":    member.ID,
		"member_token": member.MemberToken,
		"display_name": member.DisplayName,
		"role":         member.Role,
	})
}

func (h *TabHandler) LeaveTab(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	member := h.getMemberFromQuery(c, tab.ID)
	if member == nil {
		c.JSON(403, gin.H{"error": "member token required"})
		return
	}
	if member.Role == "creator" {
		c.JSON(400, gin.H{"error": "the tab creator cannot leave the tab"})
		return
	}
	if err := h.service.DeleteMember(tab.ID, member.ID); err != nil {
		if errors.Is(err, gorm.ErrRecordNotFound) {
			c.JSON(404, gin.H{"error": "member not found"})
			return
		}
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, gin.H{"status": "ok"})
}

func (h *TabHandler) GetMembers(c *gin.Context) {
	tab := h.getTabAuthAndValidate(c)
	if tab == nil {
		return
	}
	members, err := h.service.GetMembers(tab.ID)
	if err != nil {
		log.Printf("internal error: %v", err)
		c.JSON(500, gin.H{"error": "an internal error occurred"})
		return
	}
	c.JSON(200, members)
}
