package tab

import (
	billpkg "backend/internal/bill"
	"backend/pkg/models"
	"errors"
	"sort"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrAssignmentConflict = errors.New("bill item changed since it was loaded")
var ErrItemAlreadyPaid = errors.New("item belongs to a paid share")
var ErrDuplicateItemUpdate = errors.New("bill item appears more than once in assignment updates")
var ErrNoParticipants = billpkg.ErrNoParticipants

type BillItemAssignmentsUpdate struct {
	ItemID            uint
	SplitWays         *int
	Assignments       []models.ItemAssignment
	ExpectedUpdatedAt *time.Time
}

type TabRepository interface {
	Create(tab *models.Tab) error
	GetById(id uint) (tab *models.Tab, err error)
	GetAuthById(id uint) (tab *models.Tab, err error)
	GetForFinalization(id uint) (tab *models.Tab, err error)
	Update(tab *models.Tab) error
	Delete(id uint) error
	AddBill(tabID uint, billID uint, billToken string, memberID *uint) error
	CreateBillInTab(bill *models.Bill) error
	UpdateBillInTab(tabID uint, billID uint, updates map[string]any) error
	GetBillInTab(tabID uint, billID uint) (*models.Bill, error)
	RemoveBill(tabID uint, billID uint) error
	UpdateBillItemAssignments(tabID uint, billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error
	UpdateBillItemAssignmentsBatch(tabID uint, billID uint, updates []BillItemAssignmentsUpdate) error
	ToggleBillItemClaim(tabID uint, billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error
	SplitBillUnclaimed(tabID uint, billID uint, participants []string) error
	UpdateBillPersonSharePaid(tabID uint, billID uint, shareID uint, paid bool) error
	CreatePayment(payment *models.TabPayment) error
	DeletePayment(tabID uint, paymentID uint) error
	Finalize(id uint) error
	GetSettlements(tabID uint) ([]models.TabSettlement, error)
	CreateSettlements(settlements []models.TabSettlement) error
	UpdateSettlementPaid(tabID uint, id uint, paid bool) error
	CreateMember(member *models.TabMember) error
	GetMemberByToken(token string) (*models.TabMember, error)
	GetMembersByTabID(tabID uint) ([]models.TabMember, error)
	DeleteMember(tabID uint, memberID uint) error
}

type tabRepository struct {
	db *gorm.DB
}

func refreshTabExpiry(tx *gorm.DB, tabID uint) error {
	expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
	return tx.Model(&models.Tab{}).Where("id = ?", tabID).Update("expires_at", expires).Error
}

func (r *tabRepository) Create(tab *models.Tab) error {
	if tab.ExpiresAt == nil {
		expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
		tab.ExpiresAt = &expires
	}
	return r.db.Create(tab).Error
}

func (r *tabRepository) GetById(id uint) (tab *models.Tab, err error) {
	tab = &models.Tab{}
	err = r.db.
		Preload("Bills.Items.Assignments").
		Preload("Bills.Participants").
		Preload("Bills.PersonShares").
		Preload("Members").
		Preload("Payments", func(db *gorm.DB) *gorm.DB {
			return db.Order("created_at DESC")
		}).
		First(tab, id).Error
	if err != nil {
		return nil, err
	}
	if tab.ExpiresAt != nil && tab.ExpiresAt.Before(time.Now().UTC()) {
		return nil, gorm.ErrRecordNotFound
	}
	return tab, nil
}

func (r *tabRepository) GetAuthById(id uint) (tab *models.Tab, err error) {
	tab = &models.Tab{}
	err = r.db.
		Select("id", "access_token", "finalized", "display_currency", "expires_at").
		First(tab, id).Error
	if err != nil {
		return nil, err
	}
	if tab.ExpiresAt != nil && tab.ExpiresAt.Before(time.Now().UTC()) {
		return nil, gorm.ErrRecordNotFound
	}
	return tab, nil
}

func (r *tabRepository) GetForFinalization(id uint) (tab *models.Tab, err error) {
	tab = &models.Tab{}
	err = r.db.
		Preload("Bills.PersonShares").
		First(tab, id).Error
	return tab, err
}

func (r *tabRepository) Update(tab *models.Tab) error {
	expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
	return r.db.Model(tab).Updates(map[string]any{
		"name":             tab.Name,
		"description":      tab.Description,
		"display_currency": tab.DisplayCurrency,
		"expires_at":       expires,
	}).Error
}

func (r *tabRepository) Delete(id uint) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		var tab models.Tab
		if err := tx.Select("id").First(&tab, id).Error; err != nil {
			return err
		}
		var billIDs []uint
		if err := tx.Model(&models.Bill{}).Where("tab_id = ?", id).Pluck("id", &billIDs).Error; err != nil {
			return err
		}
		if len(billIDs) > 0 {
			var itemIDs []uint
			if err := tx.Model(&models.BillItem{}).Where("bill_id IN ?", billIDs).Pluck("id", &itemIDs).Error; err != nil {
				return err
			}
			if len(itemIDs) > 0 {
				if err := tx.Where("bill_item_id IN ?", itemIDs).Delete(&models.ItemAssignment{}).Error; err != nil {
					return err
				}
			}
			if err := tx.Where("bill_id IN ?", billIDs).Delete(&models.BillItem{}).Error; err != nil {
				return err
			}
			if err := tx.Where("bill_id IN ?", billIDs).Delete(&models.PersonShare{}).Error; err != nil {
				return err
			}
			if tx.Migrator().HasTable("bill_participants") {
				if err := tx.Exec("DELETE FROM bill_participants WHERE bill_id IN ?", billIDs).Error; err != nil {
					return err
				}
			}
			if err := tx.Where("id IN ?", billIDs).Delete(&models.Bill{}).Error; err != nil {
				return err
			}
		}
		if err := tx.Where("tab_id = ?", id).Delete(&models.TabPayment{}).Error; err != nil {
			return err
		}
		if err := tx.Where("tab_id = ?", id).Delete(&models.TabSettlement{}).Error; err != nil {
			return err
		}
		if err := tx.Where("tab_id = ?", id).Delete(&models.TabMember{}).Error; err != nil {
			return err
		}
		return tx.Delete(&models.Tab{}, id).Error
	})
}

func (r *tabRepository) AddBill(tabID uint, billID uint, billToken string, memberID *uint) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		updates := map[string]interface{}{"tab_id": tabID}
		if memberID != nil {
			updates["added_by_member_id"] = *memberID
			updates["paid_by_member_id"] = *memberID
		}
		query := tx.Model(&models.Bill{}).Where("id = ? AND (tab_id IS NULL OR tab_id = ?)", billID, tabID)
		if billToken != "" {
			query = query.Where("access_token = ?", billToken)
		}
		result := query.Updates(updates)
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected == 0 {
			return gorm.ErrRecordNotFound
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) CreateBillInTab(bill *models.Bill) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Create(bill).Error; err != nil {
			return err
		}
		if bill.TabID != nil {
			return refreshTabExpiry(tx, *bill.TabID)
		}
		return nil
	})
}

func (r *tabRepository) GetBillInTab(tabID uint, billID uint) (*models.Bill, error) {
	var bill models.Bill
	if err := r.db.Preload("Items.Assignments").Preload("PersonShares").
		Where("id = ? AND tab_id = ?", billID, tabID).
		First(&bill).Error; err != nil {
		return nil, err
	}
	return &bill, nil
}

func (r *tabRepository) UpdateBillInTab(tabID uint, billID uint, updates map[string]any) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		result := tx.Model(&models.Bill{}).Where("id = ? AND tab_id = ?", billID, tabID).Updates(updates)
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected == 0 {
			return gorm.ErrRecordNotFound
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) RemoveBill(tabID uint, billID uint) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		result := tx.Model(&models.Bill{}).
			Where("id = ? AND tab_id = ?", billID, tabID).
			Updates(map[string]interface{}{
				"tab_id":             nil,
				"added_by_member_id": nil,
				"paid_by_member_id":  nil,
			})
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected == 0 {
			return gorm.ErrRecordNotFound
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) UpdateBillItemAssignments(tabID uint, billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error {
	return r.UpdateBillItemAssignmentsBatch(tabID, billID, []BillItemAssignmentsUpdate{{
		ItemID: itemID, Assignments: assignments, ExpectedUpdatedAt: expectedUpdatedAt,
	}})
}

func (r *tabRepository) UpdateBillItemAssignmentsBatch(tabID uint, billID uint, updates []BillItemAssignmentsUpdate) error {
	if len(updates) == 0 {
		return errors.New("item assignment updates are required")
	}
	updates = append([]BillItemAssignmentsUpdate(nil), updates...)
	sort.Slice(updates, func(i, j int) bool { return updates[i].ItemID < updates[j].ItemID })
	for i := 1; i < len(updates); i++ {
		if updates[i-1].ItemID == updates[i].ItemID {
			return ErrDuplicateItemUpdate
		}
	}

	return r.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("id = ? AND tab_id = ?", billID, tabID).
			First(&bill).Error; err != nil {
			return err
		}

		for _, update := range updates {
			var item models.BillItem
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND bill_id = ?", update.ItemID, billID).First(&item).Error; err != nil {
				return err
			}
			if update.ExpectedUpdatedAt != nil && !item.UpdatedAt.Equal(*update.ExpectedUpdatedAt) {
				return ErrAssignmentConflict
			}
		}

		paidByName, err := loadTabBillPaidMap(tx, billID)
		if err != nil {
			return err
		}
		now := time.Now()
		for _, update := range updates {
			var currentAssignments []models.ItemAssignment
			if err := tx.Where("bill_item_id = ?", update.ItemID).Find(&currentAssignments).Error; err != nil {
				return err
			}
			if !billpkg.PreservesPaidAssignments(currentAssignments, update.Assignments, paidByName) {
				return ErrItemAlreadyPaid
			}
			update.Assignments = billpkg.PreserveAssignmentClaimTimes(currentAssignments, update.Assignments)

			if err := replaceTabItemAssignments(tx, update.ItemID, update.Assignments); err != nil {
				return err
			}
			itemUpdates := map[string]any{"updated_at": now}
			if update.SplitWays != nil {
				itemUpdates["split_ways"] = models.NormalizeSplitWays(*update.SplitWays)
			}
			if err := tx.Model(&models.BillItem{}).Where("id = ?", update.ItemID).Updates(itemUpdates).Error; err != nil {
				return err
			}
		}

		if err := rebuildTabBillShares(tx, billID, bill.LazyMode, paidByName); err != nil {
			return err
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) ToggleBillItemClaim(tabID uint, billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("id = ? AND tab_id = ?", billID, tabID).
			First(&bill).Error; err != nil {
			return err
		}
		var item models.BillItem
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("id = ? AND bill_id = ?", itemID, billID).
			First(&item).Error; err != nil {
			return err
		}
		paidByName, err := loadTabBillPaidMap(tx, billID)
		if err != nil {
			return err
		}
		var currentAssignments []models.ItemAssignment
		if err := tx.Where("bill_item_id = ?", itemID).Find(&currentAssignments).Error; err != nil {
			return err
		}
		ways := item.SplitWays
		if splitWays != nil {
			ways = *splitWays
		}
		next, normalizedWays, err := billpkg.ToggleSlotClaim(currentAssignments, ways, personName, !setSplitOnly, paidByName)
		if err != nil {
			if errors.Is(err, billpkg.ErrItemAlreadyPaid) {
				return ErrItemAlreadyPaid
			}
			return err
		}
		next = billpkg.PreserveAssignmentClaimTimes(currentAssignments, next)
		if err := replaceTabItemAssignments(tx, itemID, next); err != nil {
			return err
		}
		if err := tx.Model(&models.BillItem{}).Where("id = ?", itemID).Updates(map[string]any{
			"split_ways": normalizedWays,
			"updated_at": time.Now(),
		}).Error; err != nil {
			return err
		}
		if err := rebuildTabBillShares(tx, billID, true, paidByName); err != nil {
			return err
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) SplitBillUnclaimed(tabID uint, billID uint, participants []string) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		var tab models.Tab
		if err := tx.Preload("Bills.Items.Assignments").First(&tab, tabID).Error; err != nil {
			return err
		}
		var target *models.Bill
		for i := range tab.Bills {
			if tab.Bills[i].ID == billID {
				target = &tab.Bills[i]
				break
			}
		}
		if target == nil {
			return gorm.ErrRecordNotFound
		}
		paidByName, err := loadTabBillPaidMap(tx, billID)
		if err != nil {
			return err
		}

		// Default participant pool: claimers on this bill, else anyone active on this tab.
		pool := collectParticipants(participants, []models.Bill{*target})
		if len(pool) == 0 {
			pool = collectParticipants(nil, tab.Bills)
		}
		if len(pool) == 0 {
			return ErrNoParticipants
		}

		now := time.Now()
		for _, item := range target.Items {
			next, changed := billpkg.DistributeUnclaimedEvenly(item.Assignments, pool, paidByName)
			if !changed {
				continue
			}
			next = billpkg.PreserveAssignmentClaimTimes(item.Assignments, next)
			if err := replaceTabItemAssignments(tx, item.ID, next); err != nil {
				return err
			}
			if err := tx.Model(&models.BillItem{}).Where("id = ?", item.ID).Updates(map[string]any{
				"updated_at": now,
			}).Error; err != nil {
				return err
			}
		}
		if err := rebuildTabBillShares(tx, billID, true, paidByName); err != nil {
			return err
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func collectParticipants(explicit []string, bills []models.Bill) []string {
	var pool []string
	seen := make(map[string]bool)
	add := func(raw string) {
		name := strings.TrimSpace(raw)
		k := strings.ToLower(name)
		if name == "" || seen[k] {
			return
		}
		seen[k] = true
		pool = append(pool, name)
	}
	for _, p := range explicit {
		add(p)
	}
	if len(pool) > 0 {
		return pool
	}
	for _, b := range bills {
		for _, item := range b.Items {
			for _, a := range item.Assignments {
				add(a.PersonName)
			}
		}
	}
	return pool
}

func loadTabBillPaidMap(tx *gorm.DB, billID uint) (map[string]bool, error) {
	var existingShares []models.PersonShare
	if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("bill_id = ?", billID).Find(&existingShares).Error; err != nil {
		return nil, err
	}
	paidByName := make(map[string]bool, len(existingShares))
	for _, share := range existingShares {
		paidByName[strings.ToLower(share.PersonName)] = share.Paid
	}
	return paidByName, nil
}

func replaceTabItemAssignments(tx *gorm.DB, itemID uint, assignments []models.ItemAssignment) error {
	if err := tx.Where("bill_item_id = ?", itemID).Delete(&models.ItemAssignment{}).Error; err != nil {
		return err
	}
	for i := range assignments {
		assignments[i].ID = 0
		assignments[i].BillItemID = itemID
	}
	if len(assignments) > 0 {
		return tx.Create(&assignments).Error
	}
	return nil
}

func rebuildTabBillShares(tx *gorm.DB, billID uint, lazyMode bool, paidByName map[string]bool) error {
	if err := tx.Where("bill_id = ?", billID).Delete(&models.PersonShare{}).Error; err != nil {
		return err
	}
	var refreshed models.Bill
	if err := tx.Preload("Items.Assignments").Where("id = ?", billID).First(&refreshed).Error; err != nil {
		return err
	}
	shares := billpkg.BuildPersonShares(&refreshed)
	if lazyMode {
		shares = billpkg.BuildLazyPersonShares(&refreshed)
	}
	for i := range shares {
		shares[i].Paid = paidByName[strings.ToLower(shares[i].PersonName)]
	}
	if len(shares) > 0 {
		return tx.Create(&shares).Error
	}
	return nil
}

func (r *tabRepository) UpdateBillPersonSharePaid(tabID uint, billID uint, shareID uint, paid bool) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND tab_id = ?", billID, tabID).First(&bill).Error; err != nil {
			return err
		}
		var share models.PersonShare
		if err := tx.Joins("JOIN bills ON bills.id = person_shares.bill_id").Where("person_shares.id = ? AND person_shares.bill_id = ? AND bills.tab_id = ?", shareID, billID, tabID).First(&share).Error; err != nil {
			return err
		}
		if err := tx.Model(&models.PersonShare{}).Where("id = ?", shareID).Update("paid", paid).Error; err != nil {
			return err
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) CreatePayment(payment *models.TabPayment) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		if err := tx.Create(payment).Error; err != nil {
			return err
		}
		return refreshTabExpiry(tx, payment.TabID)
	})
}

func (r *tabRepository) DeletePayment(tabID uint, paymentID uint) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		result := tx.Where("id = ? AND tab_id = ?", paymentID, tabID).Delete(&models.TabPayment{})
		if result.Error != nil {
			return result.Error
		}
		if result.RowsAffected == 0 {
			return gorm.ErrRecordNotFound
		}
		return refreshTabExpiry(tx, tabID)
	})
}

func (r *tabRepository) Finalize(id uint) error {
	now := time.Now()
	return r.db.Model(&models.Tab{}).Where("id = ?", id).Updates(map[string]interface{}{
		"finalized":    true,
		"finalized_at": now,
	}).Error
}

func (r *tabRepository) GetSettlements(tabID uint) ([]models.TabSettlement, error) {
	var settlements []models.TabSettlement
	err := r.db.Where("tab_id = ?", tabID).Order("amount DESC").Find(&settlements).Error
	return settlements, err
}

func (r *tabRepository) CreateSettlements(settlements []models.TabSettlement) error {
	return r.db.Create(&settlements).Error
}

func (r *tabRepository) UpdateSettlementPaid(tabID uint, id uint, paid bool) error {
	result := r.db.Model(&models.TabSettlement{}).Where("id = ? AND tab_id = ?", id, tabID).Update("paid", paid)
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

func (r *tabRepository) CreateMember(member *models.TabMember) error {
	return r.db.Create(member).Error
}

func (r *tabRepository) GetMemberByToken(token string) (*models.TabMember, error) {
	member := &models.TabMember{}
	err := r.db.Where("member_token = ?", token).First(member).Error
	return member, err
}

func (r *tabRepository) GetMembersByTabID(tabID uint) ([]models.TabMember, error) {
	var members []models.TabMember
	err := r.db.Where("tab_id = ?", tabID).Order("joined_at ASC").Find(&members).Error
	return members, err
}

func (r *tabRepository) DeleteMember(tabID uint, memberID uint) error {
	result := r.db.Where("id = ? AND tab_id = ? AND role <> ?", memberID, tabID, "creator").Delete(&models.TabMember{})
	if result.Error != nil {
		return result.Error
	}
	if result.RowsAffected == 0 {
		return gorm.ErrRecordNotFound
	}
	return nil
}

func NewTabRepository(db *gorm.DB) TabRepository {
	return &tabRepository{db: db}
}
