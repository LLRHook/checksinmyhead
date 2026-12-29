package models

// NetBalance represents a directed debt: From owes To the given Amount.
type NetBalance struct {
	From           string          `json:"from"`
	To             string          `json:"to"`
	Amount         float64         `json:"amount"`
	Replaces       []string        `json:"replaces,omitempty"`
	PaymentMethods []PaymentMethod `json:"payment_methods,omitempty"`
}

// TabPersonLedger summarizes a participant's exact activity inside a trip tab.
// Identity: Paid - Ate + SettledOut - SettledIn == Net.
type TabPersonLedger struct {
	PersonName     string          `json:"person_name"`
	Paid           float64         `json:"paid"`
	Ate            float64         `json:"ate"`
	SettledOut     float64         `json:"settled_out"`
	SettledIn      float64         `json:"settled_in"`
	Net            float64         `json:"net"`
	PaymentMethods []PaymentMethod `json:"payment_methods,omitempty"`
}
