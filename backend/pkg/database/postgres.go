package database

import (
	"backend/pkg/models"
	"fmt"
	"os"
	"strconv"
	"time"

	"gorm.io/driver/postgres"
	"gorm.io/gorm"
)

func InitDB() (*gorm.DB, error) {
	host := os.Getenv("DB_HOST")
	port := os.Getenv("DB_PORT")
	name := os.Getenv("DB_NAME")
	user := os.Getenv("DB_USER")
	pw := os.Getenv("DB_PASSWORD")
	sslmode := os.Getenv("DB_SSLMODE")

	if host == "" || port == "" || name == "" || user == "" || pw == "" {
		return nil, fmt.Errorf("missing required database environment variables")
	}

	if sslmode == "" {
		sslmode = "require"
	}

	dsn := fmt.Sprintf("host=%s user=%s password=%s dbname=%s port=%s sslmode=%s TimeZone=America/New_York", host, user, pw, name, port, sslmode)

	// PreferSimpleProtocol avoids server-side prepared-statement cache mismatches
	// when running behind Neon's PgBouncer (-pooler) endpoint.
	db, err := gorm.Open(postgres.New(postgres.Config{
		DSN:                  dsn,
		PreferSimpleProtocol: true,
	}), &gorm.Config{
		Logger: NewSQLLogger(),
	})
	if err != nil {
		return nil, err
	}

	sqlDB, err := db.DB()
	if err != nil {
		return nil, err
	}
	sqlDB.SetMaxOpenConns(envInt("DB_MAX_OPEN_CONNS", 10))
	sqlDB.SetMaxIdleConns(envInt("DB_MAX_IDLE_CONNS", 1))
	sqlDB.SetConnMaxLifetime(time.Duration(envInt("DB_CONN_MAX_LIFETIME_MINUTES", 30)) * time.Minute)
	sqlDB.SetConnMaxIdleTime(time.Duration(envInt("DB_CONN_MAX_IDLE_MINUTES", 1)) * time.Minute)

	// Gate migrations behind SKIP_AUTO_MIGRATE=true so steady-state cold starts
	// skip dozens of information_schema round-trips against serverless Postgres.
	if os.Getenv("SKIP_AUTO_MIGRATE") != "true" {
		// Migrate parent tables first (Tab before Bill, since Bill has FK to Tab)
		err = db.AutoMigrate(&models.Tab{}, &models.TabPayment{}, &models.Bill{}, &models.Person{}, &models.BillItem{}, &models.ItemAssignment{}, &models.PersonShare{})
		if err != nil {
			return nil, err
		}

		// Backfill paid_by_name from legacy tab_members rows if that table still exists.
		if db.Migrator().HasTable("tab_members") {
			db.Exec("UPDATE bills b SET paid_by_name = tm.display_name FROM tab_members tm WHERE b.paid_by_member_id = tm.id AND (b.paid_by_name IS NULL OR b.paid_by_name = '')")
		}
	}

	return db, nil
}

// PurgeExpiredRecords deletes expired tabs (with their bills/children) and
// expired standalone bills. Rows with a NULL expires_at are left intact.
func PurgeExpiredRecords(db *gorm.DB) error {
	now := time.Now().UTC()
	return db.Transaction(func(tx *gorm.DB) error {
		var expiredTabIDs []uint
		if err := tx.Model(&models.Tab{}).Where("expires_at IS NOT NULL AND expires_at < ?", now).Pluck("id", &expiredTabIDs).Error; err != nil {
			return err
		}
		if len(expiredTabIDs) > 0 {
			var tabBillIDs []uint
			if err := tx.Model(&models.Bill{}).Where("tab_id IN ?", expiredTabIDs).Pluck("id", &tabBillIDs).Error; err != nil {
				return err
			}
			if err := deleteBillsCascade(tx, tabBillIDs); err != nil {
				return err
			}
			if err := tx.Where("tab_id IN ?", expiredTabIDs).Delete(&models.TabPayment{}).Error; err != nil {
				return err
			}
			if tx.Migrator().HasTable("tab_settlements") {
				if err := tx.Exec("DELETE FROM tab_settlements WHERE tab_id IN ?", expiredTabIDs).Error; err != nil {
					return err
				}
			}
			if tx.Migrator().HasTable("tab_members") {
				if err := tx.Exec("DELETE FROM tab_members WHERE tab_id IN ?", expiredTabIDs).Error; err != nil {
					return err
				}
			}
			if err := tx.Where("id IN ?", expiredTabIDs).Delete(&models.Tab{}).Error; err != nil {
				return err
			}
		}

		var expiredBillIDs []uint
		if err := tx.Model(&models.Bill{}).Where("tab_id IS NULL AND expires_at IS NOT NULL AND expires_at < ?", now).Pluck("id", &expiredBillIDs).Error; err != nil {
			return err
		}
		return deleteBillsCascade(tx, expiredBillIDs)
	})
}

func deleteBillsCascade(tx *gorm.DB, billIDs []uint) error {
	if len(billIDs) == 0 {
		return nil
	}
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
	return tx.Where("id IN ?", billIDs).Delete(&models.Bill{}).Error
}

func envInt(name string, fallback int) int {
	value := os.Getenv(name)
	if value == "" {
		return fallback
	}

	parsed, err := strconv.Atoi(value)
	if err != nil || parsed <= 0 {
		return fallback
	}
	return parsed
}
