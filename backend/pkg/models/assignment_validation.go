package models

import (
	"backend/pkg/security"
	"math"
	"strings"
	"time"
)

type RawAssignmentInput struct {
	PersonName string  `json:"person_name"`
	Percentage float64 `json:"percentage"`
}

// ParseExpectedUpdatedAt parses an optional RFC3339Nano concurrency token.
func ParseExpectedUpdatedAt(raw *string) (*time.Time, error) {
	if raw == nil || *raw == "" {
		return nil, nil
	}
	parsed, err := time.Parse(time.RFC3339Nano, *raw)
	if err != nil {
		return nil, err
	}
	return &parsed, nil
}

// ValidateAssignmentInputs sanitizes and validates item assignments, returning
// the normalized slice or an error message suitable for a 400 JSON response.
func ValidateAssignmentInputs(raw []RawAssignmentInput) ([]ItemAssignment, string) {
	if raw == nil {
		return nil, "assignments are required"
	}
	assignments := make([]ItemAssignment, 0, len(raw))
	seen := make(map[string]struct{}, len(raw))
	var totalPercentage float64
	for _, assignment := range raw {
		name := security.SanitizeString(assignment.PersonName)
		if name == "" ||
			len([]rune(name)) > 30 ||
			assignment.Percentage <= 0 ||
			assignment.Percentage > 100 ||
			math.IsNaN(assignment.Percentage) ||
			math.IsInf(assignment.Percentage, 0) {
			return nil, "invalid item assignment"
		}
		key := strings.ToLower(name)
		if _, exists := seen[key]; exists {
			return nil, "duplicate person assignment"
		}
		seen[key] = struct{}{}
		totalPercentage += assignment.Percentage
		assignments = append(assignments, ItemAssignment{
			PersonName: name,
			Percentage: assignment.Percentage,
		})
	}
	if !ItemAssignmentTotalIsValid(totalPercentage) {
		return nil, "item assignments cannot exceed 100 percent"
	}
	return assignments, ""
}
