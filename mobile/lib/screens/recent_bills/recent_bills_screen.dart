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

import 'package:checks_frontend/screens/recent_bills/components/loading_dots.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_manager.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'components/empty_bills_state.dart';
import 'components/loading_bills_state.dart';
import 'components/recent_bill_card.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';

/// RecentBillsScreen
///
/// A screen that displays a user's saved bill history, with functionality
/// for viewing, refreshing, and managing saved bills.
///
/// Features:
/// - Displays a list of recent bills in chronological order
/// - Pull-to-refresh support for updating the bill list
/// - Loading states with animated indicators
/// - Empty state when no bills exist
/// - Actions for deleting individual bills or all bills
/// - Haptic feedback for improved user experience
/// - Theme-aware styling that adapts to light/dark mode
///
/// This screen serves as the central hub for accessing bill history
/// and provides entry points to detailed bill views.
class RecentBillsScreen extends StatefulWidget {
  const RecentBillsScreen({super.key});

  @override
  State<RecentBillsScreen> createState() => _RecentBillsScreenState();
}

class _RecentBillsScreenState extends State<RecentBillsScreen>
    with SingleTickerProviderStateMixin {
  /// Flag indicating whether bills are currently loading (only for manual refresh)
  bool _isLoading = false;

  List<RecentBillModel> _bills = [];

  late AnimationController _refreshAnimationController;

  bool _isRefreshButtonClicked = false;
  bool _showBillTotalsInUSD = false;

  /// Instance of RecentBillsManager for managing bill data
  final _billsManager = RecentBillsManager();

  @override
  void initState() {
    super.initState();

    _refreshAnimationController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 745),
    );

    // Load bills from storage when the screen is first shown
    _loadBills();
  }

  @override
  void dispose() {
    // Clean up animation controller to prevent memory leaks
    _refreshAnimationController.dispose();
    super.dispose();
  }

  /// Loads bills from persistent storage
  ///
  /// Bills are stored locally in SQLite, so reads are near-instant.
  Future<void> _loadBills() async {
    try {
      final bills = await _billsManager.getRecentBills();
      final showBillTotalsInUSD =
          await PreferencesService().getShowBillTotalsInUSD();

      // Update state if widget is still mounted
      if (mounted) {
        setState(() {
          _bills = bills;
          _showBillTotalsInUSD = showBillTotalsInUSD;
          _isLoading = false;
          _isRefreshButtonClicked = false;
        });

        _refreshAnimationController.stop();
        _refreshAnimationController.reset();
      }
    } catch (e) {
      // Handle errors gracefully
      if (mounted) {
        setState(() {
          _isLoading = false;
          _isRefreshButtonClicked = false;
        });

        _refreshAnimationController.stop();
        _refreshAnimationController.reset();

        _showErrorSnackBar('Failed to load recent bills');
      }
    }
  }

  void _showDeleteConfirmation() {
    HapticFeedback.mediumImpact();

    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final backgroundColor =
        brightness == Brightness.dark
            ? colorScheme.surfaceContainerHighest
            : Colors.white;

    final warningColor =
        brightness == Brightness.dark
            ? Color(0xFF6D0D12) // Deeper red for dark mode
            : Color(0xFFFDECEE); // Light red background for light mode

    final warningTextColor =
        brightness == Brightness.dark
            ? Color(0xFFFF8282) // Lighter red text for dark mode
            : Color(0xFFB3261E); // Darker red text for light mode

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      barrierColor: Colors.black.withValues(alpha: .5),
      builder: (context) {
        return TweenAnimationBuilder<double>(
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOutCubic,
          tween: Tween(begin: 1.0, end: 0.0),
          builder: (context, value, child) {
            return Transform.translate(
              offset: Offset(0, 50 * value),
              child: Opacity(opacity: 1 - value, child: child),
            );
          },
          child: Container(
            padding: const EdgeInsets.only(top: 12),
            decoration: BoxDecoration(
              color: backgroundColor,
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(28),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: .12),
                  blurRadius: 12,
                  offset: const Offset(0, -4),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ExcludeSemantics(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.withValues(alpha: .3),
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 24),

                Container(
                  width: 64,
                  height: 64,
                  decoration: BoxDecoration(
                    color: warningColor,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.delete_forever_rounded,
                    color: warningTextColor,
                    size: 32,
                  ),
                ),
                const SizedBox(height: 24),

                Text(
                  'Delete All Bills',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    color: colorScheme.onSurface,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 12),

                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 36),
                  child: Text(
                    'This will permanently delete all ${_bills.length} bills from your history. This action cannot be undone.',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w400,
                      color: colorScheme.onSurfaceVariant,
                      height: 1.4,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: 32),

                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            HapticFeedback.lightImpact(); // Subtle feedback
                          },
                          style: OutlinedButton.styleFrom(
                            foregroundColor: colorScheme.onSurface,
                            backgroundColor: Colors.transparent,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                              side: BorderSide(
                                color: colorScheme.outlineVariant,
                                width: 1.5,
                              ),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Cancel',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),

                      const SizedBox(width: 16),

                      Expanded(
                        child: FilledButton(
                          onPressed: () {
                            Navigator.of(context).pop();

                            HapticFeedback.heavyImpact();

                            if (mounted) {
                              setState(() {
                                _isLoading = true;
                              });
                            }

                            _billsManager.clearAllBills().then((_) {
                              _loadBills();
                            });
                          },
                          style: FilledButton.styleFrom(
                            backgroundColor: colorScheme.errorContainer,
                            foregroundColor: colorScheme.onErrorContainer,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16),
                            ),
                            elevation: 0,
                          ),
                          child: const Text(
                            'Delete All',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // Extra padding to account for bottom safe area on devices with notches
                SizedBox(height: MediaQuery.of(context).padding.bottom),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showErrorSnackBar(String message) {
    HapticFeedback.vibrate();

    final brightness = Theme.of(context).brightness;
    final snackBarBgColor =
        brightness == Brightness.dark
            ? const Color(0xFF3A0D0D) // Darker red for dark mode
            : Theme.of(context).colorScheme.error;

    final snackBarTextColor = Colors.white;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(Icons.error_outline, color: snackBarTextColor),
            const SizedBox(width: 10),
            Expanded(
              child: Text(message, style: TextStyle(color: snackBarTextColor)),
            ),
          ],
        ),
        behavior: SnackBarBehavior.floating, // Float above content
        width: MediaQuery.of(context).size.width * 0.9, // Responsive width
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        backgroundColor: snackBarBgColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;

    final scaffoldBgColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.grey[50];

    final appBarBgColor =
        brightness == Brightness.dark ? colorScheme.surface : Colors.white;

    final appBarIconColor = colorScheme.onSurface;

    final titleColor = colorScheme.onSurface;

    final headerTextColor = Colors.white;
    final headerSecondaryTextColor = Colors.white.withValues(alpha: .9);
    final headerIconBgColor = Colors.white.withValues(alpha: .2);

    return Scaffold(
      backgroundColor: scaffoldBgColor,
      appBar: AppBar(
        title: Text(
          'Recent Bills',
          style: TextStyle(fontWeight: FontWeight.w600, color: titleColor),
        ),
        centerTitle: true,
        backgroundColor: appBarBgColor,
        elevation: 0,
        iconTheme: IconThemeData(color: appBarIconColor),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 20),
          tooltip: 'Go back',
          onPressed: () {
            HapticFeedback.selectionClick(); // Tactile feedback
            Navigator.pop(context);
          },
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.delete_forever_outlined),
            tooltip: 'Delete all bills',
            color: colorScheme.error,
            onPressed: () {
              // Only enable if not currently loading and bills exist
              if (!_isRefreshButtonClicked &&
                  !_isLoading &&
                  _bills.isNotEmpty) {
                HapticFeedback.selectionClick(); // Tactile feedback
                _showDeleteConfirmation();
              }
            },
          ),

          IconButton(
            tooltip: 'Refresh bills',
            icon: AnimatedBuilder(
              animation: _refreshAnimationController,
              builder: (context, child) {
                // Only show rotation animation when refresh is in progress
                if (_isRefreshButtonClicked) {
                  return Transform.rotate(
                    angle: _refreshAnimationController.value * 2.0 * 3.14159,
                    child: const Icon(Icons.refresh_outlined),
                  );
                } else {
                  return const Icon(Icons.refresh_outlined);
                }
              },
            ),
            onPressed: () {
              // Only enable if not already refreshing
              if (!_isRefreshButtonClicked && !_isLoading) {
                HapticFeedback.selectionClick(); // Tactile feedback

                setState(() {
                  _isRefreshButtonClicked = true;
                });

                _refreshAnimationController.reset();
                _refreshAnimationController.repeat();

                _loadBills();
              }
            },
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadBills,
        color: colorScheme.primary,
        child: ListView(
          physics:
              const AlwaysScrollableScrollPhysics(), // Enable overscroll for refresh
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          children: [
            _buildListHeader(
              headerTextColor,
              headerSecondaryTextColor,
              headerIconBgColor,
              colorScheme,
            ),

            if (_isLoading)
              const LoadingBillsState() // Loading placeholder
            else if (_bills.isEmpty)
              const EmptyBillsState() // Empty state with CTA
            else
              _buildBillsList(), // List of bill cards
          ],
        ),
      ),
    );
  }

  /// Builds the header with bill count and information
  ///
  /// This method creates a visually appealing header card that displays
  /// the bill count and helpful information about bill storage limits.
  ///
  /// Parameters:
  /// - headerTextColor: Color for primary text
  /// - headerSecondaryTextColor: Color for secondary text
  /// - headerIconBgColor: Background color for the icon container
  /// - colorScheme: The current theme's color scheme
  Widget _buildListHeader(
    Color headerTextColor,
    Color headerSecondaryTextColor,
    Color headerIconBgColor,
    ColorScheme colorScheme,
  ) {
    final brightness = Theme.of(context).brightness;

    final shadowColor =
        brightness == Brightness.dark
            ? colorScheme.primary.withValues(
              alpha: 0.5,
            ) // More visible in dark mode
            : colorScheme.primary.withValues(alpha: .3);

    return Semantics(
      label:
          _isLoading
              ? 'Recent bills, loading'
              : '${_bills.length} recent ${_bills.length == 1 ? 'bill' : 'bills'}. History holds up to 30 receipts; pending and trip receipts are protected.',
      child: Container(
        margin: const EdgeInsets.only(bottom: 20),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        decoration: BoxDecoration(
          color: colorScheme.primary,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: shadowColor,
              blurRadius: 8,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: headerIconBgColor,
                shape: BoxShape.circle,
              ),
              child:
                  _isLoading
                      ? _buildAnimatedDots(
                        headerTextColor,
                      ) // Show dots when loading
                      : Text(
                        '${_bills.length}', // Show actual count when loaded
                        style: TextStyle(
                          color: headerTextColor,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
            ),

            const SizedBox(width: 12),

            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Recent Bills',
                    style: TextStyle(
                      color: headerTextColor,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text.rich(
                          TextSpan(
                            style: TextStyle(
                              color: headerSecondaryTextColor,
                              fontSize: 12,
                              fontWeight: FontWeight.w300,
                              height: 1.3,
                            ),
                            children: const [
                              TextSpan(
                                text:
                                    'History holds up to 30 receipts; pending and trip receipts are protected. ',
                              ),
                              TextSpan(text: '\n'),
                              TextSpan(
                                text:
                                    'If history is full, remove an unneeded receipt before saving another.',
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedDots(Color dotColor) {
    return SizedBox(
      width: 24,
      height: 20,
      child: Center(
        child: LoadingDots(color: dotColor, size: 4.0, spacing: 3.0),
      ),
    );
  }

  /// Handles deleting a bill or refreshing a specific bill
  ///
  /// This method can be used in two ways:
  /// 1. When billId >= 0, it deletes that specific bill
  /// 2. When billId is -1, it acts as a refresh for the entire list
  ///
  /// This dual-purpose approach allows for a smooth UX with quick updates.
  Future<void> _handleBillDeleted(int billId) async {
    // If billId is -1, we're just doing a refresh, not a delete
    if (billId == -1) {
      // Just reload the bills without showing loading state
      final bills = await _billsManager.getRecentBills();
      if (mounted) {
        setState(() {
          _bills = bills;
        });
      }
      return;
    }

    // Otherwise, delete the bill from storage
    await _billsManager.deleteBill(billId);

    if (mounted) {
      setState(() {
        _bills.removeWhere((bill) => bill.id == billId);
      });
    }
  }

  /// Builds the list of bill cards
  ///
  /// This method sorts bills by date (newest first) and creates
  /// a card for each bill with appropriate callbacks.
  Widget _buildBillsList() {
    // Sort bills by date (newest first)
    final sortedBills = List<RecentBillModel>.from(_bills)
      ..sort((a, b) => b.date.compareTo(a.date));

    // Create a card for each bill with the onDeleted callback that
    // updates state without a full reload for better UX
    return Column(
      children:
          sortedBills
              .map(
                (bill) => RecentBillCard(
                  bill: bill,
                  showBillTotalsInUSD: _showBillTotalsInUSD,
                  onDeleted: () => _handleBillDeleted(bill.id),
                  onRefreshNeeded:
                      () => _handleBillDeleted(-1), // Special refresh signal
                  onRetryUpload:
                      bill.shareUrl == null
                          ? () async {
                            final url = await _billsManager
                                .retrySingleBillUpload(bill.id);
                            return url;
                          }
                          : null,
                ),
              )
              .toList(),
    );
  }
}
