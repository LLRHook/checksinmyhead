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

import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';

class BillCalculations {
  final RecentBillModel bill;

  Map<String, double>?
  _personItemTotals; // Receipt ref -> sum of their assigned item costs
  Map<String, double>?
  _personTaxAndTip; // Receipt ref -> their portion of tax and tip
  Map<String, double>?
  _personTotals; // Receipt ref -> their total bill share (items + tax/tip)

  BillCalculations(this.bill);

  Map<String, double> calculatePersonItemTotals() {
    if (_personItemTotals != null) {
      return _personItemTotals!;
    }

    Map<String, double> personTotals = {};

    for (final name in bill.participants.map((p) => p.clientRef).toList()) {
      personTotals[name] = 0.0;
    }

    if (bill.items == null || bill.items!.isEmpty) {
      _personItemTotals = personTotals;
      return personTotals;
    }

    for (final item in bill.getBillItems()) {
      for (final entry in item.assignments.entries) {
        if (personTotals.containsKey(entry.key.clientRef)) {
          personTotals[entry.key.clientRef] =
              (personTotals[entry.key.clientRef] ?? 0) +
              item.price * entry.value / 100;
        }
      }
    }

    _personItemTotals = personTotals;
    return personTotals;
  }

  Map<String, double> calculatePersonTaxAndTip() {
    if (_personTaxAndTip != null) {
      return _personTaxAndTip!;
    }

    Map<String, double> results = {};
    final personItemTotals = calculatePersonItemTotals();

    final double totalTaxAndTip = bill.tax + bill.tipAmount;

    final double assignedItemsTotal = personItemTotals.values.fold(
      0.0,
      (sum, value) => sum + value,
    );

    // If no items were assigned or sum is zero, distribute tax and tip equally
    if (assignedItemsTotal <= 0 || personItemTotals.isEmpty) {
      final equalShare =
          bill.participants.map((p) => p.clientRef).toList().isNotEmpty
              ? totalTaxAndTip /
                  bill.participants.map((p) => p.clientRef).toList().length
              : 0.0;

      for (final name in bill.participants.map((p) => p.clientRef).toList()) {
        results[name] = equalShare;
      }
    } else {
      for (final entry in personItemTotals.entries) {
        final proportion =
            assignedItemsTotal > 0
                ? entry.value / assignedItemsTotal
                : 1.0 /
                    bill.participants.map((p) => p.clientRef).toList().length;

        results[entry.key] = proportion * totalTaxAndTip;
      }
    }

    _personTaxAndTip = results;
    return results;
  }

  Map<String, double> calculatePersonTotals() {
    if (bill.savedShares != null) {
      return {
        for (final entry in bill.generatePersonShares().entries)
          entry.key.clientRef: entry.value,
      };
    }
    if (_personTotals != null) {
      return _personTotals!;
    }

    Map<String, double> totals = {};
    final itemTotals = calculatePersonItemTotals();
    final taxAndTipTotals = calculatePersonTaxAndTip();

    for (final name in bill.participants.map((p) => p.clientRef).toList()) {
      final itemAmount = itemTotals[name] ?? 0.0;
      final taxTipAmount = taxAndTipTotals[name] ?? 0.0;

      totals[name] = itemAmount + taxTipAmount;
    }

    _personTotals = totals;
    return totals;
  }

  bool hasRealAssignments() {
    return bill.savedShares != null ||
        calculatePersonItemTotals().values.any((v) => v > 0);
  }

  double calculateEqualShare() {
    return bill.total / (bill.participantCount > 0 ? bill.participantCount : 1);
  }
}
