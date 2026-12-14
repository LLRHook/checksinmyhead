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

import 'package:checks_frontend/screens/quick_split/bill_entry/models/bill_data.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class BillSummarySection extends StatelessWidget {
  const BillSummarySection({super.key});

  @override
  Widget build(BuildContext context) {
    final billData = Provider.of<BillData>(context);
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;

    final borderColor =
        isDark
            ? colorScheme.outline.withValues(alpha: .3)
            : Colors.grey.shade200;

    return Card(
      elevation: 0,
      color: isDark ? colorScheme.surfaceContainerHighest : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: borderColor, width: 1),
      ),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.summarize, color: colorScheme.primary, size: 18),
                const SizedBox(width: 8),
                Text(
                  'BILL SUMMARY',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            _buildBreakdownRow(
              context,
              'Subtotal',
              billData.subtotal,
              currencyCode: billData.currencyCode,
            ),
            const SizedBox(height: 8),
            _buildBreakdownRow(
              context,
              'Tax',
              billData.tax,
              currencyCode: billData.currencyCode,
            ),

            if (billData.tipAmount > 0) ...[
              const SizedBox(height: 8),
              _buildBreakdownRow(
                context,
                _getTipLabel(billData),
                billData.tipAmount,
                currencyCode: billData.currencyCode,
                showPercentage: !billData.useCustomTipAmount,
                tipPercentage: billData.tipPercentage,
              ),
            ],

            const SizedBox(height: 12),
            Divider(
              height: 1,
              color: colorScheme.outline.withValues(alpha: 0.3),
            ),
            const SizedBox(height: 12),
            _buildBreakdownRow(
              context,
              'Total',
              billData.total,
              currencyCode: billData.currencyCode,
              isBold: true,
              fontSize: 16,
              textColor: colorScheme.primary,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBreakdownRow(
    BuildContext context,
    String label,
    double value, {
    required String currencyCode,
    bool isBold = false,
    double? fontSize,
    Color? textColor,
    bool showPercentage = false,
    double? tipPercentage,
  }) {
    final colorScheme = Theme.of(context).colorScheme;
    final defaultTextColor = colorScheme.onSurface;

    return Semantics(
      label:
          '$label: ${CurrencyFormatter.formatCurrency(value, currencyCode: currencyCode)}${showPercentage && tipPercentage != null ? ', ${tipPercentage.toInt()} percent' : ''}',
      child: Row(
        children: [
          ExcludeSemantics(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                fontSize: fontSize,
                color: textColor ?? defaultTextColor,
              ),
            ),
          ),

          const Spacer(),

          ExcludeSemantics(
            child: Text(
              '${CurrencyFormatter.formatCurrency(value, currencyCode: currencyCode)}${showPercentage && tipPercentage != null ? ' (${tipPercentage.toInt()}%)' : ''}',
              style: TextStyle(
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                fontSize: fontSize,
                color: textColor ?? defaultTextColor,
              ),
              textAlign: TextAlign.right,
            ),
          ),
        ],
      ),
    );
  }

  String _getTipLabel(BillData billData) {
    if (billData.useCustomTipAmount) {
      return 'Tip (Custom)';
    } else {
      return 'Tip';
    }
  }
}
