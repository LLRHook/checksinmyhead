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

import 'package:checks_frontend/screens/quick_split/item_assignment/models/assignment_data.dart';
import 'package:checks_frontend/screens/quick_split/item_assignment/utils/assignment_utils.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/models/bill_item.dart';

class AssignmentProvider extends ChangeNotifier {
  late AssignmentData _data;

  final IconData universalItemIcon =
      Icons.restaurant_menu; // For general food/drink items

  AssignmentProvider({
    required List<Person> participants,
    required List<BillItem> items,
    required double subtotal,
    required double tax,
    required double tipAmount,
    required double total,
    required double tipPercentage,
    required bool isCustomTipAmount,
    Person? initialBirthdayPerson,
  }) {
    _data = AssignmentData.initial(
      participants: participants,
      items: items,
      subtotal: subtotal,
      tax: tax,
      tipAmount: tipAmount,
      total: total,
      tipPercentage: tipPercentage,
      isCustomTipAmount: isCustomTipAmount,
      birthdayPerson: initialBirthdayPerson,
    );

    bool hasExistingAssignments = false;
    for (var item in items) {
      if (item.assignments.isNotEmpty) {
        hasExistingAssignments = true;
        break;
      }
    }

    if (hasExistingAssignments) {
      _recalculateFromExistingAssignments();
    } else {
      _calculateInitialAssignments();
    }
  }

  List<Person> get participants => _data.participants;
  List<BillItem> get items => _data.items;
  Map<Person, double> get personFinalShares => _data.personFinalShares;
  double get unassignedAmount => _data.unassignedAmount;
  Person? get birthdayPerson => _data.birthdayPerson;

  void _calculateInitialAssignments() {
    _data = AssignmentUtils.calculateInitialAssignments(_data);
    notifyListeners();
  }

  void _recalculateFromExistingAssignments() {
    Map<Person, double> personItemTotals = {};

    for (var person in _data.participants) {
      double total = 0.0;

      for (var item in _data.items) {
        if (item.assignments.containsKey(person)) {
          total += item.price * item.assignments[person]! / 100.0;
        }
      }

      personItemTotals[person] = total;
    }

    double assignedAmount = personItemTotals.values.fold(
      0.0,
      (sum, amount) => sum + amount,
    );
    double unassignedAmount = _data.subtotal - assignedAmount;

    Map<Person, double> personFinalShares = {};

    double totalTaxAndTip = _data.tax + _data.tipAmount;

    for (var entry in personItemTotals.entries) {
      if (assignedAmount > 0) {
        double proportion = entry.value / assignedAmount;
        double taxAndTipShare = totalTaxAndTip * proportion;
        personFinalShares[entry.key] = entry.value + taxAndTipShare;
      } else {
        personFinalShares[entry.key] = 0.0;
      }
    }

    _data = _data.copyWith(
      personTotals: personItemTotals,
      personFinalShares: personFinalShares,
      unassignedAmount: unassignedAmount,
    );

    notifyListeners();
  }

  void toggleBirthdayPerson(Person person) {
    if (_data.birthdayPerson == person) {
      _data = _data.copyWith(clearBirthdayPerson: true);
      HapticFeedback.mediumImpact();
    } else {
      _data = _data.copyWith(birthdayPerson: person);

      // If the selected person is now the birthday person, deselect them
      // to avoid confusion in the UI
      if (_data.selectedPerson == person) {
        _data = _data.copyWith(clearSelectedPerson: true);
      }

      // Remove any existing item assignments from the birthday person
      // since their items will be covered by others
      _data = AssignmentUtils.unassignItemsFromBirthdayPerson(_data, person);

      HapticFeedback.mediumImpact();
    }

    // Recalculate assignments if needed (e.g., with no items)
    // to properly handle birthday person's share
    if (_data.items.isEmpty) {
      _data = AssignmentUtils.calculateInitialAssignments(_data);
    }

    notifyListeners();
  }

  void assignItem(BillItem item, Map<Person, double> newAssignments) {
    HapticFeedback.mediumImpact(); // Provide haptic feedback for user confirmation
    _data = AssignmentUtils.assignItem(_data, item, newAssignments);
    notifyListeners();
  }

  void splitItemEvenly(BillItem item, List<Person> people) {
    if (people.isEmpty) return;

    Map<Person, double> newAssignments = AssignmentUtils.splitItemEvenly(
      people,
    );
    assignItem(item, newAssignments);
  }

  void splitUnassignedAmountEvenly() {
    if (_data.unassignedAmount <= 0) return;

    _data = AssignmentUtils.splitUnassignedAmountEvenly(_data);

    HapticFeedback.mediumImpact();
    notifyListeners();
  }

  double getPersonBillPercentage(Person person) {
    return AssignmentUtils.getPersonBillPercentage(person, _data);
  }

  @override
  void dispose() {
    _data = _data.copyWith(
      clearSelectedPerson: true,
      clearBirthdayPerson: true,
    );

    super.dispose();
  }
}
