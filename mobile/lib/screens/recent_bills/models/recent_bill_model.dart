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

import 'dart:convert';
import 'package:checks_frontend/database/database.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:flutter/material.dart';

class RecentBillModel {
  final int id;
  final String billName;
  final List<String> participantNames;
  final int participantCount;
  final double total;
  final DateTime date;
  final double subtotal;
  final double tax;
  final double tipAmount;
  final double tipPercentage;
  final List<Map<String, dynamic>>? items;
  final Color color;
  final Map<String, Map<String, double>>? itemAssignments;
  final String? shareUrl;

  /// Original receipt currency and the immutable daily conversion audit.
  final String currencyCode;
  final double usdExchangeRate;
  final String? exchangeRateDate;
  final String exchangeRateSource;
  final String? paidByName;

  RecentBillModel({
    required this.id,
    this.billName = '',
    required this.participantNames,
    required this.participantCount,
    required this.total,
    required this.date,
    required this.subtotal,
    required this.tax,
    required this.tipAmount,
    this.tipPercentage = 0,
    this.items,
    required this.color,
    this.itemAssignments,
    this.shareUrl,
    this.currencyCode = 'USD',
    this.usdExchangeRate = 1,
    this.exchangeRateDate,
    this.exchangeRateSource = 'native-usd',
    this.paidByName,
  });

  RecentBillModel copyWith({
    String? billName,
    List<String>? participantNames,
    String? paidByName,
    String? shareUrl,
  }) {
    return RecentBillModel(
      id: id,
      billName: billName ?? this.billName,
      participantNames: participantNames ?? this.participantNames,
      participantCount: participantCount,
      total: total,
      date: date,
      subtotal: subtotal,
      tax: tax,
      tipAmount: tipAmount,
      tipPercentage: tipPercentage,
      items: items,
      color: color,
      itemAssignments: itemAssignments,
      shareUrl: shareUrl ?? this.shareUrl,
      currencyCode: currencyCode,
      usdExchangeRate: usdExchangeRate,
      exchangeRateDate: exchangeRateDate,
      exchangeRateSource: exchangeRateSource,
      paidByName: paidByName ?? this.paidByName,
    );
  }

  factory RecentBillModel.fromData(RecentBill data) {
    List<String> names = [];
    try {
      final List<dynamic> decoded = jsonDecode(data.participants);
      names = decoded.cast<String>();
    } catch (e) {
      debugPrint('Error parsing participants: $e');
    }

    List<Map<String, dynamic>>? itemsList;
    Map<String, Map<String, double>>? assignmentsMap;
    if (data.items != null) {
      try {
        final List<dynamic> decodedItems = jsonDecode(data.items!);
        itemsList = decodedItems.cast<Map<String, dynamic>>();

        assignmentsMap = {};
        for (var index = 0; index < itemsList.length; index++) {
          final item = itemsList[index];
          final itemName = item['name'] as String? ?? 'Unknown Item';
          final assignments = item['assignments'] as Map<String, dynamic>?;

          if (assignments != null) {
            Map<String, double> personAssignments = {};
            assignments.forEach((personName, percentage) {
              if (percentage is num) {
                personAssignments[personName] = percentage.toDouble();
              }
            });

            if (personAssignments.isNotEmpty) {
              final mapKey =
                  assignmentsMap.containsKey(itemName)
                      ? '$itemName (${index + 1})'
                      : itemName;
              assignmentsMap[mapKey] = personAssignments;
            }
          }
        }
      } catch (e) {
        debugPrint('Error parsing items: $e');
      }
    }

    DateTime billDate;
    try {
      billDate = DateTime.parse(data.date);
    } catch (e) {
      billDate = data.createdAt;
    }

    double tipPercentage = 0;
    if (data.tipPercentage != null) {
      tipPercentage = data.tipPercentage!;
    } else if (data.subtotal > 0) {
      tipPercentage = (data.tipAmount / data.subtotal) * 100;
    }

    return RecentBillModel(
      id: data.id,
      billName: data.billName,
      participantNames: names,
      participantCount: data.participantCount,
      total: data.total,
      date: billDate,
      subtotal: data.subtotal,
      tax: data.tax,
      tipAmount: data.tipAmount,
      tipPercentage: tipPercentage,
      items: itemsList,
      itemAssignments: assignmentsMap,
      color: Color(data.colorValue),
      shareUrl: data.shareUrl,
      currencyCode: data.currencyCode,
      usdExchangeRate: data.usdExchangeRate,
      exchangeRateDate: data.exchangeRateDate,
      exchangeRateSource: data.exchangeRateSource,
    );
  }

  double get usdTotal => (total * usdExchangeRate * 100).roundToDouble() / 100;

  Map<Person, double> generateUSDPersonShares() {
    final shares = generatePersonShares();
    if (shares.isEmpty) return {};

    final entries = shares.entries.toList();
    final shareTotal = entries.fold<double>(
      0,
      (sum, entry) => sum + (entry.value > 0 ? entry.value : 0),
    );
    if (shareTotal <= 0) {
      return {for (final entry in entries) entry.key: 0};
    }

    final targetCents =
        (shareTotal - total).abs() < 0.005
            ? (usdTotal * 100).round()
            : (shareTotal * usdExchangeRate * 100).round();
    if (targetCents <= 0) {
      return {for (final entry in entries) entry.key: 0};
    }

    final cents = List<int>.filled(entries.length, 0);
    final remainders = <({int index, double fraction, List<int> nameBytes})>[];
    for (var index = 0; index < entries.length; index++) {
      final amount = entries[index].value > 0 ? entries[index].value : 0;
      final exactCents = targetCents * amount / shareTotal;
      final wholeCents = exactCents.floor();
      cents[index] = wholeCents;
      remainders.add((
        index: index,
        fraction: exactCents - wholeCents,
        nameBytes: utf8.encode(entries[index].key.name),
      ));
    }

    remainders.sort((a, b) {
      final fractionOrder = b.fraction.compareTo(a.fraction);
      if (fractionOrder != 0) return fractionOrder;
      var nameOrder = 0;
      final length =
          a.nameBytes.length < b.nameBytes.length
              ? a.nameBytes.length
              : b.nameBytes.length;
      for (var index = 0; index < length; index++) {
        nameOrder = a.nameBytes[index].compareTo(b.nameBytes[index]);
        if (nameOrder != 0) break;
      }
      if (nameOrder == 0) {
        nameOrder = a.nameBytes.length.compareTo(b.nameBytes.length);
      }
      if (nameOrder != 0) return nameOrder;
      return a.index.compareTo(b.index);
    });
    final remaining =
        targetCents - cents.fold<int>(0, (sum, value) => sum + value);
    for (var index = 0; index < remaining; index++) {
      cents[remainders[index % remainders.length].index]++;
    }

    return {
      for (var index = 0; index < entries.length; index++)
        entries[index].key: cents[index] / 100,
    };
  }

  /// Formats the date in a readable MM/DD/YYYY format
  ///
  /// This getter provides a consistent date format for display throughout the app.
  String get formattedDate {
    return '${date.month}/${date.day}/${date.year}';
  }

  /// Returns a condensed summary of participants for display
  ///
  /// This method creates a user-friendly string showing the first few participants
  /// and a count of remaining participants if there are more than can be displayed.
  ///
  /// Format examples:
  /// - "No participants" (if empty)
  /// - "John & Mary" (if 2 or fewer)
  /// - "John, Mary & 3 more" (if more than 2)
  String get participantSummary {
    if (participantNames.isEmpty) return 'No participants';

    // For 1-2 participants, show all names
    if (participantNames.length <= 2) {
      return participantNames.join(' & ');
    }

    // For 3+ participants, show first two and a count of others
    return '${participantNames[0]}, ${participantNames[1]} & ${participantCount - 2} more';
  }

  /// Converts participant names to Person objects
  ///
  /// This getter creates a list of Person objects from the stored names,
  /// applying the bill's color to each person for consistent styling.
  List<Person> get participants {
    return participantNames
        .map((name) => Person(name: name, color: color))
        .toList();
  }

  /// Generates bill items from the saved data
  ///
  /// This method reconstructs BillItem objects from the stored JSON data,
  /// including their assignments to people.
  ///
  /// Returns:
  /// - A list of BillItem objects with their prices and assignments
  /// - Empty list if no items are available
  List<BillItem> getBillItems() {
    if (items == null) {
      return [];
    }

    final billItems =
        items!.map((itemData) {
          // Extract item properties with fallbacks for missing data
          final name = itemData['name'] as String? ?? 'Unknown Item';
          final price = (itemData['price'] as num?)?.toDouble() ?? 0.0;
          final assignments = itemData['assignments'] as Map<String, dynamic>?;

          // Convert string-based assignments to Person-based assignments
          Map<Person, double> personAssignments = {};
          if (assignments != null) {
            assignments.forEach((personName, percentage) {
              // Only include positive percentages
              if (percentage is num && percentage > 0) {
                // Create Person object with consistent color
                personAssignments[Person(name: personName, color: color)] =
                    percentage.toDouble();
              }
            });
          }

          // Create and return the bill item
          return BillItem(
            name: name,
            price: price,
            assignments: personAssignments,
          );
        }).toList();

    return billItems;
  }

  /// Calculates each person's share of the bill
  ///
  /// This method determines how much each participant should pay based on their
  /// item assignments, including their proportional share of tax and tip.
  ///
  /// The calculation logic:
  /// 1. If items with assignments exist:
  ///    a. Calculate each person's share of item costs
  ///    b. Distribute tax and tip proportionally
  /// 2. If no items or no assignments:
  ///    a. Split the total bill equally among all participants
  ///
  /// Returns:
  /// - A map of Person objects to their calculated share amounts
  Map<Person, double> generatePersonShares() {
    // Create Person objects from participant names
    List<Person> personList = participants;
    Map<Person, double> shares = {};

    // Case 1: If we have items with assignments, calculate shares based on them
    if (items != null && items!.isNotEmpty) {
      // Initialize all shares with zero
      for (Person person in personList) {
        shares[person] = 0.0;
      }

      // Get bill items with their assignments
      List<BillItem> billItems = getBillItems();

      // Calculate item amounts for each person based on their assigned percentages
      for (var item in billItems) {
        item.assignments.forEach((person, percentage) {
          // Calculate this person's amount for this item
          final amount = item.price * percentage / 100;

          // Add to person's running total (or create entry if first item)
          shares.update(
            Person(name: person.name, color: color),
            (value) => value + amount,
            ifAbsent: () => amount,
          );
        });
      }

      // Calculate the total tax and tip amount
      final double totalTaxAndTip = tax + tipAmount;

      // Check if there are any actual assignments (non-zero shares)
      if (shares.values.any((v) => v > 0)) {
        // Calculate total from assigned shares
        final calculatedTotal = shares.entries.fold(
          0.0,
          (sum, entry) => sum + entry.value,
        );

        final denominator =
            (subtotal > 0 && calculatedTotal < subtotal - 0.01)
                ? subtotal
                : calculatedTotal;
        if (denominator > 0) {
          // Distribute tax & tip proportionally to what each person is paying for items
          shares.forEach((person, amount) {
            // Calculate proportion of item costs
            final proportion = amount / denominator;

            // Apply that proportion to tax and tip
            final taxTipPortion = proportion * totalTaxAndTip;

            // Add tax/tip portion to their item costs
            shares[person] = amount + taxTipPortion;
          });
        }
      } else if (personList.isNotEmpty) {
        // Equal distribution if no specific assignments exist
        final equalShare = total / personList.length;
        for (Person person in personList) {
          shares[person] = equalShare;
        }
      }
    } else if (personList.isNotEmpty) {
      // Case 2: No items, so divide equally
      final equalShare = total / personList.length;
      for (Person person in personList) {
        shares[person] = equalShare;
      }
    }

    return shares;
  }
}
