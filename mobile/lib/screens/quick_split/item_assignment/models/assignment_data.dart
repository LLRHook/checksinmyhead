// Billington: Privacy-first receipt spliting
//     Copyright (C) 2025  Kruski Ko.
//     Email us: checkmateapp@duck.com

//     This program is free software: you can redistribute it and/or modify
//     it under the terms of the GNU General Public License as published by
//     the Free Software Foundation, either version 3 of the License, or
//     (at your option) any later version.

//     This program is distributed in the hope that it will be useful,
//     but WITHOUT ANY WARRANTY; without even the implied warranty of
//     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//     GNU General Public License for more details.

//     You should have received a copy of the GNU General Public License
//     along with this program.  If not, see <https://www.gnu.org/licenses/>.

import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/models/bill_item.dart';

class AssignmentData {
  final List<Person> participants; // People sharing the bill
  final List<BillItem> items; // Individual items on the bill

  final double subtotal; // Sum of all item prices
  final double tax; // Tax amount
  final double tipAmount; // Tip amount in currency
  final double total; // Total bill amount (subtotal + tax + tip)
  final double tipPercentage; // Tip as percentage of subtotal
  final bool
  isCustomTipAmount; // Whether tip was entered as amount (true) or percentage (false)

  final Map<Person, double>
  personTotals; // Amount assigned to each person (item costs only)
  final Map<Person, double>
  personFinalShares; // Final amounts including tax and tip
  final double unassignedAmount; // Portion of bill not yet assigned to anyone
  final Person? selectedPerson; // Currently selected person in the UI
  final Person?
  birthdayPerson; // Person receiving special handling (e.g., birthday discount)

  const AssignmentData({
    required this.participants,
    required this.items,
    required this.subtotal,
    required this.tax,
    required this.tipAmount,
    required this.total,
    required this.tipPercentage,
    required this.isCustomTipAmount,
    required this.personTotals,
    required this.personFinalShares,
    required this.unassignedAmount,
    this.selectedPerson,
    this.birthdayPerson,
  });

  AssignmentData copyWith({
    Map<Person, double>? personTotals,
    Map<Person, double>? personFinalShares,
    double? unassignedAmount,
    bool clearSelectedPerson = false,
    Person? birthdayPerson,
    bool clearBirthdayPerson = false,
  }) {
    return AssignmentData(
      participants: participants,
      items: items,
      subtotal: subtotal,
      tax: tax,
      tipAmount: tipAmount,
      total: total,
      tipPercentage: tipPercentage,
      isCustomTipAmount: isCustomTipAmount,
      personTotals: personTotals ?? this.personTotals,
      personFinalShares: personFinalShares ?? this.personFinalShares,
      unassignedAmount: unassignedAmount ?? this.unassignedAmount,
      selectedPerson: clearSelectedPerson ? null : selectedPerson,
      birthdayPerson:
          clearBirthdayPerson ? null : (birthdayPerson ?? this.birthdayPerson),
    );
  }

  factory AssignmentData.initial({
    required List<Person> participants,
    required List<BillItem> items,
    required double subtotal,
    required double tax,
    required double tipAmount,
    required double total,
    required double tipPercentage,
    required bool isCustomTipAmount,
    Person? birthdayPerson,
  }) {
    return AssignmentData(
      participants: participants,
      items: items,
      subtotal: subtotal,
      tax: tax,
      tipAmount: tipAmount,
      total: total,
      tipPercentage: tipPercentage,
      isCustomTipAmount: isCustomTipAmount,
      personTotals: {}, // Initially empty - no assignments
      personFinalShares: {}, // Initially empty - no calculated shares
      unassignedAmount:
          items.isEmpty ? 0.0 : subtotal, // All items unassigned initially
      selectedPerson: null, // No person selected initially
      birthdayPerson: birthdayPerson, // Use provided birthday person
    );
  }
}
