package models

import (
	"fmt"
	"math"
	"strings"
)

var zeroDecimalCurrencies = map[string]struct{}{
	"BIF": {}, "CLP": {}, "DJF": {}, "GNF": {}, "ISK": {}, "JPY": {},
	"KMF": {}, "KRW": {}, "PYG": {}, "RWF": {}, "UGX": {}, "VND": {},
	"VUV": {}, "XAF": {}, "XOF": {}, "XPF": {},
}

// CurrencyDecimals returns the standard minor-unit precision for an ISO 4217 code.
func CurrencyDecimals(code string) int {
	code = strings.ToUpper(strings.TrimSpace(code))
	if _, ok := zeroDecimalCurrencies[code]; ok {
		return 0
	}
	return 2
}

// CurrencyScale returns 1 for zero-decimal currencies (e.g. JPY, KRW) and 100 otherwise.
func CurrencyScale(code string) int64 {
	if CurrencyDecimals(code) == 0 {
		return 1
	}
	return 100
}

// RoundCurrency rounds amount to the currency's minor unit.
func RoundCurrency(amount float64, code string) float64 {
	scale := float64(CurrencyScale(code))
	return math.Round(amount*scale) / scale
}

// FormatCurrencyAmount formats a monetary amount for concise human-readable proofs.
func FormatCurrencyAmount(amount float64, code string) string {
	code = strings.ToUpper(strings.TrimSpace(code))
	if code == "" {
		code = "USD"
	}
	rounded := RoundCurrency(amount, code)
	decimals := CurrencyDecimals(code)
	symbols := map[string]string{
		"USD": "$", "CAD": "CA$", "AUD": "A$", "EUR": "€", "GBP": "£",
		"JPY": "¥", "KRW": "₩", "CHF": "CHF ", "PEN": "S/",
	}
	if sym, ok := symbols[code]; ok {
		if decimals == 0 {
			return fmt.Sprintf("%s%.0f", sym, rounded)
		}
		return fmt.Sprintf("%s%.2f", sym, rounded)
	}
	if decimals == 0 {
		return fmt.Sprintf("%s %.0f", code, rounded)
	}
	return fmt.Sprintf("%s %.2f", code, rounded)
}
