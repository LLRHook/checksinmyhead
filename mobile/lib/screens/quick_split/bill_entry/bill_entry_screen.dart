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

import 'package:checks_frontend/config/theme.dart';
import 'package:checks_frontend/screens/quick_split/item_assignment/item_assignment_screen.dart';
import 'package:checks_frontend/screens/quick_split/bill_summary/bill_summary_screen.dart';
import 'package:checks_frontend/screens/quick_split/item_assignment/models/assignment_result.dart';
import 'package:checks_frontend/screens/quick_split/participant_selection/participant_selection_sheet.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/tab.dart';

// Models
import 'models/bill_data.dart';

// Widgets
import 'widgets/participant_avatars.dart';
import 'widgets/scan_receipt_button.dart';
import 'widgets/bill_total_section.dart';
import 'widgets/tip_options_section.dart';
import 'widgets/items_section.dart';
import 'widgets/bill_summary_section.dart';
import 'widgets/continue_button.dart';
import 'widgets/currency_section.dart';
import 'widgets/currency_conversion_preview.dart';

/// BillEntryScreen - Main interface for entering bill details
///
/// This screen allows users to:
/// - Enter bill subtotal and tax
/// - Configure tip amount (percentage or custom)
/// - Add itemized expenses
/// - Review bill summary before proceeding
///
/// The screen handles validation to ensure that:
/// - A subtotal is entered
/// - At least one item is added
/// - The items' total matches the entered subtotal
///
/// Inputs:
///   - List of participants from the previous screen
///
/// Side effects:
///   - Creates and manages a BillData instance
///   - Navigates to ItemAssignmentScreen when valid data is entered
class BillEntryScreen extends StatefulWidget {
  final List<Person> participants;
  final bool lazyMode;
  final AppTab? tab;
  final ParsedReceipt? initialScan;

  const BillEntryScreen({
    super.key,
    required this.participants,
    this.lazyMode = false,
    this.tab,
    this.initialScan,
  });

  @override
  State<BillEntryScreen> createState() => _BillEntryScreenState();
}

class _BillEntryScreenState extends State<BillEntryScreen> {
  late final BillData _billData;
  late List<Person> _participants;
  late bool _lazyMode;

  @override
  void initState() {
    super.initState();
    _billData = BillData();
    _participants = List<Person>.from(widget.participants);
    _lazyMode = widget.lazyMode;
    if (widget.initialScan != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _billData.populateFromScan(widget.initialScan!);
      });
    }
  }

  Future<void> _switchToAssignPeople() async {
    final picked = await pickParticipantsSheet(
      context,
      initialParticipants: _participants,
    );
    if (picked == null || picked.isEmpty || !mounted) return;
    setState(() {
      _participants = picked;
      _lazyMode = false;
    });
  }

  @override
  void dispose() {
    _billData.dispose();
    super.dispose();
  }

  /// Validates bill data and proceeds to item assignment screen
  ///
  /// Checks that:
  /// - Subtotal is greater than zero
  /// - At least one item has been added
  /// - Total of all items matches the entered subtotal (within rounding tolerance)
  void _continueToItemAssignment() {
    if (!_billData.hasUsableExchangeRate || _billData.isLoadingExchangeRate) {
      _showSnackBar(
        _billData.exchangeRateError ??
            'Wait for the daily USD rate, or choose USD.',
      );
      return;
    }
    if (_billData.subtotal <= 0) {
      _showSnackBar('Please enter a subtotal amount');
      return;
    }

    // Check if items have been added
    if (_billData.items.isEmpty) {
      HapticFeedback.mediumImpact();
      final itemName =
          (_billData.scannedVendor != null &&
                  _billData.scannedVendor!.trim().isNotEmpty)
              ? _billData.scannedVendor!.trim()
              : 'Shared expense';

      if (_lazyMode || _participants.isEmpty) {
        final singleItem = BillItem(
          name: itemName,
          price: _billData.subtotal,
          assignments: {},
          splitWays: _billData.flatSplitWays,
        );
        Navigator.of(context).push(
          MaterialPageRoute(
            builder:
                (context) => BillSummaryScreen(
                  participants: const <Person>[],
                  personShares: const <Person, double>{},
                  items: [singleItem],
                  subtotal: _billData.subtotal,
                  tax: _billData.tax,
                  taxIncluded: _billData.taxIncluded,
                  serviceCharge: _billData.serviceCharge,
                  tipAmount: _billData.tipAmount,
                  total: _billData.total,
                  tipPercentage: _billData.tipPercentage,
                  isCustomTipAmount: _billData.useCustomTipAmount,
                  scannedVendor: _billData.scannedVendor,
                  lazyMode: true,
                  currencyCode: _billData.currencyCode,
                  tab: widget.tab,
                ),
          ),
        );
        return;
      }

      final count = _participants.length;
      final evenPct = 100.0 / count;
      final singleItem = BillItem(
        name: itemName,
        price: _billData.subtotal,
        assignments: {for (final p in _participants) p: evenPct},
      );
      final totalCents = (_billData.total * 100).round();
      final baseCents = totalCents ~/ count;
      final remainder = totalCents - (baseCents * count);
      final shares = <Person, double>{
        for (var i = 0; i < count; i++)
          _participants[i]: (baseCents + (i < remainder ? 1 : 0)) / 100.0,
      };
      Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              (context) => BillSummaryScreen(
                participants: _participants,
                personShares: shares,
                items: [singleItem],
                subtotal: _billData.subtotal,
                tax: _billData.tax,
                taxIncluded: _billData.taxIncluded,
                serviceCharge: _billData.serviceCharge,
                tipAmount: _billData.tipAmount,
                total: _billData.total,
                tipPercentage: _billData.tipPercentage,
                isCustomTipAmount: _billData.useCustomTipAmount,
                scannedVendor: _billData.scannedVendor,
                currencyCode: _billData.currencyCode,
                tab: widget.tab,
              ),
        ),
      );
      return;
    }

    // Check if items total matches the subtotal (allowing for a small rounding error)
    final difference = (_billData.subtotal - _billData.itemsTotal).abs();
    if (difference > 0.01) {
      _showValidationError('Missing some items? Your totals don\'t match yet.');
      return;
    }

    // Provide haptic feedback for continuing
    HapticFeedback.mediumImpact();

    // All good, navigate to the next screen
    _navigateToItemAssignment();
  }

  /// Shows a detailed validation error in a bottom sheet
  ///
  /// Displays an error message with an icon and a dismissible button,
  /// providing clear feedback about validation issues.
  void _showValidationError(String message) {
    // Provide haptic feedback for error
    HapticFeedback.vibrate();

    // Show modern validation error banner
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isDismissible: true,
      builder: (context) {
        final colorScheme = Theme.of(context).colorScheme;
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Error icon in a colored container
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colorScheme.error.withValues(alpha: .1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(
                  Icons.error_outline,
                  color: colorScheme.error,
                  size: 28,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Items Don\'t Add Up',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: colorScheme.onSurface,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                message,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () {
                        Navigator.pop(context);
                        HapticFeedback.mediumImpact();
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text(
                        'OK, GOT IT',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  /// Navigates to the item assignment screen with bill data
  ///
  /// Passes all necessary bill information to the next screen for
  /// assigning items to participants.
  void _navigateToItemAssignment() async {
    if (_lazyMode) {
      Navigator.of(context).push(
        MaterialPageRoute(
          builder:
              (context) => BillSummaryScreen(
                participants: const <Person>[],
                personShares: const <Person, double>{},
                items: _billData.items,
                subtotal: _billData.subtotal,
                tax: _billData.tax,
                taxIncluded: _billData.taxIncluded,
                serviceCharge: _billData.serviceCharge,
                tipAmount: _billData.tipAmount,
                total: _billData.total,
                tipPercentage: _billData.tipPercentage,
                isCustomTipAmount: _billData.useCustomTipAmount,
                scannedVendor: _billData.scannedVendor,
                lazyMode: true,
                currencyCode: _billData.currencyCode,
                tab: widget.tab,
              ),
        ),
      );
      return;
    }

    // Create a deep copy of the original items with their assignments
    final originalItems =
        _billData.items
            .map(
              (item) => BillItem(
                name: item.name,
                price: item.price,
                assignments: Map.from(item.assignments),
                splitWays: item.splitWays,
              ),
            )
            .toList();

    // Navigate to item assignment screen
    final result = await Navigator.of(context).push(
      MaterialPageRoute(
        builder:
            (context) => ItemAssignmentScreen(
              participants: _participants,
              items: originalItems,
              subtotal: _billData.subtotal,
              tax: _billData.tax,
              tipAmount: _billData.tipAmount,
              total: _billData.total,
              tipPercentage: _billData.tipPercentage,
              isCustomTipAmount: _billData.useCustomTipAmount,
              initialBirthdayPerson: _billData.birthdayPerson,
              scannedVendor: _billData.scannedVendor,
              currencyCode: _billData.currencyCode,
              tab: widget.tab,
            ),
      ),
    );

    // If result was returned with assignments, update items and birthday person
    if (result != null && result is AssignmentResult) {
      // Clear existing items
      while (_billData.items.isNotEmpty) {
        _billData.removeItem(0);
      }

      // Add returned items back with deep copy of assignments
      for (final item in result.items) {
        _billData.addItem(item.name, item.price);
        // Copy assignments from the returned item to the newly added one
        final index = _billData.items.length - 1;
        _billData.items[index].assignments = Map.from(item.assignments);
      }

      // Update birthday person if it was set
      _billData.birthdayPerson = result.birthdayPerson;
    }
  }

  /// Shows a floating snackbar with an info icon
  ///
  /// Used for lightweight notifications that don't require
  /// user intervention to dismiss.
  void _showSnackBar(String message) {
    // Provide haptic feedback for error
    HapticFeedback.vibrate();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.info_outline, color: Colors.white, size: 18),
            const SizedBox(width: 10),
            Expanded(child: Text(message)),
          ],
        ),
        behavior: SnackBarBehavior.floating,
        width: MediaQuery.of(context).size.width * 0.9,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: true,
      child: ChangeNotifierProvider.value(
        value: _billData,
        child: Scaffold(
          appBar: AppBar(
            title: const Text('Enter Bill Details'),
            centerTitle: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new),
              onPressed: () => Navigator.of(context).pop(),
              tooltip: 'Back',
            ),
            actions: [
              Consumer<BillData>(
                builder:
                    (context, billData, _) => IconButton(
                      icon: const Icon(Icons.more_vert),
                      tooltip: 'Receipt currency: ${billData.currencyCode}',
                      onPressed:
                          () => CurrencySection.show(
                            context: context,
                            billData: billData,
                          ),
                    ),
              ),
            ],
          ),
          body: GestureDetector(
            // Dismiss keyboard when tapping outside input fields
            onTap: () => FocusScope.of(context).unfocus(),
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              children: [
                if (!_lazyMode) ...[
                  // Horizontal scrollable list of participant avatars
                  ParticipantAvatars(participants: _participants),

                  const SizedBox(height: AppSpacing.large),
                ] else ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _switchToAssignPeople,
                      icon: const Icon(Icons.group_add_outlined, size: 18),
                      label: const Text('Assign People'),
                    ),
                  ),
                  const SizedBox(height: 4),
                ],

                // Scan a receipt to auto-fill bill details
                ScanReceiptButton(tab: widget.tab),

                const SizedBox(height: AppSpacing.large),

                // Preview the bill in the tab's display currency.
                Consumer<BillData>(
                  builder: (context, billData, _) {
                    return widget.tab != null &&
                            widget.tab!.displayCurrency != billData.currencyCode
                        ? CurrencyConversionPreview(
                          amount: billData.total,
                          fromCurrency: billData.currencyCode,
                          toCurrency: widget.tab!.displayCurrency,
                        )
                        : const SizedBox.shrink();
                  },
                ),

                const SizedBox(height: AppSpacing.large),

                // Subtotal, tax, tax-included, service charge & optional card override
                BillTotalSection(
                  settlementCurrency: widget.tab?.displayCurrency,
                ),

                const SizedBox(height: AppSpacing.large),

                // Tip configuration (percentage or custom amount)
                const TipOptionsSection(),

                const SizedBox(height: AppSpacing.large),

                // Itemized bill entry with progress tracking
                ItemsSection(showSnackBar: _showSnackBar),

                Consumer<BillData>(
                  builder: (context, billData, _) {
                    if (billData.subtotal <= 0 || billData.items.isNotEmpty) {
                      return const SizedBox.shrink();
                    }
                    final colorScheme = Theme.of(context).colorScheme;
                    if (_lazyMode || _participants.isEmpty) {
                      return Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              'Split into spots:',
                              style: TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                            for (final n in [1, 2, 3, 4])
                              ChoiceChip(
                                label: Text(n == 1 ? '1' : '÷$n'),
                                selected: billData.flatSplitWays == n,
                                onSelected: (_) => billData.setFlatSplitWays(n),
                              ),
                            FilterChip(
                              label: const Text('No tip (0%)'),
                              selected:
                                  !billData.useCustomTipAmount &&
                                  billData.tipPercentage == 0,
                              onSelected: (_) {
                                billData.toggleCustomTipAmount(false);
                                billData.setTipPercentage(
                                  billData.tipPercentage == 0 ? 18 : 0,
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    }
                    return Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Row(
                        children: [
                          Icon(
                            Icons.bolt_rounded,
                            size: 16,
                            color: colorScheme.primary,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              'No receipt items? Tap Continue to split evenly across ${_participants.length} ${_participants.length == 1 ? 'person' : 'people'}.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: colorScheme.onSurfaceVariant,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),

                const SizedBox(height: AppSpacing.large),

                // Overview of bill totals
                const BillSummarySection(),

                const SizedBox(height: AppSpacing.large),

                // Adaptive continue button with validation
                ContinueButton(onPressed: _continueToItemAssignment),

                const SizedBox(height: AppSpacing.large),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
