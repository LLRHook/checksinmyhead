package models

import (
	"time"
)

type Tab struct {
	ID                 uint              `gorm:"primaryKey" json:"id"`
	Name               string            `gorm:"not null" json:"name"`
	Description        string            `json:"description"`
	DisplayCurrency    string            `gorm:"type:char(3);not null;default:'USD'" json:"display_currency"`
	Bills              []Bill            `gorm:"foreignKey:TabID" json:"bills"`
	Members            []TabMember       `gorm:"foreignKey:TabID" json:"members,omitempty"`
	Payments           []TabPayment      `gorm:"foreignKey:TabID;constraint:OnDelete:CASCADE" json:"payments,omitempty"`
	TotalAmount        float64           `gorm:"-" json:"total_amount"`
	NetBalances        []NetBalance      `gorm:"-" json:"net_balances"`
	DirectBalances     []NetBalance      `gorm:"-" json:"direct_balances"`
	PersonLedgers      []TabPersonLedger `gorm:"-" json:"person_ledgers"`
	UnclaimedItemCount int               `gorm:"-" json:"unclaimed_item_count"`
	UnclaimedTotal     float64           `gorm:"-" json:"unclaimed_total"`
	Finalized          bool              `gorm:"default:false" json:"finalized"`
	FinalizedAt        *time.Time        `json:"finalized_at"`
	AccessToken        string            `gorm:"type:varchar(64);uniqueIndex" json:"access_token,omitempty"`
	ExpiresAt          *time.Time        `gorm:"index" json:"expires_at,omitempty"`
	CreatedAt          time.Time         `json:"created_at"`
	UpdatedAt          time.Time         `json:"updated_at"`
}
