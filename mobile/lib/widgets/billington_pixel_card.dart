// Billington: Privacy-first receipt spliting
//     Copyright (C) 2025  Kruski Ko.
//     Email us: checkmateapp@duck.com
//
//     This program is free software: you can redistribute it and/or modify
//     it under the terms of the GNU General Public License as published by
//     the Free Software Foundation, either version 3 of the License, or
//     (at your option) any later version.
//
//     This program is distributed in the hope that it will be useful,
//     but WITHOUT ANY WARRANTY; without even the implied warranty of
//     MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//     GNU General Public License for more details.
//
//     You should have received a copy of the GNU General Public License
//     along with this program.  If not, see <https://www.gnu.org/licenses/>.

import 'package:flutter/material.dart';

/// Restrained 8-bit Billington visual tokens shared across mobile screens.
class BillingtonPalette {
  static const Color paperLight = Color(0xFFFFFDF9);
  static const Color paperDark = Color(0xFF141A1C);
  static const Color borderLight = Color(0xFF1E2D30);
  static const Color borderDark = Color(0xFF3A4E52);
  static const Color inkMutedLight = Color(0xFF566366);
  static const Color inkMutedDark = Color(0xFF9AA8AB);
  static const Color amberLight = Color(0xFFFFF4D6);
  static const Color amberDark = Color(0xFF2D2512);
  static const Color amberBorder = Color(0xFFB57C16);

  static Color cardSurface(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? paperDark
        : paperLight;
  }

  static Color border(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? borderDark
        : borderLight;
  }

  static Color shadow(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? const Color(0xFF06090A)
        : borderLight;
  }

  static Color mutedInk(BuildContext context) {
    return Theme.of(context).brightness == Brightness.dark
        ? inkMutedDark
        : inkMutedLight;
  }
}

/// Tabular monospace style helper for crisp, aligned receipt numbers.
TextStyle billingonMono({
  double? fontSize,
  FontWeight fontWeight = FontWeight.w600,
  Color? color,
  double? letterSpacing,
}) {
  return TextStyle(
    fontFamily: 'Menlo',
    fontFamilyFallback: const ['Courier', 'monospace'],
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    letterSpacing: letterSpacing,
    fontFeatures: const [FontFeature.tabularFigures()],
  );
}

/// Receipt-paper card with crisp 1.5px border and subtle 2px hard pixel shadow.
class PixelCard extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final Color? borderColor;
  final Color? shadowColor;
  final double borderRadius;
  final VoidCallback? onTap;

  const PixelCard({
    super.key,
    required this.child,
    this.padding,
    this.margin,
    this.color,
    this.borderColor,
    this.shadowColor,
    this.borderRadius = 12,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedBorder = borderColor ?? BillingtonPalette.border(context);
    final resolvedColor = color ?? BillingtonPalette.cardSurface(context);
    final resolvedShadow = shadowColor ?? BillingtonPalette.shadow(context);

    final decoration = BoxDecoration(
      color: resolvedColor,
      borderRadius: BorderRadius.circular(borderRadius),
      border: Border.all(color: resolvedBorder, width: 1.5),
      boxShadow: [
        BoxShadow(
          color: resolvedShadow,
          offset: const Offset(2, 2),
          blurRadius: 0,
        ),
      ],
    );

    final content =
        padding != null ? Padding(padding: padding!, child: child) : child;

    return Container(
      margin: margin,
      decoration: decoration,
      child:
          onTap != null
              ? Material(
                color: Colors.transparent,
                borderRadius: BorderRadius.circular(borderRadius),
                child: InkWell(
                  borderRadius: BorderRadius.circular(borderRadius),
                  onTap: onTap,
                  child: content,
                ),
              )
              : ClipRRect(
                borderRadius: BorderRadius.circular(borderRadius - 1),
                child: content,
              ),
    );
  }
}

/// Dashed horizontal divider echoing a printed paper receipt tear line.
class ReceiptRule extends StatelessWidget {
  final Color? color;
  final double height;
  final double dashWidth;
  final double dashGap;

  const ReceiptRule({
    super.key,
    this.color,
    this.height = 1,
    this.dashWidth = 5,
    this.dashGap = 4,
  });

  @override
  Widget build(BuildContext context) {
    final resolvedColor =
        color ?? BillingtonPalette.border(context).withValues(alpha: 0.28);

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth;
        if (!totalWidth.isFinite || totalWidth <= 0) {
          return Divider(height: height, color: resolvedColor);
        }
        final count = (totalWidth / (dashWidth + dashGap)).floor();
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: List.generate(
            count.clamp(1, 200),
            (_) => Container(width: dashWidth, height: height, color: resolvedColor),
          ),
        );
      },
    );
  }
}

/// Crisp 1px-bordered badge pill for currency, split count, or status tags.
class PixelBadge extends StatelessWidget {
  final String label;
  final Color? backgroundColor;
  final Color? foregroundColor;
  final Color? borderColor;
  final bool monospace;
  final EdgeInsetsGeometry padding;

  const PixelBadge({
    super.key,
    required this.label,
    this.backgroundColor,
    this.foregroundColor,
    this.borderColor,
    this.monospace = false,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final fg =
        foregroundColor ??
        (isDark ? Colors.white : BillingtonPalette.borderLight);
    final bg =
        backgroundColor ??
        (isDark ? const Color(0xFF1F2A2D) : const Color(0xFFF0F4F3));
    final border =
        borderColor ?? BillingtonPalette.border(context).withValues(alpha: 0.45);

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: border, width: 1),
      ),
      child: Text(
        label,
        style:
            monospace
                ? billingonMono(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                )
                : TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  color: fg,
                ),
      ),
    );
  }
}
