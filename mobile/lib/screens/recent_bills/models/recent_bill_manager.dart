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

import 'dart:async';

import 'package:checks_frontend/database/database_provider.dart';
import 'package:checks_frontend/database/database.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:flutter/material.dart';
import 'recent_bill_model.dart';

class RecentBillsManager extends ChangeNotifier {
  static final RecentBillsManager _instance = RecentBillsManager._internal();

  factory RecentBillsManager() => _instance;

  final _billsStreamController =
      StreamController<List<RecentBillModel>>.broadcast();

  Stream<List<RecentBillModel>> get billsStream =>
      _billsStreamController.stream;

  RecentBillsManager._internal();

  @override
  void dispose() {
    _billsStreamController.close();
    super.dispose();
  }

  Future<List<RecentBillModel>> getRecentBills() async {
    try {
      final recentBillsData = await DatabaseProvider.db.getRecentBills();
      final paidByMap = await PreferencesService().getBillPaidByMap();
      final bills =
          recentBillsData.map((data) {
            final model = RecentBillModel.fromData(data);
            final payer = paidByMap[model.id];
            return (payer != null && payer.isNotEmpty)
                ? model.copyWith(paidByName: payer)
                : model;
          }).toList();

      if (!_billsStreamController.isClosed) {
        _billsStreamController.add(bills);
      }

      return bills;
    } catch (e) {
      debugPrint('Error fetching bills: $e');
      return [];
    }
  }

  Future<void> saveBill({
    int? billId,
    required List<Person> participants,
    required Map<Person, double> personShares,
    required List<BillItem> items,
    required double subtotal,
    required double tax,
    required double tipAmount,
    required double total,
    double tipPercentage = 0,
    required String billName,
    String? shareUrl,
    String currencyCode = 'USD',
    double usdExchangeRate = 1,
    String? exchangeRateDate,
    String exchangeRateSource = 'native-usd',
    bool skipDuplicateCheck = false,
    String? paidByName,
  }) async {
    try {
      await DatabaseProvider.db.saveBill(
        billId: billId,
        participants: participants,
        personShares: personShares,
        items: items,
        subtotal: subtotal,
        tax: tax,
        tipAmount: tipAmount,
        total: total,
        tipPercentage: tipPercentage,
        billName: billName,
        shareUrl: shareUrl,
        currencyCode: currencyCode,
        usdExchangeRate: usdExchangeRate,
        exchangeRateDate: exchangeRateDate,
        exchangeRateSource: exchangeRateSource,
        skipDuplicateCheck: skipDuplicateCheck,
      );

      final trimmedPayer = paidByName?.trim() ?? '';
      if (trimmedPayer.isNotEmpty) {
        final targetId = billId ?? (await DatabaseProvider.db.getMostRecentBill())?.id;
        if (targetId != null) {
          await PreferencesService().setBillPaidBy(targetId, trimmedPayer);
        }
      }

      await getRecentBills();
      notifyListeners();
    } catch (e) {
      // Database exceptions can include the share URL in bound parameters.
      debugPrint('Error saving bill (${e.runtimeType})');
    }
  }

  Future<void> deleteBill(int id) async {
    try {
      await DatabaseProvider.db.deleteBill(id);

      await getRecentBills();
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting bill: $e');
    }
  }

  Future<void> clearAllBills() async {
    try {
      await DatabaseProvider.db.clearAllBills();

      await getRecentBills();
      notifyListeners();
    } catch (e) {
      debugPrint('Error deleting all bills: $e');
    }
  }

  Future<void> updateBillShareUrl(int id, String shareUrl) async {
    try {
      await DatabaseProvider.db.updateBillShareUrl(id, shareUrl);
      await getRecentBills();
      notifyListeners();
    } catch (e) {
      debugPrint('Error updating bill share URL (${e.runtimeType})');
    }
  }

  /// Loads configured payment methods that have a non-empty identifier.
  Future<List<Map<String, String>>> _getPaymentMethods() async {
    final prefsService = PreferencesService();
    final selectedMethods = await prefsService.getSelectedPaymentMethods();
    final identifiers = await prefsService.getAllPaymentIdentifiers();
    return selectedMethods
        .map(
          (method) => {
            'name': method,
            'identifier': (identifiers[method] ?? '').trim(),
          },
        )
        .where((entry) => entry['identifier']!.isNotEmpty)
        .toList();
  }

  /// Retries uploading bills that don't have share URLs yet.
  /// Called silently on app launch and can be triggered manually.
  Future<void> retryPendingUploads() async {
    try {
      final pendingBills = await DatabaseProvider.db.getBillsWithoutShareUrl();
      if (pendingBills.isEmpty) return;

      final apiService = ApiService();
      final paymentMethods = await _getPaymentMethods();

      for (final bill in pendingBills) {
        try {
          await _uploadPendingBill(bill, apiService, paymentMethods);
        } catch (e) {
          debugPrint('Failed to retry upload for bill ${bill.id}: $e');
        }
      }
    } catch (e) {
      debugPrint('Error in retryPendingUploads: $e');
    }
  }

  /// Retries upload for a single bill by ID.
  /// Returns the share URL on success, null on failure.
  Future<String?> retrySingleBillUpload(int billId) async {
    try {
      final bill = await DatabaseProvider.db.getBillById(billId);
      if (bill == null || bill.shareUrl != null) return bill?.shareUrl;

      final apiService = ApiService();
      final paymentMethods = await _getPaymentMethods();
      return await _uploadPendingBill(bill, apiService, paymentMethods);
    } catch (e) {
      debugPrint('Failed to retry upload for bill $billId: $e');
      return null;
    }
  }

  Future<String> _uploadPendingBill(
    RecentBill bill,
    ApiService apiService,
    List<Map<String, String>> paymentMethods,
  ) async {
    final model = RecentBillModel.fromData(bill);
    final response = await apiService.uploadBill(
      billName: model.billName,
      participants: model.participants,
      personShares: model.generatePersonShares(),
      items: model.getBillItems(),
      subtotal: model.subtotal,
      tax: model.tax,
      tipAmount: model.tipAmount,
      tipPercentage: model.tipPercentage,
      total: model.total,
      paymentMethods: paymentMethods,
      currencyCode: model.currencyCode,
    );
    await updateBillShareUrl(bill.id, response.shareUrl);
    return response.shareUrl;
  }

  Future<void> updateBillName(int id, String newName) async {
    try {
      // Request update from the database provider
      await DatabaseProvider.db.updateBillName(id, newName);

      // Refresh the bills list to update listeners
      await getRecentBills();
      notifyListeners();
    } catch (e) {
      // Log any errors but don't propagate them to the UI
      debugPrint('Error updating bill name: $e');
    }
  }
}
