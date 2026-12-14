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
import 'package:flutter/services.dart';

class EmptyBillsState extends StatelessWidget {
  const EmptyBillsState({super.key});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final iconColor = colorScheme.primary;

    final titleColor = colorScheme.onSurface;

    final subtitleColor =
        isDark
            ? colorScheme.onSurface.withValues(
              alpha: 0.8,
            ) // More visible in dark mode
            : colorScheme.onSurface.withValues(alpha: 0.7);

    final buttonTextColor =
        isDark
            ? Colors.black.withValues(
              alpha: 0.9,
            ) // Dark text on bright button in dark mode
            : Colors.white; // White text on colored button in light mode

    final buttonShadowColor =
        isDark
            ? colorScheme.primary.withValues(
              alpha: 0.6,
            ) // More visible shadow in dark mode
            : colorScheme.primary.withValues(alpha: 0.4);

    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 32.0),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            SizedBox(
              width: 80,
              height: 80,
              child: Icon(Icons.receipt_long, size: 40, color: iconColor),
            ),
            const SizedBox(height: 24),

            Text(
              'No Bills Yet!',
              style: textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
                color: titleColor,
              ),
            ),
            const SizedBox(height: 16),

            Text(
              'Make your first bill to get started.',
              textAlign: TextAlign.center,
              style: textTheme.bodyLarge?.copyWith(color: subtitleColor),
            ),
            const SizedBox(height: 32),

            ElevatedButton.icon(
              onPressed: () {
                HapticFeedback.mediumImpact();

                // Navigate back to create a new bill
                // This assumes this screen was pushed on top of the bill creation screen
                Navigator.pop(context);
              },
              icon: const Icon(Icons.add),
              label: const Text('Create Your First Bill'),
              style: ElevatedButton.styleFrom(
                backgroundColor: colorScheme.primary,
                foregroundColor: buttonTextColor,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 16,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                elevation: 2,
                shadowColor: buttonShadowColor,
                textStyle: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  letterSpacing: 0.5, // Slight letter spacing for readability
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
