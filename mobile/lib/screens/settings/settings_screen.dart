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

import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/screens/settings/widgets/payment_method_item.dart';
import 'package:checks_frontend/config/theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'dart:async';
import 'payment_method_sheet.dart';
import 'package:checks_frontend/screens/settings/widgets/color_picker_sheet.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:share_plus/share_plus.dart';

/// Settings screen for configuring payment methods and app preferences.
///
/// Provides functionality for:
/// - Adding, editing, and removing payment methods for receiving money
/// - Viewing privacy information
/// - Contacting support
/// - Rating the app
/// - Sharing the app with friends
///
/// All settings are persisted locally using SharedPreferences for privacy.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  /// List of payment methods the user has selected to use
  List<String> _selectedPayments = [];

  /// Map storing the user identifier for each payment method
  /// Key: Payment method name, Value: User identifier
  Map<String, String> _paymentIdentifiers = {};

  /// Service for handling preferences
  final _prefsService = PreferencesService();

  /// Display name controller
  final _displayNameController = TextEditingController();

  /// Loading state
  bool _isLoading = true;

  /// Auto-add self to bills toggle
  bool _autoAddSelf = true;
  bool _showBillTotalsInUSD = false;

  /// Debounce timer for display name saving
  Timer? _debounceTimer;

  /// Currently selected accent color
  Color _selectedAccentColor = AppTheme.defaultPrimary;

  /// Custom hex color (non-null when user has set a custom color not in presets)
  Color? _customHexColor;

  /// Available accent color presets
  static const List<Color> _colorPresets = [
    Color(0xFF328983), // Teal (default)
    Color(0xFF2196F3), // Blue
    Color(0xFF9C27B0), // Purple
    Color(0xFFE91E63), // Pink
    Color(0xFFFF5722), // Deep Orange
    Color(0xFF4CAF50), // Green
    Color(0xFF607D8B), // Blue Grey
    Color(0xFF795548), // Brown
    Color(0xFF263238), // Slate
  ];

  @override
  void initState() {
    super.initState();

    // Load saved payment preferences when screen initializes
    _loadPaymentSettings();
  }

  @override
  void dispose() {
    if (_debounceTimer?.isActive ?? false) {
      _debounceTimer?.cancel();
      _prefsService.saveDisplayName(_displayNameController.text.trim());
    }
    _displayNameController.dispose();
    super.dispose();
  }

  /// Loads saved payment preferences from persistent storage
  Future<void> _loadPaymentSettings() async {
    try {
      // Get selected payment methods
      final savedPayments = await _prefsService.getSelectedPaymentMethods();

      // Load identifiers for each payment method
      final savedIdentifiers = await _prefsService.getAllPaymentIdentifiers();

      // Load display name
      final savedName = await _prefsService.getDisplayName();
      if (savedName != null) {
        _displayNameController.text = savedName;
      }

      // Load auto-add self preference
      final autoAdd = await _prefsService.getAutoAddSelf();
      final showBillTotalsInUSD = await _prefsService.getShowBillTotalsInUSD();

      // Load accent color preference
      final savedAccentColor = await _prefsService.getAccentColor();

      // Update state with retrieved values
      if (!mounted) return;
      setState(() {
        _selectedPayments = savedPayments;
        _paymentIdentifiers = savedIdentifiers;
        _autoAddSelf = autoAdd;
        _showBillTotalsInUSD = showBillTotalsInUSD;
        if (savedAccentColor != null) {
          _selectedAccentColor = Color(savedAccentColor);
          // Check if saved color is a custom one (not in presets)
          final isPreset = _colorPresets.any(
            (c) => c.toARGB32() == savedAccentColor,
          );
          if (!isPreset) {
            _customHexColor = Color(savedAccentColor);
          }
        }
        _isLoading = false;
      });
    } catch (e) {
      // Handle error
      if (!mounted) return;
      setState(() {
        _isLoading = false;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Something went wrong loading settings'),
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  /// Persists payment preferences to persistent storage
  Future<void> _savePaymentSettings() async {
    // Save all payment settings
    await _prefsService.saveAllPaymentSettings(
      selectedMethods: _selectedPayments,
      identifiers: _paymentIdentifiers,
    );

    // Show confirmation if widget is still mounted
    if (mounted) {
      HapticFeedback.selectionClick(); // Provide tactile feedback
    }
  }

  /// Saves the display name to preferences
  Future<void> _saveDisplayName() async {
    final name = _displayNameController.text.trim();
    await _prefsService.saveDisplayName(name);
  }

  /// Shows the payment method selection and configuration sheet
  void _showPaymentSelection() {
    showPaymentMethodSheet(
      context: context,
      selectedMethods: _selectedPayments,
      identifiers: _paymentIdentifiers,
      onSave: (selectedMethods, identifiers) {
        if (!mounted) return;
        setState(() {
          _selectedPayments = selectedMethods;
          _paymentIdentifiers = identifiers;
        });
        _savePaymentSettings();
      },
    );
  }

  /// Opens the app store page for leaving a rating
  Future<void> _openAppStore() async {
    try {
      final Uri url = Uri.parse('https://apps.apple.com/app/id6746379502');
      await launchUrl(url);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: const Text('Could not open App Store'),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(10),
            ),
          ),
        );
      }
    }
  }

  /// Opens the device's share sheet to share the app
  Future<void> _shareApp() async {
    const String appStoreLink = 'https://apps.apple.com/app/id6746379502';

    const String shareText =
        'Check out Billington, the easiest way to split bills with friends! $appStoreLink';

    const String subject = 'Try Billington!';

    // Launch the system share sheet
    SharePlus.instance.share(ShareParams(text: shareText, subject: subject));
  }

  /// Handles accent color selection from the color picker
  Future<void> _onAccentColorTapped(Color color) async {
    // Haptic feedback
    HapticFeedback.selectionClick();

    // Save to preferences
    if (color.toARGB32() == AppTheme.defaultPrimary.toARGB32()) {
      await _prefsService.resetAccentColor();
    } else {
      await _prefsService.setAccentColor(color.toARGB32());
    }

    // Update the theme
    AppTheme.setPrimaryColor(color);

    // Update local state
    setState(() {
      _selectedAccentColor = color;
    });

    // ValueNotifier in AppTheme automatically triggers MaterialApp rebuild
  }

  /// Shows the color wheel picker bottom sheet
  void _showHexColorPicker() {
    showColorPickerSheet(
      context: context,
      initialColor: _customHexColor,
      onColorSelected: (color) {
        setState(() {
          _customHexColor = color;
        });
        _onAccentColorTapped(color);
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    // Extract theme data for adaptive styling
    final colorScheme = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: colorScheme.primary,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: const IconThemeData(color: Colors.white),
        title: const Text(
          'Settings',
          style: TextStyle(
            color: Colors.white,
            fontSize: 20,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: SafeArea(
        child:
            _isLoading
                ? const Center(
                  child: CircularProgressIndicator(color: Colors.white),
                )
                : SingleChildScrollView(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 24,
                      vertical: 16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Center(
                          child: Semantics(
                            label: 'Billington mascot',
                            image: true,
                            child: Image.asset(
                              'assets/images/billy.png',
                              width: 140,
                              height: 140,
                              filterQuality: FilterQuality.none,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const SizedBox(height: 4),
                            const Center(
                              child: Text(
                                'Made by a few friends tired of using\nspreadsheets to split the bill.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 16,
                                  height: 1.4,
                                ),
                              ),
                            ),

                            const SizedBox(height: 32),

                              // Display name section
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Your Name',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Used when creating or joining shared tabs.',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 12),
                                    TextField(
                                      controller: _displayNameController,
                                      textCapitalization:
                                          TextCapitalization.words,
                                      style: TextStyle(
                                        color:
                                            Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? Colors.white
                                                : Colors.black87,
                                        fontSize: 16,
                                      ),
                                      decoration: InputDecoration(
                                        hintText: 'Alice',
                                        hintStyle: TextStyle(
                                          color:
                                              Theme.of(context).brightness ==
                                                      Brightness.dark
                                                  ? Colors.white54
                                                  : Colors.black26,
                                        ),
                                        filled: true,
                                        fillColor:
                                            Theme.of(context).brightness ==
                                                    Brightness.dark
                                                ? const Color(0xFF141A1C)
                                                : Colors.white,
                                        prefixIcon: Icon(
                                          Icons.person_outline,
                                          color:
                                              Theme.of(context).brightness ==
                                                      Brightness.dark
                                                  ? const Color(0xFF80CBC4)
                                                  : (_selectedAccentColor
                                                              .computeLuminance() <
                                                          0.08
                                                      ? Colors.black54
                                                      : colorScheme.primary),
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          borderSide:
                                              Theme.of(context).brightness ==
                                                      Brightness.dark
                                                  ? const BorderSide(
                                                    color: Color(0xFF3A4E52),
                                                    width: 1.5,
                                                  )
                                                  : BorderSide.none,
                                        ),
                                        enabledBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          borderSide:
                                              Theme.of(context).brightness ==
                                                      Brightness.dark
                                                  ? const BorderSide(
                                                    color: Color(0xFF3A4E52),
                                                    width: 1.5,
                                                  )
                                                  : BorderSide.none,
                                        ),
                                        focusedBorder: OutlineInputBorder(
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          borderSide: const BorderSide(
                                            color: AppTheme.defaultPrimary,
                                            width: 2,
                                          ),
                                        ),
                                        contentPadding:
                                            const EdgeInsets.symmetric(
                                              horizontal: 16,
                                              vertical: 14,
                                            ),
                                      ),
                                      onChanged: (_) {
                                        _debounceTimer?.cancel();
                                        _debounceTimer = Timer(
                                          const Duration(milliseconds: 500),
                                          _saveDisplayName,
                                        );
                                      },
                                    ),
                                    const SizedBox(height: 12),
                                    const Divider(
                                      color: Colors.white24,
                                      height: 1,
                                    ),
                                    SwitchListTile(
                                      contentPadding: EdgeInsets.zero,
                                      title: const Text(
                                        'Auto-add me to bills',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 15,
                                        ),
                                      ),
                                      subtitle: const Text(
                                        'Automatically add yourself as a participant',
                                        style: TextStyle(
                                          color: Colors.white70,
                                          fontSize: 13,
                                        ),
                                      ),
                                      value: _autoAddSelf,
                                      onChanged: (value) {
                                        setState(() => _autoAddSelf = value);
                                        _prefsService.setAutoAddSelf(value);
                                        HapticFeedback.selectionClick();
                                      },
                                      activeThumbColor: Colors.white,
                                      activeTrackColor: Colors.white.withValues(
                                        alpha: .4,
                                      ),
                                      inactiveThumbColor: Colors.white70,
                                      inactiveTrackColor: Colors.white
                                          .withValues(alpha: .15),
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),
                              SwitchListTile(
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 16,
                                ),
                                tileColor: Colors.white.withValues(alpha: .15),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                title: const Text(
                                  'Show bill totals in USD',
                                  style: TextStyle(color: Colors.white),
                                ),
                                subtitle: const Text(
                                  'Receipt details stay in their original currency. Trips keep their own setting.',
                                  style: TextStyle(color: Colors.white70),
                                ),
                                value: _showBillTotalsInUSD,
                                onChanged: (value) async {
                                  setState(() => _showBillTotalsInUSD = value);
                                  await _prefsService.setShowBillTotalsInUSD(
                                    value,
                                  );
                                  HapticFeedback.selectionClick();
                                },
                                activeThumbColor: Colors.white,
                              ),

                              const SizedBox(height: 16),

                              // Payment methods section - card with either add button or list of methods
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Padding(
                                      padding: EdgeInsets.all(16),
                                      child: Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.spaceBetween,
                                        children: [
                                          Text(
                                            'Payment Options',
                                            style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 18,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),

                                    _selectedPayments.isEmpty
                                        ? Padding(
                                          padding: const EdgeInsets.all(16),
                                          child: FilledButton(
                                            onPressed: _showPaymentSelection,
                                            style: FilledButton.styleFrom(
                                              backgroundColor: Colors.white,
                                              foregroundColor:
                                                  colorScheme.primary,
                                              minimumSize:
                                                  const Size.fromHeight(50),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                            ),
                                            child: const Text(
                                              'Add Payment Methods',
                                              style: TextStyle(
                                                fontSize: 16,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ),
                                        )
                                        : ListView.separated(
                                          shrinkWrap: true,
                                          physics:
                                              const NeverScrollableScrollPhysics(),
                                          itemCount: _selectedPayments.length,
                                          separatorBuilder:
                                              (context, index) => const Divider(
                                                color: Colors.white24,
                                                height: 1,
                                                indent: 16,
                                                endIndent: 16,
                                              ),
                                          itemBuilder: (context, index) {
                                            final paymentMethod =
                                                _selectedPayments[index];
                                            final rawIdentifier =
                                                _paymentIdentifiers[paymentMethod];
                                            final identifier =
                                                (rawIdentifier == null ||
                                                        rawIdentifier.isEmpty)
                                                    ? 'Not set'
                                                    : rawIdentifier;

                                            return PaymentMethodItem(
                                              methodName: paymentMethod,
                                              identifier: identifier,
                                              onEdit: () {
                                                showPaymentMethodSheet(
                                                  context: context,
                                                  selectedMethods:
                                                      _selectedPayments,
                                                  identifiers:
                                                      _paymentIdentifiers,
                                                  onSave: (
                                                    selectedMethods,
                                                    identifiers,
                                                  ) {
                                                    if (!mounted) return;
                                                    setState(() {
                                                      _selectedPayments =
                                                          selectedMethods;
                                                      _paymentIdentifiers =
                                                          identifiers;
                                                    });
                                                    _savePaymentSettings();
                                                  },
                                                );
                                              },
                                              onDelete: () {
                                                if (!mounted) return;
                                                setState(() {
                                                  _selectedPayments.remove(
                                                    paymentMethod,
                                                  );
                                                  _paymentIdentifiers.remove(
                                                    paymentMethod,
                                                  );
                                                });
                                                _savePaymentSettings();
                                              },
                                              onTap: () {
                                                showPaymentMethodSheet(
                                                  context: context,
                                                  selectedMethods:
                                                      _selectedPayments,
                                                  identifiers:
                                                      _paymentIdentifiers,
                                                  onSave: (
                                                    selectedMethods,
                                                    identifiers,
                                                  ) {
                                                    if (!mounted) return;
                                                    setState(() {
                                                      _selectedPayments =
                                                          selectedMethods;
                                                      _paymentIdentifiers =
                                                          identifiers;
                                                    });
                                                    _savePaymentSettings();
                                                  },
                                                );
                                              },
                                            );
                                          },
                                        ),

                                    if (_selectedPayments.isNotEmpty)
                                      Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: OutlinedButton(
                                          onPressed: _showPaymentSelection,
                                          style: OutlinedButton.styleFrom(
                                            side: const BorderSide(
                                              color: Colors.white70,
                                            ),
                                            foregroundColor: Colors.white,
                                            minimumSize: const Size.fromHeight(
                                              50,
                                            ),
                                            shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12),
                                            ),
                                          ),
                                          child: const Text(
                                            'Edit Payment Methods',
                                            style: TextStyle(
                                              fontSize: 16,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 16),

                              // App color section
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'App Color',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    const Text(
                                      'Choose an accent color for the app.',
                                      style: TextStyle(
                                        color: Colors.white70,
                                        fontSize: 13,
                                      ),
                                    ),
                                    const SizedBox(height: 16),
                                    LayoutBuilder(
                                      builder: (context, constraints) {
                                        const columns = 5;
                                        const spacing = 12.0;
                                        final circleSize =
                                            (constraints.maxWidth -
                                                spacing * (columns - 1)) /
                                            columns;
                                        final isCustomActive =
                                            _customHexColor != null &&
                                            _selectedAccentColor.toARGB32() ==
                                                _customHexColor!.toARGB32();

                                        // 9 presets + 1 custom = 10 items, 2 rows of 5
                                        final allItems = [
                                          ..._colorPresets.map((color) {
                                            final isSelected =
                                                _selectedAccentColor
                                                        .toARGB32() ==
                                                    color.toARGB32() &&
                                                !isCustomActive;
                                            return GestureDetector(
                                              onTap: () {
                                                setState(
                                                  () => _customHexColor = null,
                                                );
                                                _onAccentColorTapped(color);
                                              },
                                              child: Container(
                                                width: circleSize,
                                                height: circleSize,
                                                decoration: BoxDecoration(
                                                  color: color,
                                                  shape: BoxShape.circle,
                                                  border: Border.all(
                                                    color:
                                                        isSelected
                                                            ? Colors.white
                                                            : Colors.white
                                                                .withValues(
                                                                  alpha: .3,
                                                                ),
                                                    width: isSelected ? 3 : 1.5,
                                                  ),
                                                ),
                                                child:
                                                    isSelected
                                                        ? Icon(
                                                          Icons.check,
                                                          color: Colors.white,
                                                          size:
                                                              circleSize * 0.5,
                                                        )
                                                        : null,
                                              ),
                                            );
                                          }),
                                          // Custom hex color circle
                                          GestureDetector(
                                            onTap: _showHexColorPicker,
                                            child: Container(
                                              width: circleSize,
                                              height: circleSize,
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                gradient:
                                                    isCustomActive
                                                        ? null
                                                        : const SweepGradient(
                                                          colors: [
                                                            Color(0xFFFF0000),
                                                            Color(0xFFFF8000),
                                                            Color(0xFFFFFF00),
                                                            Color(0xFF00FF00),
                                                            Color(0xFF0080FF),
                                                            Color(0xFF8000FF),
                                                            Color(0xFFFF0000),
                                                          ],
                                                        ),
                                                color:
                                                    isCustomActive
                                                        ? _customHexColor
                                                        : null,
                                                border: Border.all(
                                                  color:
                                                      isCustomActive
                                                          ? Colors.white
                                                          : Colors.white
                                                              .withValues(
                                                                alpha: .3,
                                                              ),
                                                  width:
                                                      isCustomActive ? 3 : 1.5,
                                                ),
                                              ),
                                              child: Icon(
                                                isCustomActive
                                                    ? Icons.check
                                                    : Icons.tag,
                                                color: Colors.white,
                                                size: circleSize * 0.5,
                                              ),
                                            ),
                                          ),
                                        ];

                                        return Wrap(
                                          spacing: spacing,
                                          runSpacing: spacing,
                                          children: allItems,
                                        );
                                      },
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 24),

                              // Privacy information section
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Theme(
                                  data: Theme.of(
                                    context,
                                  ).copyWith(dividerColor: Colors.transparent),
                                  child: ExpansionTile(
                                    title: Row(
                                      children: const [
                                        Icon(
                                          Icons.shield_outlined,
                                          color: Colors.white,
                                          size: 20,
                                        ),
                                        SizedBox(width: 8),
                                        Text(
                                          'Privacy & Data',
                                          style: TextStyle(
                                            color: Colors.white,
                                            fontSize: 18,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      ],
                                    ),
                                    iconColor: Colors.white,
                                    collapsedIconColor: Colors.white70,
                                    tilePadding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                      vertical: 8,
                                    ),
                                    childrenPadding: const EdgeInsets.fromLTRB(
                                      16,
                                      0,
                                      16,
                                      16,
                                    ),
                                    children: [
                                      Text(
                                        'Billington has no accounts. Shared bills and trips auto-expire 60 days after last activity, or can be deleted immediately with one tap. Receipt photos are never stored on servers; offline queued photos delete from this device right after parsing.',
                                        style: const TextStyle(
                                          color: Colors.white70,
                                          fontSize: 14,
                                          height: 1.5,
                                        ),
                                      ),
                                      const SizedBox(height: 8),
                                      Align(
                                        alignment: Alignment.centerLeft,
                                        child: TextButton(
                                          onPressed:
                                              () => launchUrl(
                                                Uri.parse(
                                                  'https://billingtonapp.vercel.app/privacy',
                                                ),
                                                mode:
                                                    LaunchMode
                                                        .externalApplication,
                                              ),
                                          style: TextButton.styleFrom(
                                            foregroundColor: Colors.white,
                                            padding: EdgeInsets.zero,
                                          ),
                                          child: const Text(
                                            'Read the full privacy policy',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),

                              const SizedBox(height: 24),

                              // Support options
                              Container(
                                decoration: BoxDecoration(
                                  color: Colors.white.withValues(alpha: .15),
                                  borderRadius: BorderRadius.circular(16),
                                ),
                                child: Column(
                                  children: [
                                    ListTile(
                                      title: const Text(
                                        'Contact Us',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      leading: const Icon(
                                        Icons.email_outlined,
                                        color: Colors.white,
                                      ),
                                      onTap: () {
                                        final currentContext = context;
                                        final emailUri = Uri(
                                          scheme: 'mailto',
                                          path: 'checkmateapp@duck.com',
                                        );

                                        canLaunchUrl(emailUri).then((
                                          canLaunch,
                                        ) {
                                          if (canLaunch) {
                                            launchUrl(
                                              emailUri,
                                              mode: LaunchMode.platformDefault,
                                              webOnlyWindowName: '_blank',
                                            );
                                          } else {
                                            Clipboard.setData(
                                              const ClipboardData(
                                                text: 'checkmateapp@duck.com',
                                              ),
                                            ).then((_) {
                                              if (currentContext.mounted) {
                                                ScaffoldMessenger.of(
                                                  currentContext,
                                                ).showSnackBar(
                                                  const SnackBar(
                                                    content: Text(
                                                      'Email copied to clipboard',
                                                    ),
                                                    duration: Duration(
                                                      seconds: 2,
                                                    ),
                                                  ),
                                                );
                                              }
                                            });
                                          }
                                        });
                                      },
                                    ),

                                    const Divider(
                                      color: Colors.white24,
                                      height: 1,
                                      indent: 16,
                                      endIndent: 16,
                                    ),

                                    ListTile(
                                      title: const Text(
                                        'Rate Us on App Store',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      subtitle: const Text(
                                        'Love Billington? Let us know!',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                      leading: const Icon(
                                        Icons.star_border_rounded,
                                        color: Colors.white,
                                      ),
                                      onTap: _openAppStore,
                                    ),

                                    const Divider(
                                      color: Colors.white24,
                                      height: 1,
                                      indent: 16,
                                      endIndent: 16,
                                    ),

                                    ListTile(
                                      title: const Text(
                                        'Share with Friends',
                                        style: TextStyle(color: Colors.white),
                                      ),
                                      subtitle: const Text(
                                        'Spread the word!',
                                        style: TextStyle(color: Colors.white70),
                                      ),
                                      leading: const Icon(
                                        Icons.ios_share,
                                        color: Colors.white,
                                      ),
                                      onTap: _shareApp,
                                    ),
                                  ],
                                ),
                              ),

                              const SizedBox(height: 40),

                              const Center(
                                child: Text(
                                  'Version 2.2.4',
                                  style: TextStyle(
                                    color: Colors.white60,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
                ),
      ),
    );
  }
}
