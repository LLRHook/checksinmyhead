package models

import (
	"math"
	"strings"
	"time"

	"gorm.io/gorm"
)

const assignmentPercentageTolerance = 1e-9

// DefaultRetentionTTL is the rolling inactivity window before shared bills and tabs expire.
const DefaultRetentionTTL = 60 * 24 * time.Hour

// NormalizeSplitWays clamps a shared-item spot count into [1, 50].
func NormalizeSplitWays(ways int) int {
	if ways < 1 {
		return 1
	}
	if ways > 50 {
		return 50
	}
	return ways
}

// ItemAssignmentTotalIsValid allows only floating-point noise above 100%.
func ItemAssignmentTotalIsValid(total float64) bool {
	return total <= 100+assignmentPercentageTolerance
}

// PaymentMethod represents the bill creator's payment method.
type PaymentMethod struct {
	Name       string `json:"name"`
	Identifier string `json:"identifier"`
}

// Person represents a participant in a bill.
type Person struct {
	ID   uint   `gorm:"primaryKey" json:"id"`
	Name string `gorm:"not null" json:"name"`
}

// BillItem represents an item on a bill with its cost.
type BillItem struct {
	ID          uint             `gorm:"primaryKey" json:"id"`
	BillID      uint             `gorm:"not null;index" json:"bill_id"`
	Name        string           `gorm:"not null" json:"name"`
	Price       float64          `gorm:"not null" json:"price"`
	SplitWays   int              `gorm:"not null;default:1" json:"split_ways"`
	Assignments []ItemAssignment `gorm:"constraint:OnDelete:CASCADE" json:"assignments"`
	CreatedAt   time.Time        `json:"created_at"`
	UpdatedAt   time.Time        `json:"updated_at"`
}

// ItemAssignment represents the percentage assignment of a bill item to a person.
type ItemAssignment struct {
	ID         uint      `gorm:"primaryKey" json:"id"`
	BillItemID uint      `gorm:"not null;index" json:"bill_item_id"`
	PersonName string    `gorm:"not null;index" json:"person_name"`
	Percentage float64   `gorm:"not null" json:"percentage"`
	CreatedAt  time.Time `json:"created_at"`
	UpdatedAt  time.Time `json:"updated_at"`
}

// ItemDetail represents an item in a person's share
type ItemDetail struct {
	Name     string  `json:"name"`
	Amount   float64 `json:"amount"`
	IsShared bool    `json:"is_shared"`
}

// PersonShare represents a person's calculated share of the bill.
type PersonShare struct {
	ID         uint         `gorm:"primaryKey" json:"id"`
	BillID     uint         `gorm:"not null;index" json:"bill_id"`
	PersonName string       `gorm:"not null" json:"person_name"`
	Items      []ItemDetail `gorm:"type:jsonb;serializer:json" json:"items"`
	Subtotal   float64      `gorm:"not null" json:"subtotal"`
	TaxShare   float64      `gorm:"not null" json:"tax_share"`
	TipShare   float64      `gorm:"not null" json:"tip_share"`
	Total      float64      `gorm:"not null" json:"total"`
	Paid       bool         `gorm:"default:false" json:"paid"`
}

type Bill struct {
	ID                     uint            `gorm:"primaryKey" json:"id"`
	LazyMode               bool            `gorm:"not null;default:false" json:"lazy_mode"`
	TabID                  *uint           `gorm:"index" json:"tab_id,omitempty"`
	Tab                    *Tab            `gorm:"foreignKey:TabID" json:"-"`
	AddedByMemberID        *uint           `gorm:"index" json:"added_by_member_id,omitempty"`
	PaidByMemberID         *uint           `gorm:"index" json:"paid_by_member_id,omitempty"`
	PaidByName             string          `gorm:"type:varchar(64)" json:"paid_by_name,omitempty"`
	Name                   string          `gorm:"not null" json:"name"`
	Subtotal               float64         `gorm:"not null" json:"subtotal"`
	Tax                    float64         `gorm:"not null" json:"tax"`
	TaxIncluded            bool            `gorm:"not null;default:false" json:"tax_included"`
	ServiceCharge          float64         `gorm:"not null;default:0" json:"service_charge"`
	TipAmount              float64         `gorm:"not null" json:"tip_amount"`
	TipPercentage          float64         `json:"tip_percentage"`
	Total                  float64         `gorm:"not null" json:"total"`
	CurrencyCode           string          `gorm:"type:char(3);not null;default:'USD'" json:"currency_code"`
	USDExchangeRate        float64         `gorm:"not null;default:1" json:"usd_exchange_rate"`
	USDTotal               float64         `gorm:"not null;default:0" json:"usd_total"`
	SettlementCurrency     string          `gorm:"type:char(3)" json:"settlement_currency,omitempty"`
	SettlementExchangeRate float64         `gorm:"not null;default:0" json:"settlement_exchange_rate,omitempty"`
	SettlementTotal        float64         `gorm:"not null;default:0" json:"settlement_total,omitempty"`
	CardOverrideTotal      *float64        `json:"card_override_total,omitempty"`
	DisplayCurrency        string          `gorm:"type:char(3);not null;default:'USD'" json:"display_currency"`
	DisplayTotal           *float64        `json:"display_total,omitempty"`
	ExchangeRate           *float64        `json:"exchange_rate,omitempty"`
	ExchangeRateSource     string          `json:"exchange_rate_source,omitempty"`
	ExchangeRateDate       string          `gorm:"type:varchar(10)" json:"exchange_rate_date,omitempty"`
	Date                   time.Time       `gorm:"not null" json:"date"`
	PaymentMethods         []PaymentMethod `gorm:"type:jsonb;serializer:json" json:"payment_methods"` // Changed to array
	Participants           []Person        `gorm:"many2many:bill_participants;constraint:OnDelete:SET NULL" json:"participants"`
	Items                  []BillItem      `gorm:"constraint:OnDelete:CASCADE" json:"items"`
	PersonShares           []PersonShare   `gorm:"constraint:OnDelete:CASCADE" json:"person_shares"`
	AccessToken            string          `gorm:"type:varchar(64);uniqueIndex" json:"access_token,omitempty"`
	ExpiresAt              *time.Time      `gorm:"index" json:"expires_at,omitempty"`
	CreatedAt              time.Time       `json:"created_at"`
	UpdatedAt              time.Time       `json:"updated_at"`
}

// NormalizeCurrency keeps legacy rows safe and gives every bill a deterministic
// USD audit value for tab totals and settlement calculations.
func (b *Bill) NormalizeCurrency() {
	b.CurrencyCode = strings.ToUpper(strings.TrimSpace(b.CurrencyCode))
	if b.CurrencyCode == "" {
		b.CurrencyCode = "USD"
	}
	if b.CurrencyCode == "USD" {
		b.USDExchangeRate = 1
		if b.ExchangeRateSource == "" {
			b.ExchangeRateSource = "native-usd"
		}
	}
	if b.USDExchangeRate > 0 && b.USDTotal == 0 && b.Total != 0 {
		b.USDTotal = math.Round(b.Total*b.USDExchangeRate*100) / 100
	}
}

// BeforeCreate hook to set default values before creating a Bill.
func (b *Bill) BeforeCreate(tx *gorm.DB) error {
	b.NormalizeCurrency()
	if b.Date.IsZero() {
		b.Date = time.Now()
	}
	return nil
}

func (b *Bill) AfterFind(tx *gorm.DB) error {
	b.NormalizeCurrency()
	return nil
}
