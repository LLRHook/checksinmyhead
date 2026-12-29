package models

import "time"

// TabPayment records a real-world transfer made to settle debt inside a trip tab.
type TabPayment struct {
	ID        uint      `gorm:"primaryKey" json:"id"`
	TabID     uint      `gorm:"not null;index" json:"tab_id"`
	FromName  string    `gorm:"type:varchar(64);not null" json:"from"`
	ToName    string    `gorm:"type:varchar(64);not null" json:"to"`
	Amount    float64   `gorm:"not null" json:"amount"`
	CreatedAt time.Time `json:"created_at"`
}
