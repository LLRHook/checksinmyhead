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

import 'package:checks_frontend/screens/quick_split/bill_entry/widgets/receipt_review_sheet.dart';
import 'package:checks_frontend/screens/recent_bills/models/recent_bill_manager.dart';
import 'package:checks_frontend/screens/recent_bills/recent_bills_screen.dart';
import 'package:checks_frontend/screens/settings/settings_screen.dart';
import 'package:checks_frontend/services/offline_receipt_queue.dart';
import 'package:checks_frontend/widgets/billington_pixel_card.dart';
import 'package:checks_frontend/widgets/offline_queue_banner.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:checks_frontend/screens/tabs/tabs_screen.dart';
import 'quick_split/bill_entry/bill_entry_screen.dart';
import 'quick_split/participant_selection/participant_selection_sheet.dart';

// Purpose: Serves as the main entry point/home screen for the Billington bill-splitting app.
// This screen provides navigation to core app features with an animated interface.
//
// Features:
// - Quick Split: Opens participant selection for bill splitting
// - Tabs: Organize bills by trip or event
// - Recent Bills: Shows history of previous bill splits
// - Settings: Access to app configuration options
//
// Animations:
// - Uses fade-in animations for a smooth user experience
//

class LandingScreen extends StatefulWidget {
  final VoidCallback? onStartupReady;

  const LandingScreen({super.key, this.onStartupReady});

  @override
  State<LandingScreen> createState() => _LandingScreenState();
}

class _LandingScreenState extends State<LandingScreen>
    with SingleTickerProviderStateMixin {
  // Animation controller to handle all animations on the landing screen
  late AnimationController _animationController;

  // Animation for fading in the content
  late Animation<double> _fadeInAnimation;

  @override
  void initState() {
    super.initState();

    // Initialize animation controller with 700ms duration
    _animationController = AnimationController(
      duration: const Duration(milliseconds: 700),
      vsync: this, // The SingleTickerProviderStateMixin provides vsync
    );

    // Create a fade-in animation that eases out
    _fadeInAnimation = Tween<double>(begin: 0.0, end: 1.0).animate(
      CurvedAnimation(parent: _animationController, curve: Curves.easeOut),
    );

    // Start the animation immediately when screen loads
    _animationController.forward();

    // Silently retry uploading bills missing share URLs and load offline queue
    RecentBillsManager().retryPendingUploads();
    OfflineReceiptQueue.instance.load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onStartupReady?.call();
    });
  }

  Future<void> _parseQueuedScan(QueuedReceiptScan scan) async {
    try {
      final parsed = await OfflineReceiptQueue.instance.processScan(scan);
      if (!mounted) return;
      final confirmed = await showModalBottomSheet<dynamic>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ReceiptReviewSheet(receipt: parsed),
      );
      if (confirmed == null || !mounted) return;
      Navigator.push(
        context,
        MaterialPageRoute(
          builder:
              (_) => BillEntryScreen(
                participants: const [],
                lazyMode: true,
                initialScan: confirmed,
              ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(e.toString()),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  void dispose() {
    // Clean up animation controller to prevent memory leaks
    _animationController.dispose();
    super.dispose();
  }

  /// Opens the bottom sheet for selecting participants in a bill split
  void _showQuickSplitSheet() {
    HapticFeedback.mediumImpact();
    showParticipantSelectionSheet(context);
  }

  /// Opens the lazy split flow without participant setup.
  void _showLazySplitFlow() {
    HapticFeedback.mediumImpact();
    Navigator.push(
      context,
      MaterialPageRoute(
        builder:
            (context) =>
                const BillEntryScreen(participants: [], lazyMode: true),
      ),
    );
  }

  /// Navigates to the tabs screen
  void _navigateToTabs() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const TabsScreen()),
    );
  }

  /// Navigates to the screen showing history of recent bills
  void _navigateToRecentBills() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const RecentBillsScreen()),
    );
  }

  /// Navigates to the app settings screen
  void _navigateToSettings() {
    HapticFeedback.selectionClick();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (context) => const SettingsScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Get the app's color scheme for consistent styling
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.primary,
      resizeToAvoidBottomInset: false,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        actions: [
          // Settings button in top-right corner
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: IconButton(
              icon: const Icon(Icons.settings, color: Colors.white, size: 26),
              onPressed: _navigateToSettings,
              tooltip: 'Settings',
            ),
          ),
        ],
      ),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: IntrinsicHeight(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24),
                    child: FadeTransition(
                      opacity: _fadeInAnimation,
                      child: Column(
                        children: [
                          const Spacer(flex: 2),

                          // Logo — crisp 8-bit brand header
                          Semantics(
                            label: 'Billington app logo',
                            image: true,
                            child: Column(
                              children: [
                                Image.asset(
                                  'assets/images/billy.png',
                                  width: 80,
                                  height: 80,
                                  filterQuality: FilterQuality.none,
                                ),
                                const SizedBox(height: 14),
                                Image.asset(
                                  'assets/images/billington.png',
                                  width: 196,
                                  filterQuality: FilterQuality.none,
                                ),
                              ],
                            ),
                          ),

                          OfflineQueueBanner(
                            margin: const EdgeInsets.only(top: 16),
                            onParseScan: _parseQueuedScan,
                          ),

                          const Spacer(flex: 2),

                          // Primary Hero: Lazy-first Split a Bill (no upfront roster)
                          PixelCard(
                            color: BillingtonPalette.paperLight,
                            borderColor: BillingtonPalette.borderLight,
                            shadowColor: const Color(0xFF153233),
                            onTap: _showLazySplitFlow,
                            padding: const EdgeInsets.symmetric(
                              vertical: 20,
                              horizontal: 20,
                            ),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFEAB949),
                                        borderRadius: BorderRadius.circular(6),
                                        border: Border.all(
                                          color: BillingtonPalette.borderLight,
                                          width: 1.5,
                                        ),
                                      ),
                                      child: const Icon(
                                        Icons.receipt_long_rounded,
                                        size: 20,
                                        color: BillingtonPalette.borderLight,
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    const Text(
                                      'Split a Bill',
                                      style: TextStyle(
                                        fontSize: 21,
                                        fontWeight: FontWeight.w800,
                                        color: BillingtonPalette.borderLight,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                const Text(
                                  'Scan or enter once · Share a 1-tap claim link',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w500,
                                    color: BillingtonPalette.inkMutedLight,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Secondary option: Classic upfront participant selection
                          TextButton.icon(
                            onPressed: _showQuickSplitSheet,
                            icon: const Icon(Icons.group_add_outlined, size: 18),
                            label: const Text(
                              'I\'ll split it myself',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            style: TextButton.styleFrom(
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 8,
                              ),
                            ),
                          ),

                          const SizedBox(height: 16),

                          // Secondary row: Trips and Recent Bills
                          Row(
                            children: [
                              Expanded(
                                child: PixelCard(
                                  color: const Color(0xFF153233),
                                  borderColor: const Color(0xFF0D2021),
                                  shadowColor: const Color(0xFF0A1819),
                                  onTap: _navigateToTabs,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                    horizontal: 12,
                                  ),
                                  child: const Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.luggage_outlined,
                                        size: 24,
                                        color: Color(0xFFEAB949),
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        'Trips',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: PixelCard(
                                  color: const Color(0xFF153233),
                                  borderColor: const Color(0xFF0D2021),
                                  shadowColor: const Color(0xFF0A1819),
                                  onTap: _navigateToRecentBills,
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 16,
                                    horizontal: 12,
                                  ),
                                  child: const Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        Icons.history,
                                        size: 24,
                                        color: Color(0xFFEAB949),
                                      ),
                                      SizedBox(height: 6),
                                      Text(
                                        'Recent Bills',
                                        style: TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.white,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),

                          const Spacer(flex: 3),
                          const SizedBox(height: 24),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
