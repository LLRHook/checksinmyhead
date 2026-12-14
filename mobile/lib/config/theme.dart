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

class AppSpacing {
  static const double small = 8.0;
  static const double medium = 16.0;
  static const double large = 24.0;
}

/// Defines the app's theme configuration for both light and dark modes
class AppTheme {
  // Default color palette
  static const Color defaultPrimary = Color(0xFF328983);
  static const Color _secondaryColor = Color(0xFFD9B38C);
  static const Color _accentColor = Color(0xFF4C5B6B);
  static const Color _errorColor = Color(0xFFDC4C4C);

  // Brand colors matching web viewer
  static const Color accentWarm = Color(0xFFD4A843);

  /// Notifier for the current primary color — listeners rebuild when it changes
  static final ValueNotifier<Color> primaryColorNotifier = ValueNotifier<Color>(
    defaultPrimary,
  );

  /// Current primary color (reads from the notifier so all theme builders stay in sync)
  static Color get _primaryColor => primaryColorNotifier.value;

  static void setPrimaryColor(Color color) {
    primaryColorNotifier.value = color;
  }

  /// Readable ink for an opaque, already composited surface.
  /// Keeps a preferred accent when it meets normal-text contrast; otherwise
  /// chooses the higher-contrast black or white. Does not change ThemeData.
  static Color foregroundOn(Color background, {Color? preferred}) {
    assert(background.a == 1, 'Composite the effective surface first.');
    final luminance = background.computeLuminance();
    if (preferred != null) {
      final ink = Color.alphaBlend(preferred, background).computeLuminance();
      final ratio =
          ink > luminance
              ? (ink + 0.05) / (luminance + 0.05)
              : (luminance + 0.05) / (ink + 0.05);
      if (ratio >= 4.5) return preferred;
    }
    return (luminance + 0.05) / 0.05 >= 1.05 / (luminance + 0.05)
        ? Colors.black
        : Colors.white;
  }

  static ThemeData get lightTheme => _buildLightTheme();

  static ThemeData get darkTheme => _buildDarkTheme();

  static ThemeData _buildLightTheme() {
    return ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.light(
        primary: _primaryColor,
        primaryContainer: Color(0xFFE3EAF0),
        onPrimaryContainer: _primaryColor,
        secondary: _secondaryColor,
        secondaryContainer: Color(0xFFFFF5ED),
        onSecondaryContainer: _secondaryColor.withAlpha(217),
        tertiary: _accentColor,
        tertiaryContainer: Color(0xFFE6EAF1),
        onTertiaryContainer: _accentColor.withAlpha(217),
        error: _errorColor,
        surface: Color(0xFFFFFFFF),
        onSurface: Color(0xFF2C2C2C),
        surfaceContainerHighest: Color(0xFFF1F3F5),
        onSurfaceVariant: Color(0xFF6B6B6B),
        outline: Color(0xFFBDBDBD),
      ),
      textTheme: _textTheme(null),
      cardTheme: CardThemeData(
        elevation: 2,
        shadowColor: const Color(0x26000000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
      ),
      inputDecorationTheme: _inputTheme(
        fillColor: const Color(0xFFF7F7F7),
        suffixIconColor: const Color(0xFF9E9E9E),
        labelStyle: const TextStyle(color: Color(0xFF757575)),
      ),
      elevatedButtonTheme: _elevatedButtonTheme,
      outlinedButtonTheme: _outlinedButtonTheme,
      textButtonTheme: _textButtonTheme,
      dialogTheme: _dialogTheme(Colors.white, Color(0xFF1A1A1A)),
      bottomSheetTheme: _bottomSheetTheme(Colors.white),
    );
  }

  static ThemeData _buildDarkTheme() {
    return ThemeData(
      useMaterial3: true,
      brightness: Brightness.dark,
      colorScheme: ColorScheme.dark(
        primary: _primaryColor.withAlpha(
          255,
        ), // Make sure primary is fully opaque
        primaryContainer: Color(0xFF4C5E6A),
        onPrimaryContainer: Color(0xFFFFFFFF),
        secondary: _secondaryColor,
        secondaryContainer: Color(0xFFB48A63),
        onSecondaryContainer: Color(0xFFFFFFFF),
        tertiary: _accentColor,
        tertiaryContainer: Color(0xFF3B4B59),
        onTertiaryContainer: Color(0xFFFFFFFF),
        error: _errorColor,
        surface: Color(0xFF0A0A0A),
        onSurface: Color(0xFFFFFFFF),
        surfaceContainerHighest: Color(0xFF1A1A1A),
        onSurfaceVariant: Color(0xFFB0B0B0),
        outline: Color(0xFF5E5E5E), // Darker outline for dark mode
      ),
      textTheme: _textTheme(Colors.white),
      cardTheme: CardThemeData(
        elevation: 2,
        shadowColor: const Color(0x3D000000),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        clipBehavior: Clip.antiAlias,
        color: Color(0xFF161616), // Matches web viewer card color
      ),
      inputDecorationTheme: _inputTheme(
        fillColor: Color(0xFF161616),
        suffixIconColor: Colors.grey.shade400,
        labelStyle: TextStyle(color: Colors.grey.shade400),
        hintStyle: TextStyle(color: Colors.grey.shade500),
      ),
      elevatedButtonTheme: _elevatedButtonTheme,
      outlinedButtonTheme: _outlinedButtonTheme,
      textButtonTheme: _textButtonTheme,
      dialogTheme: _dialogTheme(Color(0xFF161616), Colors.white),
      bottomSheetTheme: _bottomSheetTheme(Color(0xFF161616)),
    );
  }

  static TextTheme _textTheme(Color? color) {
    return TextTheme(
      displayLarge: TextStyle(
        fontSize: 36,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.5,
        color: color,
      ),
      displayMedium: TextStyle(
        fontSize: 30,
        fontWeight: FontWeight.bold,
        letterSpacing: -0.25,
        color: color,
      ),
      displaySmall: TextStyle(
        fontSize: 24,
        fontWeight: FontWeight.bold,
        color: color,
      ),
      headlineMedium: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        color: color,
      ),
      titleLarge: TextStyle(
        fontSize: 18,
        fontWeight: FontWeight.w600,
        letterSpacing: 0.15,
        color: color,
      ),
      bodyLarge: TextStyle(
        fontSize: 16,
        letterSpacing: 0.15,
        height: 1.5,
        color: color,
      ),
      bodyMedium: TextStyle(
        fontSize: 14,
        letterSpacing: 0.25,
        height: 1.5,
        color: color,
      ),
      labelLarge: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        letterSpacing: 0.1,
        color: color,
      ),
    );
  }

  static InputDecorationTheme _inputTheme({
    required Color fillColor,
    required Color suffixIconColor,
    required TextStyle labelStyle,
    TextStyle? hintStyle,
  }) {
    return InputDecorationTheme(
      filled: true,
      fillColor: fillColor,
      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _primaryColor, width: 2),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(16),
        borderSide: BorderSide(color: _errorColor, width: 2),
      ),
      prefixIconColor: _primaryColor,
      suffixIconColor: suffixIconColor,
      labelStyle: labelStyle,
      floatingLabelStyle: TextStyle(color: _primaryColor),
      errorStyle: TextStyle(color: _errorColor, fontSize: 12),
      hintStyle: hintStyle,
    );
  }

  static ElevatedButtonThemeData get _elevatedButtonTheme {
    return ElevatedButtonThemeData(
      style: ElevatedButton.styleFrom(
        backgroundColor: _primaryColor,
        foregroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
        elevation: 0,
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  static OutlinedButtonThemeData get _outlinedButtonTheme {
    return OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: _primaryColor,
        side: BorderSide(color: _primaryColor),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 14),
        textStyle: const TextStyle(
          fontSize: 16,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.5,
        ),
      ),
    );
  }

  static TextButtonThemeData get _textButtonTheme {
    return TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: _primaryColor,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.25,
        ),
      ),
    );
  }

  static DialogThemeData _dialogTheme(Color background, Color text) {
    return DialogThemeData(
      backgroundColor: background,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      titleTextStyle: TextStyle(
        color: text,
        fontSize: 18,
        fontWeight: FontWeight.w600,
      ),
      contentTextStyle: TextStyle(
        color: text.withValues(alpha: 0.9),
        fontSize: 14,
      ),
    );
  }

  static BottomSheetThemeData _bottomSheetTheme(Color background) {
    return BottomSheetThemeData(
      backgroundColor: background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
    );
  }
}
