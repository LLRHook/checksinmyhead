package tab

import (
	billpkg "backend/internal/bill"
	"backend/pkg/models"
	"errors"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

var ErrItemAlreadyPaid = errors.New("item belongs to a paid share")
var ErrNoParticipants = billpkg.ErrNoParticipants

type TabRepository interface {
	Create(tab *models.Tab) error
	GetById(id uint) (tab *models.Tab, err error)
	GetAuthById(id uint) (tab *models.Tab, err error)
	Update(tab *models.Tab) error
	Delete(id uint) error
	AddBill(tabID uint, billID uint, billToken string) error
	CreateBillInTab(bill *models.Bill) error
	UpdateBillInTab(tabID uint, billID uint, updates map[string]any) error
	GetBillInTab(tabID uint, billID uint) (*models.Bill, error)
	RemoveBill(tabID uint, billID uint) error
	ToggleBillItemClaim(tabID uint, billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error
	SplitBillUnclaimed(tabID uint, billID uint, participants []string) error
	CreatePayment(payment *models.TabPayment) error
	DeletePayment(tabID uint, paymentID uint) error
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
		if tx.Migrator().HasTable("tab_settlements") {
			if err := tx.Exec("DELETE FROM tab_settlements WHERE tab_id = ?", id).Error; err != nil {
				return err
			}
		}
		if tx.Migrator().HasTable("tab_members") {
			if err := tx.Exec("DELETE FROM tab_members WHERE tab_id = ?", id).Error; err != nil {
				return err
			}
		}
		return tx.Delete(&models.Tab{}, id).Error
	})
}

func (r *tabRepository) AddBill(tabID uint, billID uint, billToken string) error {
	return r.db.Transaction(func(tx *gorm.DB) error {
		updates := map[string]interface{}{"tab_id": tabID}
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

func NewTabRepository(db *gorm.DB) TabRepository {
	return &tabRepository{db: db}
}
