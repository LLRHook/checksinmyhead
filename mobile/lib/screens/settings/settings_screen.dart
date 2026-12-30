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
import 'package:checks_frontend/config/theme.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/screens/settings/widgets/color_picker_sheet.dart';
import 'package:checks_frontend/screens/settings/widgets/payment_method_item.dart';
import 'package:checks_frontend/widgets/billington_pixel_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';
import 'payment_method_sheet.dart';

class _ColorPreset {
  final String name;
  final Color color;

  const _ColorPreset(this.name, this.color);
}

/// Settings screen for configuring payment methods and app preferences.
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  List<String> _selectedPayments = [];
  Map<String, String> _paymentIdentifiers = {};

  final _prefsService = PreferencesService();
  final _displayNameController = TextEditingController();

  bool _isLoading = true;
  bool _autoAddSelf = true;
  bool _showBillTotalsInUSD = false;
  Timer? _debounceTimer;

  Color _selectedAccentColor = AppTheme.defaultPrimary;
  Color? _customHexColor;

  /// Curated cohesive Billington palettes (default teal + 8 rich tones).
  static const List<_ColorPreset> _colorPresets = [
    _ColorPreset('Billington Teal', Color(0xFF328983)),
    _ColorPreset('Deep Sea', Color(0xFF1E5B63)),
    _ColorPreset('Pine', Color(0xFF2D6A4F)),
    _ColorPreset('Slate Navy', Color(0xFF355070)),
    _ColorPreset('Royal Plum', Color(0xFF5B4B8A)),
    _ColorPreset('Burgundy', Color(0xFF8C3B4A)),
    _ColorPreset('Terracotta', Color(0xFFB55D35)),
    _ColorPreset('Espresso', Color(0xFF6B5B45)),
    _ColorPreset('Midnight', Color(0xFF1C2B2D)),
  ];

  @override
  void initState() {
    super.initState();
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

  Future<void> _loadPaymentSettings() async {
    try {
      final savedPayments = await _prefsService.getSelectedPaymentMethods();
      final savedIdentifiers = await _prefsService.getAllPaymentIdentifiers();
      final savedName = await _prefsService.getDisplayName();
      if (savedName != null) {
        _displayNameController.text = savedName;
      }
      final autoAdd = await _prefsService.getAutoAddSelf();
      final showBillTotalsInUSD = await _prefsService.getShowBillTotalsInUSD();
      final savedAccentColor = await _prefsService.getAccentColor();

      if (!mounted) return;
      setState(() {
        _selectedPayments = savedPayments;
        _paymentIdentifiers = savedIdentifiers;
        _autoAddSelf = autoAdd;
        _showBillTotalsInUSD = showBillTotalsInUSD;
        if (savedAccentColor != null) {
          _selectedAccentColor = Color(savedAccentColor);
          final isPreset = _colorPresets.any(
            (p) => p.color.toARGB32() == savedAccentColor,
          );
          if (!isPreset) {
            _customHexColor = Color(savedAccentColor);
          }
        }
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Something went wrong loading settings'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  Future<void> _savePaymentSettings() async {
    await _prefsService.saveAllPaymentSettings(
      selectedMethods: _selectedPayments,
      identifiers: _paymentIdentifiers,
    );
    if (mounted) HapticFeedback.selectionClick();
  }

  Future<void> _saveDisplayName() async {
    await _prefsService.saveDisplayName(_displayNameController.text.trim());
  }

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

  Future<void> _openAppStore() async {
    try {
      await launchUrl(Uri.parse('https://apps.apple.com/app/id6746379502'));
    } catch (_) {
      if (!mounted) return;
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

  Future<void> _shareApp() async {
    const appStoreLink = 'https://apps.apple.com/app/id6746379502';
    SharePlus.instance.share(
      ShareParams(
        text:
            'Check out Billington, the easiest way to split bills with friends! $appStoreLink',
        subject: 'Try Billington!',
      ),
    );
  }

  Future<void> _onAccentColorTapped(Color color) async {
    HapticFeedback.selectionClick();
    if (color.toARGB32() == AppTheme.defaultPrimary.toARGB32()) {
      await _prefsService.resetAccentColor();
    } else {
      await _prefsService.setAccentColor(color.toARGB32());
    }
    AppTheme.setPrimaryColor(color);
    if (!mounted) return;
    setState(() => _selectedAccentColor = color);
  }

  void _showHexColorPicker() {
    showColorPickerSheet(
      context: context,
      initialColor: _customHexColor ?? _selectedAccentColor,
      onColorSelected: (color) {
        setState(() => _customHexColor = color);
        _onAccentColorTapped(color);
      },
    );
  }

  String _activeColorLabel() {
    for (final preset in _colorPresets) {
      if (preset.color.toARGB32() == _selectedAccentColor.toARGB32()) {
        return preset.name;
      }
    }
    final hex = _selectedAccentColor
        .toARGB32()
        .toRadixString(16)
        .substring(2)
        .toUpperCase();
    return 'Custom #$hex';
  }

  Widget _eyebrow(BuildContext context, String label) {
    return Text(
      label,
      style: billingonMono(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        letterSpacing: 1.1,
        color: BillingtonPalette.mutedInk(context),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;
    final onPrimary = colorScheme.onPrimary;
    final mutedOnCard = BillingtonPalette.mutedInk(context);
    final readableAccent =
        isDark && _selectedAccentColor.computeLuminance() < 0.12
            ? const Color(0xFF80CBC4)
            : _selectedAccentColor;
    final isDefaultColor =
        _selectedAccentColor.toARGB32() == AppTheme.defaultPrimary.toARGB32();
    final isCustomActive =
        _customHexColor != null &&
        _selectedAccentColor.toARGB32() == _customHexColor!.toARGB32() &&
        !_colorPresets.any(
          (p) => p.color.toARGB32() == _selectedAccentColor.toARGB32(),
        );

    return Scaffold(
      backgroundColor: colorScheme.primary,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        iconTheme: IconThemeData(color: onPrimary),
        title: Text(
          'Settings',
          style: TextStyle(
            color: onPrimary,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child:
            _isLoading
                ? Center(child: CircularProgressIndicator(color: onPrimary))
                : SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // Compact brand header
                      Column(
                        children: [
                          Image.asset(
                            'assets/images/billy.png',
                            width: 60,
                            height: 60,
                            filterQuality: FilterQuality.none,
                          ),
                          const SizedBox(height: 10),
                          Image.asset(
                            'assets/images/billington.png',
                            width: 152,
                            filterQuality: FilterQuality.none,
                          ),
                          const SizedBox(height: 8),
                          Text(
                            'Made by friends tired of splitting checks in spreadsheets.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: onPrimary.withValues(alpha: 0.85),
                              fontSize: 13.5,
                              height: 1.35,
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 22),

                      // Profile & Preferences
                      PixelCard(
                        padding: const EdgeInsets.all(16),
                        shadowColor: BillingtonPalette.shadow(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _eyebrow(context, 'PROFILE'),
                            const SizedBox(height: 10),
                            Text(
                              'Your Name',
                              style: TextStyle(
                                color: colorScheme.onSurface,
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              'Used when creating or joining shared tabs.',
                              style: TextStyle(
                                color: mutedOnCard,
                                fontSize: 13,
                              ),
                            ),
                            const SizedBox(height: 10),
                            TextField(
                              controller: _displayNameController,
                              textCapitalization: TextCapitalization.words,
                              decoration: InputDecoration(
                                hintText: 'Alice',
                                filled: true,
                                fillColor:
                                    isDark
                                        ? const Color(0xFF0F1618)
                                        : const Color(0xFFF1F5F4),
                                prefixIcon: Icon(
                                  Icons.person_outline,
                                  color: readableAccent,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: BillingtonPalette.border(
                                      context,
                                    ).withValues(alpha: 0.35),
                                  ),
                                ),
                                enabledBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: BillingtonPalette.border(
                                      context,
                                    ).withValues(alpha: 0.35),
                                  ),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: BorderSide(
                                    color: readableAccent,
                                    width: 2,
                                  ),
                                ),
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 12,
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
                            const SizedBox(height: 14),
                            const ReceiptRule(),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Auto-add me to bills',
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'Automatically add yourself as a participant',
                                style: TextStyle(
                                  color: mutedOnCard,
                                  fontSize: 12.5,
                                ),
                              ),
                              value: _autoAddSelf,
                              onChanged: (value) {
                                setState(() => _autoAddSelf = value);
                                _prefsService.setAutoAddSelf(value);
                                HapticFeedback.selectionClick();
                              },
                            ),
                            const ReceiptRule(),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                'Show bill totals in USD',
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'Receipts stay in their original currency. Trips keep their own setting.',
                                style: TextStyle(
                                  color: mutedOnCard,
                                  fontSize: 12.5,
                                ),
                              ),
                              value: _showBillTotalsInUSD,
                              onChanged: (value) async {
                                setState(() => _showBillTotalsInUSD = value);
                                await _prefsService.setShowBillTotalsInUSD(
                                  value,
                                );
                                HapticFeedback.selectionClick();
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Payment Options
                      PixelCard(
                        padding: const EdgeInsets.all(16),
                        shadowColor: BillingtonPalette.shadow(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _eyebrow(context, 'PAYMENT OPTIONS'),
                            const SizedBox(height: 8),
                            if (_selectedPayments.isEmpty) ...[
                              Text(
                                'Add Venmo, Zelle, or other handles so friends can pay you back.',
                                style: TextStyle(
                                  color: mutedOnCard,
                                  fontSize: 13,
                                ),
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton(
                                  onPressed: _showPaymentSelection,
                                  style: ElevatedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(48),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text('Add Payment Methods'),
                                ),
                              ),
                            ] else ...[
                              ListView.separated(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _selectedPayments.length,
                                separatorBuilder:
                                    (_, _) => const ReceiptRule(),
                                itemBuilder: (context, index) {
                                  final method = _selectedPayments[index];
                                  final rawId = _paymentIdentifiers[method];
                                  final identifier =
                                      (rawId == null || rawId.isEmpty)
                                          ? 'Not set'
                                          : rawId;
                                  return PaymentMethodItem(
                                    methodName: method,
                                    identifier: identifier,
                                    onEdit: _showPaymentSelection,
                                    onTap: _showPaymentSelection,
                                    onDelete: () {
                                      if (!mounted) return;
                                      setState(() {
                                        _selectedPayments.remove(method);
                                        _paymentIdentifiers.remove(method);
                                      });
                                      _savePaymentSettings();
                                    },
                                  );
                                },
                              ),
                              const SizedBox(height: 12),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton(
                                  onPressed: _showPaymentSelection,
                                  style: OutlinedButton.styleFrom(
                                    minimumSize: const Size.fromHeight(46),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                  ),
                                  child: const Text('Edit Payment Methods'),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // App Color
                      PixelCard(
                        padding: const EdgeInsets.all(16),
                        shadowColor: BillingtonPalette.shadow(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                _eyebrow(context, 'APP COLOR'),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: PixelBadge(
                                    label: _activeColorLabel(),
                                    monospace: true,
                                  ),
                                ),
                                const Spacer(),
                                if (!isDefaultColor)
                                  TextButton(
                                    onPressed: () {
                                      setState(() => _customHexColor = null);
                                      _onAccentColorTapped(
                                        AppTheme.defaultPrimary,
                                      );
                                    },
                                    style: TextButton.styleFrom(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      minimumSize: Size.zero,
                                      tapTargetSize:
                                          MaterialTapTargetSize.shrinkWrap,
                                    ),
                                    child: const Text(
                                      'Reset',
                                      style: TextStyle(fontSize: 12.5),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            LayoutBuilder(
                              builder: (context, constraints) {
                                const columns = 5;
                                const spacing = 10.0;
                                final tileSize =
                                    (constraints.maxWidth -
                                        spacing * (columns - 1)) /
                                    columns;
                                final borderCol = BillingtonPalette.border(
                                  context,
                                );

                                return Wrap(
                                  spacing: spacing,
                                  runSpacing: spacing,
                                  children: [
                                    for (final preset in _colorPresets)
                                      _buildColorTile(
                                        size: tileSize,
                                        color: preset.color,
                                        label: preset.name,
                                        borderColor: borderCol,
                                        isSelected:
                                            _selectedAccentColor.toARGB32() ==
                                                preset.color.toARGB32() &&
                                            !isCustomActive,
                                        onTap: () {
                                          setState(
                                            () => _customHexColor = null,
                                          );
                                          _onAccentColorTapped(preset.color);
                                        },
                                      ),
                                    Semantics(
                                      button: true,
                                      label: 'Custom color',
                                      child: GestureDetector(
                                        onTap: _showHexColorPicker,
                                        child: Container(
                                          width: tileSize,
                                          height: tileSize,
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              8,
                                            ),
                                            color:
                                                isCustomActive
                                                    ? _customHexColor
                                                    : null,
                                            gradient:
                                                isCustomActive
                                                    ? null
                                                    : const LinearGradient(
                                                      begin: Alignment.topLeft,
                                                      end:
                                                          Alignment.bottomRight,
                                                      colors: [
                                                        Color(0xFF328983),
                                                        Color(0xFFEAB949),
                                                        Color(0xFF8C3B4A),
                                                      ],
                                                    ),
                                            border: Border.all(
                                              color: borderCol,
                                              width: isCustomActive ? 2.5 : 1.5,
                                            ),
                                            boxShadow:
                                                isCustomActive
                                                    ? [
                                                      BoxShadow(
                                                        color: borderCol,
                                                        offset: const Offset(
                                                          2,
                                                          2,
                                                        ),
                                                        blurRadius: 0,
                                                      ),
                                                    ]
                                                    : null,
                                          ),
                                          child: Icon(
                                            isCustomActive
                                                ? Icons.check_rounded
                                                : Icons.tune_rounded,
                                            color: Colors.white,
                                            size: tileSize * 0.44,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                );
                              },
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 16),

                      // Privacy & Support
                      PixelCard(
                        padding: const EdgeInsets.all(16),
                        shadowColor: BillingtonPalette.shadow(context),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _eyebrow(context, 'PRIVACY & SUPPORT'),
                            const SizedBox(height: 4),
                            Theme(
                              data: theme.copyWith(
                                dividerColor: Colors.transparent,
                              ),
                              child: ExpansionTile(
                                tilePadding: EdgeInsets.zero,
                                childrenPadding: const EdgeInsets.only(
                                  bottom: 10,
                                ),
                                leading: Icon(
                                  Icons.shield_outlined,
                                  color: readableAccent,
                                ),
                                title: Text(
                                  'Privacy & Data',
                                  style: TextStyle(
                                    color: colorScheme.onSurface,
                                    fontSize: 15.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                iconColor: colorScheme.onSurface,
                                collapsedIconColor: mutedOnCard,
                                children: [
                                  Text(
                                    'Billington has no accounts. Shared bills and trips auto-expire 60 days after last activity, or can be deleted immediately with one tap. Receipt photos are never stored on servers; offline queued photos delete from this device right after parsing.',
                                    style: TextStyle(
                                      color: mutedOnCard,
                                      fontSize: 13.5,
                                      height: 1.45,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Align(
                                    alignment: Alignment.centerLeft,
                                    child: TextButton(
                                      onPressed:
                                          () => launchUrl(
                                            Uri.parse(
                                              'https://billingtonapp.vercel.app/privacy',
                                            ),
                                            mode:
                                                LaunchMode.externalApplication,
                                          ),
                                      style: TextButton.styleFrom(
                                        foregroundColor: readableAccent,
                                        padding: const EdgeInsets.symmetric(
                                          vertical: 6,
                                        ),
                                      ),
                                      child: const Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            'Read the full privacy policy',
                                            style: TextStyle(
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                          SizedBox(width: 6),
                                          Icon(
                                            Icons.arrow_forward_rounded,
                                            size: 16,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const ReceiptRule(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.email_outlined,
                                color: readableAccent,
                              ),
                              title: Text(
                                'Contact Us',
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: mutedOnCard,
                              ),
                              onTap: () {
                                final currentContext = context;
                                final emailUri = Uri(
                                  scheme: 'mailto',
                                  path: 'checkmateapp@duck.com',
                                );
                                canLaunchUrl(emailUri).then((canLaunch) {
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
                                            duration: Duration(seconds: 2),
                                          ),
                                        );
                                      }
                                    });
                                  }
                                });
                              },
                            ),
                            const ReceiptRule(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.star_border_rounded,
                                color: readableAccent,
                              ),
                              title: Text(
                                'Rate Us on App Store',
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'Love Billington? Let us know!',
                                style: TextStyle(
                                  color: mutedOnCard,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: mutedOnCard,
                              ),
                              onTap: _openAppStore,
                            ),
                            const ReceiptRule(),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(
                                Icons.ios_share,
                                color: readableAccent,
                              ),
                              title: Text(
                                'Share with Friends',
                                style: TextStyle(
                                  color: colorScheme.onSurface,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              subtitle: Text(
                                'Spread the word!',
                                style: TextStyle(
                                  color: mutedOnCard,
                                  fontSize: 12.5,
                                ),
                              ),
                              trailing: Icon(
                                Icons.chevron_right_rounded,
                                color: mutedOnCard,
                              ),
                              onTap: _shareApp,
                            ),
                          ],
                        ),
                      ),

                      const SizedBox(height: 24),

                      Center(
                        child: Text(
                          'Version 2.2.5',
                          style: billingonMono(
                            fontSize: 12.5,
                            color: onPrimary.withValues(alpha: 0.8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
      ),
    );
  }

  Widget _buildColorTile({
    required double size,
    required Color color,
    required String label,
    required Color borderColor,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    final checkColor =
        ThemeData.estimateBrightnessForColor(color) == Brightness.dark
            ? Colors.white
            : const Color(0xFF152224);

    return Semantics(
      button: true,
      selected: isSelected,
      label: label,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(
              color: isSelected ? borderColor : borderColor.withValues(alpha: 0.5),
              width: isSelected ? 2.5 : 1.5,
            ),
            boxShadow:
                isSelected
                    ? [
                      BoxShadow(
                        color: borderColor,
                        offset: const Offset(2, 2),
                        blurRadius: 0,
                      ),
                    ]
                    : null,
          ),
          child:
              isSelected
                  ? Icon(
                    Icons.check_rounded,
                    color: checkColor,
                    size: size * 0.48,
                  )
                  : null,
        ),
      ),
    );
  }
}
