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

class ColorUtils {
  static const Color slateGray = Color(0xFF64748B);

  /// Slate gray for two or more people, so a shared item never reads as one
  /// person's.
  static Color getDominantColor(List<Person> assignedPeople) {
    return assignedPeople.length == 1 ? assignedPeople.first.color : slateGray;
  }

  static Color getLightenedColor(Color color, double factor) {
    return Color.fromARGB(
      (color.a * 255.0).round(),
      ((color.r * 255.0) + (255 - (color.r * 255.0)) * factor).round(),
      ((color.g * 255.0) + (255 - (color.g * 255.0)) * factor).round(),
      ((color.b * 255.0) + (255 - (color.b * 255.0)) * factor).round(),
    );
  }

  static Color getDarkenedColor(Color color, double factor) {
    return Color.fromARGB(
      (color.a * 255.0).round() & 0xff,
      (((color.r * 255.0).round() & 0xff) * (1 - factor)).round(),
      (((color.g * 255.0).round() & 0xff) * (1 - factor)).round(),
      (((color.b * 255.0).round() & 0xff) * (1 - factor)).round(),
    );
  }

  static bool isColorTooLight(Color color) {
    return (0.299 * ((color.r * 255.0).round() & 0xff) +
                0.587 * ((color.g * 255.0).round() & 0xff) +
                0.114 * ((color.b * 255.0).round() & 0xff)) /
            255 >
        0.7;
  }

  static Color getContrastiveTextColor(Color backgroundColor) {
    return isColorTooLight(backgroundColor) ? Colors.black : Colors.white;
  }

  static List<Color> getParticipantColors() {
    return [
      const Color(0xFFD81B60), // Pink
      const Color(0xFF00ACC1), // Cyan
      const Color(0xFFFFB300), // Amber
      const Color(0xFF5E35B1), // Deep Purple
      const Color(0xFF43A047), // Green
      const Color(0xFFE64A19), // Deep Orange
      const Color(0xFF1E88E5), // Blue
      const Color(0xFF8E24AA), // Purple
      const Color(0xFF00897B), // Teal
      const Color(0xFFD50000), // Red
      const Color(0xFFC0CA33), // Lime
      const Color(0xFF3949AB), // Indigo
      const Color(0xFF7CB342), // Light Green
      const Color(0xFF039BE5), // Light Blue
      const Color(0xFF6200EA), // Violet
      const Color(0xFFF4511E), // Deep Orange
    ];
  }

  static bool isPurplish(Color baseColor) {
    return ((baseColor.r * 255.0).round() & 0xff) >
            ((baseColor.g * 255.0).round() & 0xff) &&
        ((baseColor.b * 255.0).round() & 0xff) >
            ((baseColor.g * 255.0).round() & 0xff);
  }

  static Color adjustColorForDarkMode(Color color) {
    if (_luminance(color) < 0.4) {
      final HSLColor hslColor = HSLColor.fromColor(color);
      return hslColor
          .withLightness((hslColor.lightness + 0.2).clamp(0.0, 1.0))
          .toColor();
    }
    return color; // No adjustment needed
  }

  static double _luminance(Color color) {
    // Standard formula for relative luminance
    // Red contributes 30%, green 59%, blue 11% to perceived brightness
    return (0.299 * ((color.r * 255.0).round() & 0xff) +
            0.587 * ((color.g * 255.0).round() & 0xff) +
            0.114 * ((color.b * 255.0).round() & 0xff)) /
        255;
  }
}
