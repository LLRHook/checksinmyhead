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
		err = db.AutoMigrate(&models.Tab{}, &models.TabMember{}, &models.TabSettlement{}, &models.Bill{}, &models.Person{}, &models.BillItem{}, &models.ItemAssignment{}, &models.PersonShare{})
		if err != nil {
			return nil, err
		}

		// Backfill: set paid_by_member_id = added_by_member_id for existing tab bills
		db.Exec("UPDATE bills SET paid_by_member_id = added_by_member_id WHERE tab_id IS NOT NULL AND added_by_member_id IS NOT NULL AND paid_by_member_id IS NULL")
	}

	return db, nil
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
