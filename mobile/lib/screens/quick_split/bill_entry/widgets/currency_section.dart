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
import 'package:checks_frontend/services/api_service.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

class CurrencySection extends StatelessWidget {
  const CurrencySection({super.key});

  static Future<void> show({
    required BuildContext context,
    required BillData billData,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      isScrollControlled: true,
      builder:
          (context) => ChangeNotifierProvider.value(
            value: billData,
            child: const SafeArea(child: CurrencySection()),
          ),
    );
  }

  Future<void> _loadQuote(BillData data, String currency) async {
    final normalized = currency.trim().toUpperCase();
    if (!RegExp(r'^[A-Z]{3}$').hasMatch(normalized)) return;
    data.selectCurrency(normalized);
    if (normalized == 'USD') return;
    data.setExchangeRateLoading();
    try {
      final quote = await ApiService().getExchangeRate(normalized);
      if (data.currencyCode == normalized) data.setExchangeRateQuote(quote);
    } on ApiException catch (error) {
      if (data.currencyCode == normalized) {
        data.setExchangeRateError(error.message);
      }
    }
  }

  Future<void> _promptCustomCurrency(BuildContext context, BillData data) async {
    final controller = TextEditingController();
    final entered = await showDialog<String>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Custom Currency Code'),
            content: TextField(
              controller: controller,
              autofocus: true,
              maxLength: 3,
              textCapitalization: TextCapitalization.characters,
              decoration: const InputDecoration(
                hintText: 'e.g. PEN, NZD, ZAR',
                labelText: 'ISO 4217 code',
              ),
              onSubmitted: (v) => Navigator.pop(dialogContext, v.trim()),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed:
                    () => Navigator.pop(dialogContext, controller.text.trim()),
                child: const Text('Use'),
              ),
            ],
          ),
    );
    if (entered != null && RegExp(r'^[A-Za-z]{3}$').hasMatch(entered)) {
      await _loadQuote(data, entered);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<BillData>(
      builder: (context, data, _) {
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 24, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Receipt currency',
                style: theme.textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                'The daily USD rate is frozen when this receipt is added.',
                style: theme.textTheme.bodySmall?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
              DropdownButtonFormField<String>(
                initialValue:
                    BillData.supportedCurrencies.containsKey(data.currencyCode)
                        ? data.currencyCode
                        : null,
                decoration: InputDecoration(
                  labelText:
                      BillData.supportedCurrencies.containsKey(data.currencyCode)
                          ? 'Currency'
                          : 'Currency (${data.currencyCode})',
                  border: const OutlineInputBorder(),
                ),
                items:
                    BillData.supportedCurrencies.entries
                        .map(
                          (entry) => DropdownMenuItem(
                            value: entry.key,
                            child: Text('${entry.key} — ${entry.value}'),
                          ),
                        )
                        .toList(),
                onChanged:
                    data.isLoadingExchangeRate
                        ? null
                        : (currency) {
                          if (currency != null) {
                            _loadQuote(data, currency);
                          }
                        },
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed:
                      data.isLoadingExchangeRate
                          ? null
                          : () => _promptCustomCurrency(context, data),
                  icon: const Icon(Icons.public, size: 16),
                  label: const Text('Other 3-letter code (160+ currencies)'),
                ),
              ),
              if (data.isLoadingExchangeRate) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(),
                const SizedBox(height: 8),
                const Text('Loading today’s USD rate…'),
              ] else if (data.exchangeRateError != null) ...[
                const SizedBox(height: 12),
                Text(
                  data.exchangeRateError!,
                  style: TextStyle(color: theme.colorScheme.error),
                ),
                TextButton.icon(
                  onPressed: () => _loadQuote(data, data.currencyCode),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry rate'),
                ),
              ] else if (data.currencyCode != 'USD' &&
                  data.hasUsableExchangeRate) ...[
                const SizedBox(height: 12),
                Text(
                  '1 ${data.currencyCode} = '
                  '${data.exchangeRateQuote.usdRate.toStringAsFixed(4)} USD '
                  '(${data.exchangeRateQuote.rateDate})',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.primary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (data.total > 0) ...[
                  const SizedBox(height: 4),
                  Text(
                    '${data.currencyCode} ${data.total.toStringAsFixed(2)} = '
                    '\$${data.usdTotal.toStringAsFixed(2)} USD',
                    style: theme.textTheme.bodySmall,
                  ),
                ],
              ],
            ],
          ),
        );
      },
    );
  }
}
