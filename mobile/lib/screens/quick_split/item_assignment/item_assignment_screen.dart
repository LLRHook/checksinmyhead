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

import 'package:checks_frontend/screens/quick_split/item_assignment/dialogs/custom_split_dialog.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/tab.dart';
import 'tutorial/tutorial_manager.dart';

import 'widgets/unassigned_amount_banner.dart';
import 'widgets/assignment_app_bar.dart';
import 'widgets/assignment_bottom_bar.dart';
import 'widgets/item_card.dart'; // Import the enhanced version

import 'package:checks_frontend/screens/quick_split/bill_summary/bill_summary_screen.dart';

import 'providers/assignment_provider.dart';
import 'utils/assignment_utils.dart';
import 'models/assignment_result.dart';

class ItemAssignmentScreen extends StatefulWidget {
  final List<Person> participants;
  final List<BillItem> items;
  final double subtotal;
  final double tax;
  final double tipAmount;
  final double total;
  final double tipPercentage;
  // Whether tip was entered as a custom amount rather than percentage
  final bool isCustomTipAmount;
  final Person? initialBirthdayPerson;
  final String? scannedVendor;
  final String currencyCode;
  final AppTab? tab;

  const ItemAssignmentScreen({
    super.key,
    required this.participants,
    required this.items,
    required this.subtotal,
    required this.tax,
    required this.tipAmount,
    required this.total,
    required this.tipPercentage,
    required this.isCustomTipAmount,
    this.initialBirthdayPerson,
    this.scannedVendor,
    this.currencyCode = 'USD',
    this.tab,
  });

  @override
  State<ItemAssignmentScreen> createState() => _ItemAssignmentScreenState();
}

class _ItemAssignmentScreenState extends State<ItemAssignmentScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _animationController;

  late TutorialManager _tutorialManager;
  bool _tutorialManagerInitialized = false;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 300),
    );
    _animationController.forward();

    _initTutorialManager();
  }

  Future<void> _initTutorialManager() async {
    _tutorialManager = await TutorialManager.create();
    if (mounted) {
      setState(() {
        _tutorialManagerInitialized = true;
      });

      _tutorialManager.initializeWithDelay(() => context, mounted);
    }
  }

  @override
  void dispose() {
    _animationController.dispose();

    if (_tutorialManagerInitialized) {
      _tutorialManager.dispose();
    }

    super.dispose();
  }

  void _checkAssignmentComplete(
    BuildContext context,
    AssignmentProvider provider,
  ) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final dialogBgColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final errorIconBgColor = colorScheme.error.withValues(
      alpha: brightness == Brightness.dark ? 0.2 : 0.1,
    );

    if (provider.unassignedAmount > 0.01) {
      HapticFeedback.vibrate();

      showModalBottomSheet(
        context: context,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        isDismissible: true,
        backgroundColor: dialogBgColor,
        builder: (context) {
          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: errorIconBgColor,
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
                  'Items Not Fully Assigned',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: colorScheme.onSurface,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  "There's still ${CurrencyFormatter.formatCurrency(provider.unassignedAmount, currencyCode: widget.currencyCode)} unassigned. Please assign all items before continuing.",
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
      return;
    }

    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder:
            (context, animation, secondaryAnimation) => BillSummaryScreen(
              participants: widget.participants,
              personShares: provider.personFinalShares,
              items: widget.items,
              subtotal: widget.subtotal,
              tax: widget.tax,
              tipAmount: widget.tipAmount,
              total: widget.total,
              birthdayPerson: provider.birthdayPerson,
              tipPercentage: widget.tipPercentage,
              isCustomTipAmount: widget.isCustomTipAmount,
              scannedVendor: widget.scannedVendor,
              currencyCode: widget.currencyCode,
              tab: widget.tab,
            ),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          const begin = Offset(1.0, 0.0);
          const end = Offset.zero;
          const curve = Curves.easeInOutCubic;
          var tween = Tween(
            begin: begin,
            end: end,
          ).chain(CurveTween(curve: curve));
          return SlideTransition(
            position: animation.drive(tween),
            child: child,
          );
        },
      ),
    );
  }

  void _continueToSummary(AssignmentProvider provider) {
    HapticFeedback.mediumImpact();
    _checkAssignmentComplete(context, provider);
  }

  void _showCustomSplitDialog(
    BillItem item,
    List<Person> preselectedPeople,
    AssignmentProvider provider,
  ) {
    showCustomSplitDialog(
      context: context,
      item: item,
      participants: widget.participants,
      onAssign: provider.assignItem,
      preselectedPeople: preselectedPeople,
      birthdayPerson: provider.birthdayPerson,
      currencyCode: widget.currencyCode,
    );
  }

  @override
  Widget build(BuildContext context) {
    return ChangeNotifierProvider(
      create:
          (_) => AssignmentProvider(
            participants: widget.participants,
            items: widget.items,
            subtotal: widget.subtotal,
            tax: widget.tax,
            tipAmount: widget.tipAmount,
            total: widget.total,
            tipPercentage: widget.tipPercentage,
            isCustomTipAmount: widget.isCustomTipAmount,
            initialBirthdayPerson: widget.initialBirthdayPerson,
          ),
      child: Consumer<AssignmentProvider>(
        builder: (context, provider, _) {
          return PopScope(
            canPop: false,
            onPopInvokedWithResult: (didPop, result) {
              if (didPop) return;
              Navigator.pop(
                context,
                AssignmentResult(
                  items: provider.items,
                  birthdayPerson: provider.birthdayPerson,
                ),
              );
            },
            child: Scaffold(
              appBar: AssignmentAppBar(
                onBackPressed: () {
                  Navigator.pop(
                    context,
                    AssignmentResult(
                      items: provider.items,
                      birthdayPerson: provider.birthdayPerson,
                    ),
                  );
                },
                onHelpPressed:
                    _tutorialManagerInitialized
                        ? () => _tutorialManager.showTutorial(context)
                        : null,
                showHelpButton: _tutorialManagerInitialized,
              ),
              body: SafeArea(
                top: false,
                bottom: false,
                child: Column(
                  children: [
                    if (provider.unassignedAmount > 0.01)
                      UnassignedAmountBanner(
                        unassignedAmount: provider.unassignedAmount,
                        currencyCode: widget.currencyCode,
                        onSplitEvenly: provider.splitUnassignedAmountEvenly,
                      ),
                    _buildBillInfoPanel(provider),
                    Expanded(child: _buildItemsListView(provider)),
                    AssignmentBottomBar(
                      totalBill: widget.total,
                      currencyCode: widget.currencyCode,
                      onContinueTap: () => _continueToSummary(provider),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBillInfoPanel(AssignmentProvider provider) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final assignedAmount = widget.subtotal - provider.unassignedAmount;
    final assignedPercentage =
        widget.subtotal > 0
            ? (assignedAmount / widget.subtotal * 100).clamp(0.0, 100.0)
            : 0.0;

    // Theme-aware colors - using transparent background in dark mode for seamless look
    final panelBgColor =
        brightness == Brightness.dark ? Colors.transparent : Colors.white;

    final shadowColor =
        brightness == Brightness.dark
            ? Colors
                .transparent // No shadow in dark mode for seamless look
            : Colors.black.withValues(alpha: .05);

    final labelColor =
        brightness == Brightness.dark
            ? colorScheme.onSurface.withValues(alpha: .7)
            : Colors.grey.shade600;

    final valueColor = colorScheme.onSurface;

    final successColor =
        brightness == Brightness.dark
            ? Colors
                .green
                .shade400 // Lighter green for dark mode
            : Colors.green.shade700;

    final trackBgColor =
        brightness == Brightness.dark
            ? Colors.grey.shade900.withValues(alpha: .4)
            : Colors.grey.shade200;

    return Container(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
      decoration: BoxDecoration(
        color: panelBgColor,
        boxShadow: [
          BoxShadow(
            color: shadowColor,
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Subtotal',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: labelColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    label: CurrencyFormatter.formatCurrency(
                      widget.subtotal,
                      currencyCode: widget.currencyCode,
                    ),
                    child: Text(
                      CurrencyFormatter.formatCurrency(
                        widget.subtotal,
                        currencyCode: widget.currencyCode,
                      ),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: valueColor,
                      ),
                    ),
                  ),
                ],
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'Assigned',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                      color: labelColor,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Semantics(
                    label:
                        '${assignedAmount.toStringAsFixed(2)} dollars assigned',
                    child: Text(
                      CurrencyFormatter.formatCurrency(
                        assignedAmount,
                        currencyCode: widget.currencyCode,
                      ),
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w600,
                        color:
                            assignedPercentage >= 100
                                ? successColor
                                : colorScheme.primary,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),

          const SizedBox(height: 12),

          // Progress bar (decorative, percentage conveyed by text below)
          ExcludeSemantics(
            child: Stack(
              children: [
                // Background track
                Container(
                  height: 6,
                  decoration: BoxDecoration(
                    color: trackBgColor,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),

                // Progress indicator, sized from the track so side insets
                // cannot overstate the assigned share.
                LayoutBuilder(
                  builder:
                      (context, constraints) => AnimatedContainer(
                        duration: const Duration(milliseconds: 300),
                        curve: Curves.easeOutCubic,
                        height: 6,
                        width:
                            constraints.maxWidth * (assignedPercentage / 100),
                        decoration: BoxDecoration(
                          color:
                              assignedPercentage >= 100
                                  ? successColor
                                  : colorScheme.primary,
                          borderRadius: BorderRadius.circular(3),
                        ),
                      ),
                ),
              ],
            ),
          ),

          // Percentage text
          Align(
            alignment: Alignment.centerRight,
            child: Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Semantics(
                label:
                    '${assignedPercentage.toStringAsFixed(0)} percent assigned',
                child: Text(
                  '${assignedPercentage.toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color:
                        assignedPercentage >= 100
                            ? successColor
                            : colorScheme.primary,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildItemsListView(AssignmentProvider provider) {
    return ListView.builder(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: widget.items.length,
      itemBuilder: (context, index) {
        final item = widget.items[index];

        // Calculate percentage of item assigned
        final assignedPercentage = item.assignments.values.fold(
          0.0,
          (sum, value) => sum + value,
        );

        final assignedPeople = AssignmentUtils.getAssignedPeopleForItem(item);

        return ItemCard(
          key: ValueKey('item-${item.name}'),
          item: item,
          assignedPercentage: assignedPercentage,
          participants: widget.participants,
          assignedPeople: assignedPeople,
          universalItemIcon: provider.universalItemIcon,
          onAssign: provider.assignItem,
          onSplitEvenly: provider.splitItemEvenly,
          onShowCustomSplit:
              (item, preselectedPeople) =>
                  _showCustomSplitDialog(item, preselectedPeople, provider),
          birthdayPerson: provider.birthdayPerson,
          onBirthdayToggle: provider.toggleBirthdayPerson,
          getPersonBillPercentage: provider.getPersonBillPercentage,
          currencyCode: widget.currencyCode,
        );
      },
    );
  }
}
