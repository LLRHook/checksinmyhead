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

import 'package:checks_frontend/screens/quick_split/bill_summary/models/bill_summary_data.dart';
import 'package:checks_frontend/screens/quick_split/bill_summary/widgets/enhanced_share_sheet.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_manager.dart';
import 'package:checks_frontend/database/database_provider.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/screens/tabs/tab_manager.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// BottomBar - Fixed navigation bar at bottom of bill screens
///
/// Displays "Share" and "Done" buttons for completing bill actions.
/// Uses a consolidated BillSummaryData object for all bill information.
class BottomBar extends StatelessWidget {
  final VoidCallback onShareTap;
  final Function onDoneTap;
  final BillSummaryData data;
  final bool lazyMode;
  final AppTab? tab;

  const BottomBar({
    super.key,
    required this.onShareTap,
    required this.onDoneTap,
    required this.data,
    this.lazyMode = false,
    this.tab,
  });

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    // Theme-aware colors
    final backgroundColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final shadowColor =
        brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.2)
            : Colors.black.withValues(alpha: 0.05);

    // In dark mode, use dark text on bright buttons for better contrast
    final buttonTextColor =
        brightness == Brightness.dark
            ? Colors.black.withValues(alpha: 0.9)
            : Colors.white;

    final outlineButtonColor =
        brightness == Brightness.dark
            ? colorScheme.primary.withValues(alpha: 0.8)
            : colorScheme.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 10,
            offset: const Offset(0, -3),
          ),
        ],
      ),
      child: SafeArea(
        child:
            lazyMode
                ? FilledButton.icon(
                  onPressed: () {
                    onDoneTap();
                  },
                  icon: const Icon(Icons.check_circle_outline, size: 18),
                  label: const Text('Create Link'),
                  style: FilledButton.styleFrom(
                    backgroundColor: colorScheme.primary,
                    foregroundColor: buttonTextColor,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                )
                : Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onShareTap,
                        icon: const Icon(Icons.ios_share, size: 18),
                        label: const Text('Share'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: outlineButtonColor,
                          side: BorderSide(color: outlineButtonColor),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: FilledButton.icon(
                        onPressed: () {
                          onDoneTap();
                        },
                        icon: const Icon(Icons.check_circle_outline, size: 18),
                        label: const Text('Done'),
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: buttonTextColor,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
      ),
    );
  }
}

/// Utility class to handle the "Done" button actions
///
/// Provides a method to save bill data, show confirmation,
/// and navigate back to the starting screen.
class DoneButtonHandler {
  static final _billsManager = RecentBillsManager();
  static final _apiService = ApiService();
  static final _prefsService = PreferencesService();
  static bool _isSaving = false;

  /// Saves the bill locally and uploads to backend
  static Future<void> handleDone(
    BuildContext context, {
    required BillSummaryData data,
    bool lazyMode = false,
    AppTab? tab,
  }) async {
    if (_isSaving) return;
    _isSaving = true;
    try {
      // Capture ALL context-dependent references FIRST (before any async)
      final navigator = Navigator.of(context);

      // Resolve inline bill title immediately (no blocking modal popup!)
      final now = DateTime.now();
      final fallbackName =
          'Bill ${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';
      final billName =
          data.billName.trim().isNotEmpty ? data.billName.trim() : fallbackName;

      // Check context.mounted before using context
      if (!context.mounted) {
        return;
      }

      // Show loading indicator
      showDialog(
        context: context,
        barrierDismissible: false,
        builder:
            (dialogContext) => const Center(child: CircularProgressIndicator()),
      );

      // Load payment methods from preferences
      final selectedMethods = await _prefsService.getSelectedPaymentMethods();
      final identifiers = await _prefsService.getAllPaymentIdentifiers();

      // Convert to the format expected by the API (only keep configured handles)
      final paymentMethods =
          selectedMethods
              .map(
                (method) => {
                  'name': method,
                  'identifier': (identifiers[method] ?? '').trim(),
                },
              )
              .where((entry) => entry['identifier']!.isNotEmpty)
              .toList();

      // Create updated data with bill name and payment methods
      final updatedData = BillSummaryData(
        participants: data.participants,
        personShares: data.personShares,
        items: data.items,
        subtotal: data.subtotal,
        tax: data.tax,
        taxIncluded: data.taxIncluded,
        serviceCharge: data.serviceCharge,
        tipAmount: data.tipAmount,
        total: data.total,
        birthdayPerson: data.birthdayPerson,
        tipPercentage: data.tipPercentage,
        isCustomTipAmount: data.isCustomTipAmount,
        billName: billName,
        paymentMethods: paymentMethods,
        currencyCode: data.currencyCode,
        paidByName: data.paidByName,
      );

      // Try to upload to backend first so we only save locally once with the
      // authoritative share URL and frozen exchange rate.
      String? shareUrl;
      try {
        final paidPersonNames =
            lazyMode
                ? updatedData.participants
                    .map((p) => p.name.trim().toLowerCase())
                    .toSet()
                : const <String>{};

        final response = await _apiService.uploadBill(
          billName: billName,
          participants: updatedData.participants,
          personShares: updatedData.personShares,
          items: updatedData.items,
          subtotal: updatedData.subtotal,
          tax: updatedData.tax,
          taxIncluded: updatedData.taxIncluded,
          serviceCharge: updatedData.serviceCharge,
          tipAmount: updatedData.tipAmount,
          tipPercentage: updatedData.tipPercentage,
          total: updatedData.total,
          paymentMethods: paymentMethods,
          currencyCode: updatedData.currencyCode,
          displayCurrency: lazyMode ? null : tab?.displayCurrency,
          lazyMode: lazyMode,
          paidPersonNames: paidPersonNames,
          paidByName: updatedData.paidByName,
        );

        shareUrl = response.shareUrl;

        // Persist once with the backend's authoritative frozen rate and share URL.
        await _billsManager.saveBill(
          participants: updatedData.participants,
          personShares: updatedData.personShares,
          items: updatedData.items,
          subtotal: updatedData.subtotal,
          tax: updatedData.tax,
          tipAmount: updatedData.tipAmount,
          total: updatedData.total,
          tipPercentage: updatedData.tipPercentage,
          billName: updatedData.billName,
          shareUrl: shareUrl,
          currencyCode: response.exchangeRateQuote.currencyCode,
          usdExchangeRate: response.exchangeRateQuote.usdRate,
          exchangeRateDate: response.exchangeRateQuote.rateDate,
          exchangeRateSource: response.exchangeRateQuote.source,
          paidByName: updatedData.paidByName,
        );

        if (!lazyMode && tab?.id != null) {
          final mostRecent = await DatabaseProvider.db.getMostRecentBill();
          if (mostRecent != null) {
            await TabManager().addBillsToTab(tab!.id!, [mostRecent.id]);
          }
        }
      } on ApiException catch (e) {
        debugPrint('Failed to upload to backend: $e');
        if (lazyMode || updatedData.currencyCode != 'USD') {
          if (navigator.mounted) navigator.pop();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  updatedData.currencyCode != 'USD'
                      ? 'Could not verify the daily ${updatedData.currencyCode} rate. '
                          'Nothing was saved; retry or use USD.'
                      : 'Could not create your shared bill link. Please retry.',
                ),
              ),
            );
          }
          return;
        }
        await _saveUSDLocally(updatedData);
      } catch (e) {
        debugPrint('Failed to upload to backend: $e');
        if (lazyMode || updatedData.currencyCode != 'USD') {
          if (navigator.mounted) navigator.pop();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  updatedData.currencyCode != 'USD'
                      ? 'Could not save this converted bill. Nothing was saved; '
                          'please retry.'
                      : 'Could not create your shared bill link. Please retry.',
                ),
              ),
            );
          }
          return;
        }
        await _saveUSDLocally(updatedData);
      }

      // Close loading dialog
      if (navigator.mounted) {
        navigator.pop(); // Close loading dialog
      }

      if (!navigator.mounted) {
        return;
      }

      HapticFeedback.mediumImpact();

      if (tab != null) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('Added "$billName" to ${tab.name}'),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        if (navigator.mounted) {
          navigator.popUntil(
            (route) => route.settings.name == '/tab-detail' || route.isFirst,
          );
        }
        return;
      }

      // Show EnhancedShareSheet instead of snackbar
      if (context.mounted) {
        await EnhancedShareSheet.show(
          context: context,
          shareUrl: shareUrl,
          data: updatedData,
        );
      }

      // Return to home
      if (navigator.mounted) {
        navigator.popUntil((route) => route.isFirst);
      }
    } finally {
      _isSaving = false;
    }
  }

  static Future<void> _saveUSDLocally(BillSummaryData data) {
    return _billsManager.saveBill(
      participants: data.participants,
      personShares: data.personShares,
      items: data.items,
      subtotal: data.subtotal,
      tax: data.tax,
      tipAmount: data.tipAmount,
      total: data.total,
      tipPercentage: data.tipPercentage,
      billName: data.billName,
      paidByName: data.paidByName,
    );
  }
}
