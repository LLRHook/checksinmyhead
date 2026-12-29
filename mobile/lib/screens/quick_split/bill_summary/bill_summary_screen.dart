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

import 'package:flutter/material.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';

// Import refactored components
import 'models/bill_summary_data.dart';
import 'utils/calculation_utils.dart';
import 'widgets/bill_total_card.dart';
import 'widgets/bottom_bar.dart';
import 'widgets/enhanced_share_sheet.dart';
import 'widgets/person_card.dart';

/// BillSummaryScreen - Displays a complete bill breakdown with sharing options
///
/// This screen shows the final bill summary, including total amount, item breakdown,
/// and individual shares for each participant. It allows users to share the bill
/// via the platform's share sheet and save the bill for later reference.
///
/// Inputs:
///   - Participant list and their respective shares
///   - Bill items with prices and assignments
///   - Bill totals (subtotal, tax, tip, final total)
///   - Tip configuration (percentage or custom amount)
///   - Optional birthday person who pays nothing
///
/// Side effects:
///   - Saves share preferences to persistent storage
///   - Can trigger system share sheet
///   - Can save bill to recent bills database
class BillSummaryScreen extends StatefulWidget {
  final List<Person> participants;
  final Map<Person, double> personShares;
  final List<BillItem> items;
  final double subtotal;
  final double tax;
  final bool taxIncluded;
  final double serviceCharge;
  final double tipAmount;
  final double total;
  final Person? birthdayPerson;
  final double tipPercentage;
  final bool isCustomTipAmount;
  final String? scannedVendor;
  final bool lazyMode;
  final String currencyCode;
  final AppTab? tab;

  const BillSummaryScreen({
    super.key,
    required this.participants,
    required this.personShares,
    required this.items,
    required this.subtotal,
    required this.tax,
    this.taxIncluded = false,
    this.serviceCharge = 0.0,
    required this.tipAmount,
    required this.total,
    this.birthdayPerson,
    this.tipPercentage = 0.0,
    this.isCustomTipAmount = false,
    this.scannedVendor,
    this.lazyMode = false,
    this.currencyCode = 'USD',
    this.tab,
  });

  @override
  State<BillSummaryScreen> createState() => _BillSummaryScreenState();
}

class _BillSummaryScreenState extends State<BillSummaryScreen> {
  // Bill summary data
  late BillSummaryData _summaryData;
  final TextEditingController _billTitleController = TextEditingController();
  final Set<int> _ownerClaimedItems = <int>{};
  String _ownerName = 'Host';
  double _ownerShareTotal = 0.0;
  String? _paidByName;
  String? _savedDisplayName;

  Person get _ownerPerson => Person(name: _ownerName, color: Colors.teal);

  List<String> get _payerOptions {
    final seen = <String>{};
    final options = <String>[];
    for (final p in widget.participants) {
      final name = p.name.trim();
      if (name.isNotEmpty && seen.add(name.toLowerCase())) {
        options.add(name);
      }
    }
    final saved = _savedDisplayName?.trim() ?? '';
    if (saved.isNotEmpty && seen.add(saved.toLowerCase())) {
      options.insert(0, saved);
    }
    return options;
  }

  @override
  void initState() {
    super.initState();

    // Build bill name from scanned vendor if available
    String billName = '';
    if (widget.scannedVendor != null && widget.scannedVendor!.isNotEmpty) {
      final now = DateTime.now();
      final date =
          '${now.month.toString().padLeft(2, '0')}/${now.day.toString().padLeft(2, '0')}';
      billName = '${widget.scannedVendor} $date';
    }
    _billTitleController.text = billName;

    // Consolidate bill data into a single object for easier passing to widgets
    _summaryData = BillSummaryData(
      participants: widget.participants,
      personShares: widget.personShares,
      items: widget.items,
      subtotal: widget.subtotal,
      tax: widget.tax,
      taxIncluded: widget.taxIncluded,
      serviceCharge: widget.serviceCharge,
      tipAmount: widget.tipAmount,
      total: widget.total,
      birthdayPerson: widget.birthdayPerson,
      tipPercentage: widget.tipPercentage,
      isCustomTipAmount: widget.isCustomTipAmount,
      billName: billName,
      paymentMethods: const <Map<String, String>>[],
      currencyCode: widget.currencyCode,
    );

    if (widget.lazyMode) {
      _loadOwnerName();
    } else if (widget.participants.isNotEmpty) {
      _paidByName = widget.participants.first.name;
      _summaryData = _summaryData.copyWith(paidByName: _paidByName);
      _initPayerName();
    }
  }

  @override
  void dispose() {
    _billTitleController.dispose();
    super.dispose();
  }

  Future<void> _initPayerName() async {
    final saved = (await PreferencesService().getDisplayName())?.trim() ?? '';
    if (!mounted || saved.isEmpty) return;
    setState(() {
      _savedDisplayName = saved;
      final match = widget.participants
          .where((p) => p.name.trim().toLowerCase() == saved.toLowerCase())
          .map((p) => p.name.trim())
          .firstOrNull;
      if (match != null) {
        _paidByName = match;
        _summaryData = _summaryData.copyWith(paidByName: match);
      }
    });
  }

  Future<void> _loadOwnerName() async {
    final saved = await PreferencesService().getDisplayName();
    final trimmed = saved?.trim() ?? '';
    if (!mounted || trimmed.isEmpty) return;
    setState(() {
      _ownerName = trimmed;
      if (_ownerClaimedItems.isNotEmpty) {
        _syncOwnerClaims();
      }
    });
  }

  double _roundCents(double value) => (value * 100).roundToDouble() / 100;

  void _syncOwnerClaims() {
    final owner = _ownerPerson;
    final updatedItems = <BillItem>[
      for (var index = 0; index < widget.items.length; index++)
        BillItem(
          name: widget.items[index].name,
          price: widget.items[index].price,
          splitWays: widget.items[index].splitWays,
          assignments:
              _ownerClaimedItems.contains(index)
                  ? {owner: 100.0 / widget.items[index].splitWays}
                  : {},
        ),
    ];

    final ownerSubtotal = _ownerClaimedItems.fold<double>(
      0,
      (sum, index) =>
          sum +
          (widget.items[index].price / widget.items[index].splitWays),
    );
    final proportion =
        widget.subtotal > 0
            ? (ownerSubtotal / widget.subtotal).clamp(0.0, 1.0)
            : 0.0;
    final effectiveTax = widget.taxIncluded ? 0.0 : widget.tax;
    final ownerTax = _roundCents(effectiveTax * proportion);
    final ownerService = _roundCents(widget.serviceCharge * proportion);
    final ownerTip = _roundCents(widget.tipAmount * proportion);
    final ownerTotal = _roundCents(
      ownerSubtotal + ownerTax + ownerService + ownerTip,
    );

    _ownerShareTotal = _ownerClaimedItems.isEmpty ? 0.0 : ownerTotal;
    _summaryData = _summaryData.copyWith(
      items: updatedItems,
      subtotal: widget.subtotal,
      tax: widget.tax,
      taxIncluded: widget.taxIncluded,
      serviceCharge: widget.serviceCharge,
      tipAmount: widget.tipAmount,
      total: widget.total,
      paidByName: _ownerName,
      participants: _ownerClaimedItems.isEmpty ? const [] : [owner],
      personShares:
          _ownerClaimedItems.isEmpty ? const {} : {owner: ownerTotal},
    );
  }

  void _toggleOwnerItem(int itemIndex, bool selected) {
    setState(() {
      if (selected) {
        _ownerClaimedItems.add(itemIndex);
      } else {
        _ownerClaimedItems.remove(itemIndex);
      }
      _syncOwnerClaims();
    });
  }

  /// Shows the enhanced share sheet (text-only since bill hasn't been uploaded yet)
  void _promptShareOptions() {
    EnhancedShareSheet.show(
      context: context,
      shareUrl: null,
      data: _summaryData,
    );
  }

  @override
  Widget build(BuildContext context) {
    final sortedParticipants = _summaryData.sortedParticipants;
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    // Theme-aware colors for light/dark mode support
    final backgroundColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final appBarColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final titleColor = colorScheme.onSurface;

    // Only override text color in dark mode
    final sectionTitleColor =
        brightness == Brightness.dark
            ? Colors.white
            : null; // Use default for light mode

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: AppBar(
        title: Text(
          'Bill Summary',
          style: TextStyle(fontWeight: FontWeight.bold, color: titleColor),
        ),
        centerTitle: true,
        backgroundColor: appBarColor,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new, color: titleColor),
          onPressed: () => Navigator.pop(context),
          tooltip: 'Back',
        ),
      ),
      body: Stack(
        children: [
          // Main scrollable content
          SafeArea(
            child: Column(
              children: [
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      // Inline optional bill title (eliminates modal popup on Done/Create Link)
                      TextField(
                        controller: _billTitleController,
                        textCapitalization: TextCapitalization.words,
                        decoration: InputDecoration(
                          labelText: 'Bill title (optional)',
                          hintText: 'Dinner Check',
                          prefixIcon: const Icon(Icons.edit_outlined, size: 18),
                          isDense: true,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onChanged: (value) {
                          _summaryData = _summaryData.copyWith(billName: value);
                        },
                      ),

                      const SizedBox(height: 12),

                      // Bill total card shows overall bill with items breakdown
                      BillTotalCard(data: _summaryData),

                      const SizedBox(height: 16),

                      if (widget.lazyMode && widget.participants.isEmpty) ...[
                        Text(
                          'What did you have?',
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: sectionTitleColor,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'Select your items now. They\'ll stay on the receipt as paid so totals still match.',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: colorScheme.onSurfaceVariant),
                        ),
                        if (_ownerClaimedItems.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Your share (marked paid): ${CurrencyFormatter.formatCurrency(_ownerShareTotal, currencyCode: widget.currencyCode)} · Remaining for friends: ${CurrencyFormatter.formatCurrency((widget.total - _ownerShareTotal).clamp(0.0, widget.total), currencyCode: widget.currencyCode)}',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: colorScheme.primary,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],
                        const SizedBox(height: 10),
                        for (
                          var index = 0;
                          index < widget.items.length;
                          index++
                        )
                          CheckboxListTile(
                            value: _ownerClaimedItems.contains(index),
                            onChanged:
                                (value) =>
                                    _toggleOwnerItem(index, value ?? false),
                            title: Text(
                              widget.items[index].splitWays > 1
                                  ? '${widget.items[index].name} (1/${widget.items[index].splitWays} spot)'
                                  : widget.items[index].name,
                            ),
                            subtitle: Text(
                              widget.items[index].splitWays > 1
                                  ? '${CurrencyFormatter.formatCurrency(widget.items[index].price / widget.items[index].splitWays, currencyCode: widget.currencyCode)} of ${CurrencyFormatter.formatCurrency(widget.items[index].price, currencyCode: widget.currencyCode)}'
                                  : CurrencyFormatter.formatCurrency(
                                    widget.items[index].price,
                                    currencyCode: widget.currencyCode,
                                  ),
                            ),
                            contentPadding: EdgeInsets.zero,
                            controlAffinity: ListTileControlAffinity.leading,
                          ),
                        const SizedBox(height: 16),
                      ],

                      // Individual shares section
                      if (!widget.lazyMode && sortedParticipants.isNotEmpty) ...[
                        if (_payerOptions.length > 1 || widget.tab != null) ...[
                          Text(
                            'Paid by',
                            style: Theme.of(
                              context,
                            ).textTheme.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                              color: sectionTitleColor,
                            ),
                          ),
                          const SizedBox(height: 8),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final option in _payerOptions)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(option),
                                      selected:
                                          _paidByName?.toLowerCase() ==
                                          option.toLowerCase(),
                                      onSelected: (_) {
                                        setState(() {
                                          _paidByName = option;
                                          _summaryData = _summaryData.copyWith(
                                            paidByName: option,
                                          );
                                        });
                                      },
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 16),
                        ],
                        Text(
                          'Individual Shares',
                          style: Theme.of(
                            context,
                          ).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.bold,
                            color: sectionTitleColor,
                          ),
                        ),
                        const SizedBox(height: 12),

                        // Generate a PersonCard for each participant
                        // Compute batch-corrected amounts so totals sum exactly
                        ...() {
                          final corrected =
                              CalculationUtils.calculateAllPersonAmounts(
                                participants: sortedParticipants,
                                personShares: _summaryData.personShares,
                                items: _summaryData.items,
                                subtotal: _summaryData.subtotal,
                                tax: _summaryData.tax,
                                tipAmount: _summaryData.tipAmount,
                                total: _summaryData.total,
                              );
                          return sortedParticipants.map(
                            (person) => PersonCard(
                              person: person,
                              data: _summaryData,
                              correctedTotal: corrected[person]?['total'],
                            ),
                          );
                        }(),
                      ],

                      // Extra space to ensure content isn't hidden behind the bottom bar
                      const SizedBox(height: 80),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: BottomBar(
              onShareTap: _promptShareOptions,
              onDoneTap: () async {
                await DoneButtonHandler.handleDone(
                  context,
                  data: _summaryData,
                  lazyMode: widget.lazyMode,
                  tab: widget.tab,
                );
              },
              data:
                  _summaryData, // Pass the entire data object instead of individual props
              lazyMode: widget.lazyMode,
              tab: widget.tab,
            ),
          ),
        ],
      ),
    );
  }
}
