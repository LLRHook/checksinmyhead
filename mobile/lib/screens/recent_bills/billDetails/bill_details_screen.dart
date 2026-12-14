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
import 'package:checks_frontend/screens/quick_split/bill_summary/widgets/bill_name_sheet.dart';
import 'package:checks_frontend/screens/quick_split/bill_summary/widgets/enhanced_share_sheet.dart';
import 'package:checks_frontend/screens/recent_bills/components/participants_card.dart';
import 'package:flutter/material.dart';
import 'package:checks_frontend/screens/lazy_bill_claim_screen.dart';
import 'package:flutter/services.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_manager.dart';
import 'utils/bill_calculations.dart';
import 'utils/recent_bills_share_utils.dart';

class BillDetailsScreen extends StatefulWidget {
  final RecentBillModel bill;
  final bool showBillTotalsInUSD;

  const BillDetailsScreen({
    super.key,
    required this.bill,
    this.showBillTotalsInUSD = false,
  });

  @override
  State<BillDetailsScreen> createState() => _BillDetailsScreenState();
}

class _BillDetailsScreenState extends State<BillDetailsScreen> {
  late RecentBillModel _bill;

  double get _displayedTotal =>
      widget.showBillTotalsInUSD && _bill.hasUSDValuation
          ? _bill.usdTotal
          : _bill.total;
  String get _displayedCurrencyCode =>
      widget.showBillTotalsInUSD && _bill.hasUSDValuation
          ? 'USD'
          : _bill.currencyCode;

  bool _wasNameUpdated = false;

  // Instance of RecentBillsManager for managing bill data
  final _billsManager = RecentBillsManager();

  @override
  void initState() {
    super.initState();

    _bill = widget.bill;
  }

  Future<bool> _showBillNameEditSheet(
    String currentName,
    Function(String) onNameUpdated,
  ) async {
    final newName = await BillNameSheet.show(
      context: context,
      initialName: currentName,
    );

    // Check if name was changed and not empty
    if (newName.isNotEmpty && newName != currentName) {
      HapticFeedback.lightImpact();

      onNameUpdated(newName);
      return true;
    }

    return false;
  }

  // We'll handle the navigation in the back button instead of dispose()
  @override
  void dispose() {
    super.dispose();
  }

  void _promptShareOptions() {
    if (_bill.identityNeedsReview) {
      RecentBillShareUtils.shareBill(_bill);
      return;
    }
    final summaryData = BillSummaryData.fromRecentBill(_bill);
    EnhancedShareSheet.show(
      context: context,
      shareUrl: _bill.shareUrl,
      data: summaryData,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    // Define theme-aware colors for consistent appearance in both modes
    final scaffoldBgColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.grey[50];

    final appBarIconColor = colorScheme.onSurface;

    final titleColor = colorScheme.onSurface;

    final headerShadowColor =
        brightness == Brightness.dark
            ? colorScheme.primary.withValues(alpha: .4)
            : colorScheme.primary.withValues(alpha: .2);

    // Create a single instance of BillCalculations for all child widgets
    // This avoids redundant calculations across different components
    final billCalculations = BillCalculations(_bill);

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      body: SafeArea(
        child: Column(
          children: [
            _buildAppBar(context, appBarIconColor, titleColor, scaffoldBgColor),

            Expanded(
              child: ListView(
                physics:
                    const BouncingScrollPhysics(), // Bouncy scroll for iOS-like feel
                padding: EdgeInsets.zero,
                children: [
                  if (_bill.shareUrl?.startsWith('https://') == true)
                    TextButton(
                      onPressed: () {
                        final uri = Uri.tryParse(_bill.shareUrl!);
                        final token = uri?.queryParameters['t'];
                        if (token != null &&
                            uri!.pathSegments.length == 2 &&
                            uri.pathSegments.first == 'b') {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder:
                                  (_) => LazyBillClaimScreen(
                                    billId: uri.pathSegments.last,
                                    token: token,
                                  ),
                            ),
                          );
                        }
                      },
                      child: const Text(
                        'Current receipt participants and claims',
                      ),
                    ),
                  if (_bill.identityNeedsReview)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Recorded history; ownership needs review.'),
                    ),
                  _buildPremiumHeader(context, headerShadowColor, (
                    newName,
                  ) async {
                    await _billsManager.updateBillName(_bill.id, newName);

                    if (mounted) {
                      setState(() {
                        _bill = RecentBillModel(
                          id: _bill.id,
                          receiptParticipants: _bill.receiptParticipants,
                          currentGraph: _bill.currentGraph,
                          billName: newName,
                          participantNames: _bill.participantNames,
                          participantCount: _bill.participantCount,
                          total: _bill.total,
                          date: _bill.date,
                          subtotal: _bill.subtotal,
                          tax: _bill.tax,
                          tipAmount: _bill.tipAmount,
                          tipPercentage: _bill.tipPercentage,
                          items: _bill.items,
                          color: _bill.color,
                          itemAssignments: _bill.itemAssignments,
                          shareUrl: _bill.shareUrl,
                          currencyCode: _bill.currencyCode,
                          usdExchangeRate: _bill.usdExchangeRate,
                          exchangeRateDate: _bill.exchangeRateDate,
                          exchangeRateSource: _bill.exchangeRateSource,
                          authoritativeUsdTotal: _bill.authoritativeUsdTotal,
                          publicationState: _bill.publicationState,
                          valuationState: _bill.valuationState,
                          failureCode: _bill.failureCode,
                          attachmentState: _bill.attachmentState,
                          savedShares: _bill.savedShares,
                          receiptMetadata: _bill.receiptMetadata,
                        );

                        // Mark that bill name was updated to notify previous screen
                        _wasNameUpdated = true;
                      });
                    }
                  }),

                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      16,
                      16,
                      16,
                      80,
                    ), // Extra bottom padding for FAB
                    child: Column(
                      children: [
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 300),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, child) {
                            return Opacity(
                              opacity: value,
                              child: Transform.translate(
                                offset: Offset(
                                  0,
                                  10 * (1 - value),
                                ), // Slide up as opacity increases
                                child: child,
                              ),
                            );
                          },
                          child: CombinedBillDetailsCard(bill: _bill),
                        ),

                        const SizedBox(height: 16),

                        // Participants card with staggered animation (starts after bill summary)
                        TweenAnimationBuilder<double>(
                          tween: Tween<double>(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 500),
                          curve: Curves.easeOutCubic,
                          builder: (context, value, child) {
                            final delayedValue =
                                (value - 0.3).clamp(0.0, 1.0) * 1.4;
                            return Opacity(
                              opacity: delayedValue,
                              child: Transform.translate(
                                offset: Offset(0, 15 * (1 - delayedValue)),
                                child: child,
                              ),
                            );
                          },
                          child: SortedParticipantsCard(
                            bill: _bill,
                            calculations:
                                billCalculations, // Pass the calculations instance
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0.0, end: 1.0),
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeOutCubic,
        builder: (context, value, child) {
          final delayedValue = (value - 0.3).clamp(0.0, 1.0) * 1.4;
          return Transform.translate(
            offset: Offset(0, 20 * (1 - delayedValue)), // Slide up effect
            child: Opacity(opacity: delayedValue, child: child),
          );
        },
        child: _buildCustomBottomBar(context),
      ),
    );
  }

  Widget _buildCustomBottomBar(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final backgroundColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final shadowColor =
        brightness == Brightness.dark
            ? Colors.black.withValues(alpha: .2)
            : Colors.black.withValues(alpha: .03);

    final outlineColor =
        brightness == Brightness.dark
            ? colorScheme.primary.withValues(alpha: .8)
            : colorScheme.primary;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      decoration: BoxDecoration(
        color: backgroundColor,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 6,
            offset: const Offset(0, -2), // Shadow above the bar
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: _promptShareOptions, // Opens the options sheet
                icon: const Icon(Icons.ios_share, size: 18),
                label: const Text('Share'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: outlineColor,
                  side: BorderSide(color: outlineColor),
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

  Widget _buildAppBar(
    BuildContext context,
    Color iconColor,
    Color titleColor,
    Color? bgColor,
  ) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 8, 8, 0),
      child: Row(
        children: [
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              return Transform.scale(
                scale: 0.8 + (0.2 * value), // Scale from 80% to 100%
                child: Opacity(opacity: value, child: child),
              );
            },
            child: Semantics(
              label: 'Go back',
              button: true,
              child: Material(
                color: Colors.transparent,
                child: InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () {
                    HapticFeedback.selectionClick();
                    if (mounted) {
                      Navigator.pop(context, _wasNameUpdated);
                    }
                  },
                  child: Container(
                    padding: const EdgeInsets.all(8),
                    child: Icon(
                      Icons.arrow_back_ios_new,
                      size: 20,
                      color: iconColor,
                    ),
                  ),
                ),
              ),
            ),
          ),

          const Spacer(), // Push title to center
          TweenAnimationBuilder<double>(
            tween: Tween<double>(begin: 0.0, end: 1.0),
            duration: const Duration(milliseconds: 400),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) {
              return Opacity(
                opacity: value,
                child: Transform.translate(
                  offset: Offset(
                    0,
                    10 * (1 - value),
                  ), // Slide up as opacity increases
                  child: child,
                ),
              );
            },
            child: Text(
              'Bill Details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w600,
                color: titleColor,
              ),
            ),
          ),

          const Spacer(), // Balance layout for centered title
        ],
      ),
    );
  }

  /// Builds the premium header with gradient background and animations
  ///
  /// This method creates an eye-catching header that displays the bill name, date,
  /// and total amount with various animations for a premium feel.
  Widget _buildPremiumHeader(
    BuildContext context,
    Color shadowColor,
    Function(String) onNameUpdated,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final gradientStartColor = colorScheme.primary;
    final gradientEndColor =
        brightness == Brightness.dark
            ? colorScheme.primary.withValues(
              alpha: 0.9,
            ) // Less contrast in dark mode
            : colorScheme.primary.withValues(alpha: .85);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 600),
      curve: Curves.easeOutCubic,
      builder: (context, value, child) {
        return Transform.scale(
          scale: 0.95 + (0.05 * value), // Subtle scaling from 95% to 100%
          child: Opacity(opacity: value, child: child),
        );
      },
      child: Container(
        margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [gradientStartColor, gradientEndColor],
          ),
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: shadowColor,
              blurRadius: 10,
              spreadRadius: 1,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            ShimmerEffect(
              child: Semantics(
                label:
                    'Bill name: ${_bill.billName}. Date: ${_bill.formattedDate}. Tap to edit name',
                button: true,
                child: GestureDetector(
                  onTap: () {
                    HapticFeedback.selectionClick();
                    _showBillNameEditSheet(_bill.billName, onNameUpdated);
                  },
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Flexible(
                            child: Text(
                              _bill.billName,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 20,
                              ),
                              textAlign: TextAlign.center,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 8),
                          const ExcludeSemantics(
                            child: Icon(
                              Icons.edit,
                              color: Colors.white,
                              size: 16,
                            ),
                          ),
                        ],
                      ),

                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            const ExcludeSemantics(
                              child: Icon(
                                Icons.calendar_today,
                                color: Colors.white,
                                size: 14,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              _bill.formattedDate,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w500,
                                fontSize: 14,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),

            TweenAnimationBuilder<double>(
              tween: Tween<double>(begin: 0.8, end: 1.0),
              duration: const Duration(milliseconds: 800),
              curve: Curves.elasticOut, // Bouncy effect for emphasis
              builder: (context, value, child) {
                return Transform.scale(scale: value, child: child);
              },
              child: Semantics(
                label:
                    'Bill total: ${CurrencyFormatter.formatCurrency(_displayedTotal, currencyCode: _displayedCurrencyCode)}',
                child: Text(
                  CurrencyFormatter.formatCurrency(
                    _displayedTotal,
                    currencyCode: _displayedCurrencyCode,
                  ),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 32,
                    letterSpacing: 0.5, // Slight spacing for better readability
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

class ShimmerEffect extends StatefulWidget {
  final Widget child;

  const ShimmerEffect({super.key, required this.child});

  @override
  State<ShimmerEffect> createState() => _ShimmerEffectState();
}

class _ShimmerEffectState extends State<ShimmerEffect>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();

    _controller = AnimationController(
      duration: const Duration(milliseconds: 1500),
      vsync: this,
    )..repeat(reverse: true); // Auto-repeat with reverse for smooth pulsing

    _animation = Tween<double>(
      begin: 0.8,
      end: 1.0,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut));
  }

  @override
  void dispose() {
    // Properly dispose of the animation controller to prevent memory leaks
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Opacity(opacity: _animation.value, child: widget.child);
      },
    );
  }
}

class CombinedBillDetailsCard extends StatelessWidget {
  final RecentBillModel bill;

  const CombinedBillDetailsCard({super.key, required this.bill});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final cardBgColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final cardBorderColor =
        brightness == Brightness.dark
            ? colorScheme.outline.withValues(alpha: .3)
            : Colors.grey.shade200;

    final dividerColor =
        brightness == Brightness.dark
            ? colorScheme.outline.withValues(alpha: .2)
            : Colors.grey.shade200;

    final tipBadgeBgColor =
        brightness == Brightness.dark
            ? colorScheme.primary.withValues(alpha: .2)
            : colorScheme.primary.withValues(alpha: .1);

    final textColor = colorScheme.onSurface;

    return Card(
      elevation: 1,
      surfaceTintColor: cardBgColor,
      color: cardBgColor,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: cardBorderColor, width: 0.5),
      ),
      child: Column(
        children: [
          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              backgroundColor: cardBgColor,
              collapsedBackgroundColor: cardBgColor,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              initiallyExpanded: true,
              onExpansionChanged: (expanded) {
                HapticFeedback.lightImpact();
              },
              title: Row(
                children: [
                  Text(
                    'Items',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: colorScheme.primary,
                    ),
                  ),
                  const Spacer(),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: .15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      '${bill.items?.length ?? 0}',
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 12,
                        color: colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    bottom: 16,
                  ),
                  child: Column(
                    children:
                        bill.items?.map((item) {
                          final name =
                              item['name'] as String? ?? 'Unknown Item';
                          final price =
                              (item['price'] as num?)?.toDouble() ?? 0.0;

                          return _buildItemRow(
                            context,
                            name,
                            price,
                            colorScheme,
                          );
                        }).toList() ??
                        [],
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: dividerColor),

          Theme(
            data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
            child: ExpansionTile(
              backgroundColor: cardBgColor,
              collapsedBackgroundColor: cardBgColor,
              tilePadding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              initiallyExpanded: true,
              onExpansionChanged: (expanded) {
                HapticFeedback.lightImpact();
              },
              title: Row(
                children: [
                  Text(
                    'Breakdown',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                      color: colorScheme.primary,
                    ),
                  ),
                ],
              ),
              children: [
                Padding(
                  padding: const EdgeInsets.only(
                    left: 16,
                    right: 16,
                    bottom: 16,
                  ),
                  child: Column(
                    children: [
                      _buildDetailRow(
                        context,
                        'Subtotal',
                        bill.subtotal,
                        textColor: textColor,
                      ),
                      const SizedBox(height: 12),

                      _buildDetailRow(
                        context,
                        'Tax',
                        bill.tax,
                        textColor: textColor,
                      ),

                      // Tip row - only shown if tip amount is greater than zero
                      if (bill.tipAmount > 0) ...[
                        const SizedBox(height: 12),
                        Semantics(
                          label:
                              'Tip: ${CurrencyFormatter.formatCurrency(bill.tipAmount, currencyCode: bill.currencyCode)}, ${bill.tipPercentage.toStringAsFixed(0)} percent',
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('Tip', style: TextStyle(color: textColor)),
                              Row(
                                children: [
                                  // Tip amount in currency format
                                  Text(
                                    CurrencyFormatter.formatCurrency(
                                      bill.tipAmount,
                                      currencyCode: bill.currencyCode,
                                    ),
                                    style: TextStyle(
                                      fontWeight: FontWeight.w500,
                                      color: textColor,
                                    ),
                                  ),
                                  const SizedBox(width: 6),
                                  // Tip percentage badge
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: tipBadgeBgColor,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      '${bill.tipPercentage.toStringAsFixed(0)}%',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w500,
                                        color: colorScheme.primary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemRow(
    BuildContext context,
    String name,
    double price,
    ColorScheme colorScheme,
  ) {
    return Semantics(
      label:
          '$name, ${CurrencyFormatter.formatCurrency(price, currencyCode: bill.currencyCode)}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Expanded(
              child: Text(
                name,
                style: TextStyle(fontSize: 14, color: colorScheme.onSurface),
              ),
            ),
            Text(
              CurrencyFormatter.formatCurrency(
                price,
                currencyCode: bill.currencyCode,
              ),
              style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 14,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(
    BuildContext context,
    String label,
    double value, {
    Color? textColor,
  }) {
    return Semantics(
      label:
          '$label: ${CurrencyFormatter.formatCurrency(value, currencyCode: bill.currencyCode)}',
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontWeight: FontWeight.normal,
              fontSize: 14,
              color: textColor,
            ),
          ),
          Text(
            CurrencyFormatter.formatCurrency(
              value,
              currencyCode: bill.currencyCode,
            ),
            style: TextStyle(
              fontWeight: FontWeight.w500,
              fontSize: 14,
              color: textColor,
            ),
          ),
        ],
      ),
    );
  }
}

/// SortedParticipantsCard
///
/// A wrapper around ParticipantsCard that sorts participants by amount owed in descending order
class SortedParticipantsCard extends StatelessWidget {
  final RecentBillModel bill;
  final BillCalculations calculations;

  const SortedParticipantsCard({
    super.key,
    required this.bill,
    required this.calculations,
  });

  @override
  Widget build(BuildContext context) {
    if (bill.identityNeedsReview) {
      return RecordedParticipationHistory(bill: bill);
    }
    final personTotals = calculations.calculatePersonTotals();

    final hasRealAssignments = calculations.hasRealAssignments();
    final equalShare = calculations.calculateEqualShare();

    final order = List.generate(bill.participants.length, (i) => i)
      ..sort((a, b) {
        final amountA =
            hasRealAssignments
                ? personTotals[bill.participants[a].clientRef] ?? 0
                : equalShare;
        final amountB =
            hasRealAssignments
                ? personTotals[bill.participants[b].clientRef] ?? 0
                : equalShare;
        return amountB.compareTo(amountA);
      });
    return ParticipantsCard(
      bill: bill,
      calculations: calculations,
      participantOrder: order,
    );
  }
}

/// Raw historical rows preserve recorded amounts/flags without inferred ownership.
class RecordedParticipationHistory extends StatelessWidget {
  const RecordedParticipationHistory({super.key, required this.bill});
  final RecentBillModel bill;
  @override
  Widget build(BuildContext context) {
    final rows = bill.recordedShares;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Recorded result; ownership needs review',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (var i = 0; i < rows.length; i++)
              ListTile(
                title: Text(
                  '${rows[i]['person_name'] ?? rows[i]['name'] ?? ''}'.isEmpty
                      ? 'Unnamed · recorded row ${rows[i]['id'] ?? rows[i]['recorded_share_id'] ?? i + 1}'
                      : '${rows[i]['person_name'] ?? rows[i]['name']} · recorded row ${rows[i]['id'] ?? rows[i]['recorded_share_id'] ?? i + 1}',
                ),
                subtitle: Text(
                  rows[i]['paid'] == true
                      ? 'Marked paid (manual)'
                      : rows[i]['paid'] == false
                      ? 'Not marked paid'
                      : 'Paid state unavailable',
                ),
                trailing: Text(
                  rows[i]['total'] is num && (rows[i]['total'] as num).isFinite
                      ? CurrencyFormatter.formatCurrency(
                        (rows[i]['total'] as num).toDouble(),
                        currencyCode: bill.currencyCode,
                      )
                      : 'Amount unavailable',
                ),
              ),
            if (rows.isEmpty) ...[
              const Text(
                'Per-person amounts are unavailable. Recorded item assignments are shown without assigning ownership.',
              ),
              for (final item in bill.items ?? <Map<String, dynamic>>[])
                ListTile(
                  title: Text(item['name'] as String? ?? 'Recorded item'),
                  subtitle: Text(
                    '${item['assignments'] ?? 'No recorded assignments'}',
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
