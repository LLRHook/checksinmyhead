package bill

import (
	"backend/pkg/models"
	"errors"
	"math"
	"sort"
	"strings"
	"time"

	"gorm.io/gorm"
	"gorm.io/gorm/clause"
)

type BillRepository interface {
	Create(bill *models.Bill) error
	GetById(id uint) (bill *models.Bill, err error)
	Delete(id uint) error
	UpdatePersonSharePaid(billID uint, personName string, paid bool) error
	UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error
	UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error
	ToggleItemClaim(billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error
	SplitUnclaimed(billID uint, participants []string) error
}

type ItemAssignmentsUpdate struct {
	ItemID            uint
	SplitWays         *int
	Assignments       []models.ItemAssignment
	ExpectedUpdatedAt *time.Time
}

type billRepository struct {
	db *gorm.DB
}

func (b *billRepository) Create(bill *models.Bill) error {
	return b.db.Create(bill).Error
}

func (b *billRepository) GetById(id uint) (bill *models.Bill, err error) {
	bill = &models.Bill{}
	err = b.db.
		Preload("Tab").
		Preload("Items.Assignments").
		Preload("Participants").
		Preload("PersonShares").
		First(bill, id).Error
	if err != nil {
		return nil, err
	}
	if bill.ExpiresAt != nil && bill.ExpiresAt.Before(time.Now().UTC()) {
		return nil, gorm.ErrRecordNotFound
	}
	return bill, nil
}

func (b *billRepository) Delete(id uint) error {
	return b.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Select("id").First(&bill, id).Error; err != nil {
			return err
		}
		var itemIDs []uint
		if err := tx.Model(&models.BillItem{}).Where("bill_id = ?", id).Pluck("id", &itemIDs).Error; err != nil {
			return err
		}
		if len(itemIDs) > 0 {
			if err := tx.Where("bill_item_id IN ?", itemIDs).Delete(&models.ItemAssignment{}).Error; err != nil {
				return err
			}
		}
		if err := tx.Where("bill_id = ?", id).Delete(&models.BillItem{}).Error; err != nil {
			return err
		}
		if err := tx.Where("bill_id = ?", id).Delete(&models.PersonShare{}).Error; err != nil {
			return err
		}
		if tx.Migrator().HasTable("bill_participants") {
			if err := tx.Exec("DELETE FROM bill_participants WHERE bill_id = ?", id).Error; err != nil {
				return err
			}
		}
		return tx.Delete(&models.Bill{}, id).Error
	})
}

func refreshBillExpiry(tx *gorm.DB, billID uint) error {
	expires := time.Now().UTC().Add(models.DefaultRetentionTTL)
	return tx.Model(&models.Bill{}).Where("id = ?", billID).Update("expires_at", expires).Error
}

func (b *billRepository) UpdatePersonSharePaid(billID uint, personName string, paid bool) error {
	return b.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Select("id").First(&bill, billID).Error; err != nil {
			return err
		}

		var share models.PersonShare
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Where("bill_id = ? AND LOWER(person_name) = ?", billID, strings.ToLower(personName)).
			First(&share).Error; err != nil {
			if errors.Is(err, gorm.ErrRecordNotFound) {
				return ErrPersonShareNotFound
			}
			return err
		}
		if err := tx.Model(&share).Update("paid", paid).Error; err != nil {
			return err
		}
		return refreshBillExpiry(tx, billID)
	})
}

func (b *billRepository) UpdateItemAssignments(billID uint, itemID uint, assignments []models.ItemAssignment, expectedUpdatedAt *time.Time) error {
	return b.UpdateItemAssignmentsBatch(billID, []ItemAssignmentsUpdate{{
		ItemID: itemID, Assignments: assignments, ExpectedUpdatedAt: expectedUpdatedAt,
	}})
}

func (b *billRepository) UpdateItemAssignmentsBatch(billID uint, updates []ItemAssignmentsUpdate) error {
	updates = append([]ItemAssignmentsUpdate(nil), updates...)
	sort.Slice(updates, func(i, j int) bool { return updates[i].ItemID < updates[j].ItemID })
	for i := 1; i < len(updates); i++ {
		if updates[i-1].ItemID == updates[i].ItemID {
			return gorm.ErrInvalidData
		}
	}
	if len(updates) == 0 {
		return nil
	}

	return b.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND lazy_mode = ?", billID, true).First(&bill).Error; err != nil {
			return err
		}

		paidByName, err := loadPaidMap(tx, billID)
		if err != nil {
			return err
		}

		now := time.Now()
		for _, update := range updates {
			var item models.BillItem
			if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND bill_id = ?", update.ItemID, billID).First(&item).Error; err != nil {
				return err
			}
			if update.ExpectedUpdatedAt != nil && !item.UpdatedAt.Equal(*update.ExpectedUpdatedAt) {
				return ErrAssignmentConflict
			}

			var currentAssignments []models.ItemAssignment
			if err := tx.Where("bill_item_id = ?", update.ItemID).Find(&currentAssignments).Error; err != nil {
				return err
			}
			if !PreservesPaidAssignments(currentAssignments, update.Assignments, paidByName) {
				return ErrItemAlreadyPaid
			}
			update.Assignments = PreserveAssignmentClaimTimes(currentAssignments, update.Assignments)

			if err := replaceItemAssignments(tx, update.ItemID, update.Assignments); err != nil {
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

		if err := rebuildAndPersistShares(tx, billID, true, paidByName); err != nil {
			return err
		}
		return refreshBillExpiry(tx, billID)
	})
}

func (b *billRepository) ToggleItemClaim(billID uint, itemID uint, personName string, splitWays *int, setSplitOnly bool) error {
	return b.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND lazy_mode = ?", billID, true).First(&bill).Error; err != nil {
			return err
		}
		var item models.BillItem
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).Where("id = ? AND bill_id = ?", itemID, billID).First(&item).Error; err != nil {
			return err
		}
		paidByName, err := loadPaidMap(tx, billID)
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
		next, normalizedWays, err := ToggleSlotClaim(currentAssignments, ways, personName, !setSplitOnly, paidByName)
		if err != nil {
			return err
		}
		next = PreserveAssignmentClaimTimes(currentAssignments, next)

		if err := replaceItemAssignments(tx, itemID, next); err != nil {
			return err
		}
		if err := tx.Model(&models.BillItem{}).Where("id = ?", itemID).Updates(map[string]any{
			"split_ways": normalizedWays,
			"updated_at": time.Now(),
		}).Error; err != nil {
			return err
		}
		if err := rebuildAndPersistShares(tx, billID, true, paidByName); err != nil {
			return err
		}
		return refreshBillExpiry(tx, billID)
	})
}

func (b *billRepository) SplitUnclaimed(billID uint, participants []string) error {
	return b.db.Transaction(func(tx *gorm.DB) error {
		var bill models.Bill
		if err := tx.Clauses(clause.Locking{Strength: "UPDATE"}).
			Preload("Items.Assignments").
			Where("id = ?", billID).
			First(&bill).Error; err != nil {
			return err
		}
		paidByName, err := loadPaidMap(tx, billID)
		if err != nil {
			return err
		}

		pool := normalizeParticipantPool(participants, []models.Bill{bill})
		if len(pool) == 0 {
			return ErrNoParticipants
		}

		now := time.Now()
		for _, item := range bill.Items {
			next, changed := DistributeUnclaimedEvenly(item.Assignments, pool, paidByName)
			if !changed {
				continue
			}
			next = PreserveAssignmentClaimTimes(item.Assignments, next)
			if err := replaceItemAssignments(tx, item.ID, next); err != nil {
				return err
			}
			if err := tx.Model(&models.BillItem{}).Where("id = ?", item.ID).Updates(map[string]any{
				"updated_at": now,
			}).Error; err != nil {
				return err
			}
		}
		if err := rebuildAndPersistShares(tx, billID, bill.LazyMode, paidByName); err != nil {
			return err
		}
		return refreshBillExpiry(tx, billID)
	})
}

func normalizeParticipantPool(explicit []string, bills []models.Bill) []string {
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

func loadPaidMap(tx *gorm.DB, billID uint) (map[string]bool, error) {
	var existingShares []models.PersonShare
	if err := tx.Where("bill_id = ?", billID).Find(&existingShares).Error; err != nil {
		return nil, err
	}
	paidByName := make(map[string]bool, len(existingShares))
	for _, share := range existingShares {
		paidByName[strings.ToLower(share.PersonName)] = share.Paid
	}
	return paidByName, nil
}

func replaceItemAssignments(tx *gorm.DB, itemID uint, assignments []models.ItemAssignment) error {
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

func rebuildAndPersistShares(tx *gorm.DB, billID uint, lazyMode bool, paidByName map[string]bool) error {
	if err := tx.Where("bill_id = ?", billID).Delete(&models.PersonShare{}).Error; err != nil {
		return err
	}
	var refreshed models.Bill
	if err := tx.Preload("Items.Assignments").Where("id = ?", billID).First(&refreshed).Error; err != nil {
		return err
	}
	var shares []models.PersonShare
	if lazyMode {
		shares = BuildLazyPersonShares(&refreshed)
	} else {
		shares = BuildPersonShares(&refreshed)
	}
	for i := range shares {
		shares[i].Paid = paidByName[strings.ToLower(shares[i].PersonName)]
	}
	if len(shares) > 0 {
		return tx.Create(&shares).Error
	}
	return nil
}

// PreservesPaidAssignments prevents changes to already-paid portions while
// allowing unpaid percentages of the same item to remain claimable.
func PreservesPaidAssignments(current, next []models.ItemAssignment, paidByName map[string]bool) bool {
	currentByName := make(map[string]float64, len(current))
	nextByName := make(map[string]float64, len(next))
	for _, existing := range current {
		currentByName[strings.ToLower(existing.PersonName)] = existing.Percentage
	}
	for _, candidate := range next {
		nextByName[strings.ToLower(candidate.PersonName)] = candidate.Percentage
	}
	for name, percentage := range currentByName {
		if paidByName[name] && math.Abs(nextByName[name]-percentage) > 1e-9 {
			return false
		}
	}
	for name, percentage := range nextByName {
		if paidByName[name] && math.Abs(currentByName[name]-percentage) > 1e-9 {
			return false
		}
	}
	return true
}

func PreserveAssignmentClaimTimes(current, next []models.ItemAssignment) []models.ItemAssignment {
	createdAtByName := make(map[string]time.Time, len(current))
	for _, assignment := range current {
		createdAtByName[strings.ToLower(assignment.PersonName)] = assignment.CreatedAt
	}
	for i := range next {
		if createdAt, ok := createdAtByName[strings.ToLower(next[i].PersonName)]; ok {
			next[i].CreatedAt = createdAt
		}
	}
	return next
}

func NewBillRepository(db *gorm.DB) BillRepository {
	return &billRepository{db: db}
}
