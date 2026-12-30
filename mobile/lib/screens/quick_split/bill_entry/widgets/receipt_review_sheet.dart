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

import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// A modal bottom sheet that displays parsed receipt data for user review.
///
/// Users can:
/// - Edit item names and prices
/// - Delete false-positive items
/// - Add missed items
/// - Edit subtotal, tax, and tip
/// - Apply the final result to BillData
class ReceiptReviewSheet extends StatefulWidget {
  final ParsedReceipt receipt;

  const ReceiptReviewSheet({super.key, required this.receipt});

  @override
  State<ReceiptReviewSheet> createState() => _ReceiptReviewSheetState();
}

class _ReceiptReviewSheetState extends State<ReceiptReviewSheet> {
  late List<_EditableItem> _items;
  late TextEditingController _subtotalController;
  late TextEditingController _taxController;
  late TextEditingController _serviceChargeController;
  late TextEditingController _tipController;
  late bool _taxIncluded;

  // For adding new items
  final _newNameController = TextEditingController();
  final _newPriceController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _taxIncluded = widget.receipt.taxIncluded;
    final decimals =
        CurrencyFormatter.isZeroDecimal(widget.receipt.currencyCode ?? 'USD')
            ? 0
            : 2;
    // Expand quantity > 1 items into individual line items so users see
    // exactly what will be added to the bill (no surprises after Apply).
    _items = [];
    for (final i in widget.receipt.items) {
      if (i.quantity > 1) {
        final perUnit =
            double.parse((i.price / i.quantity).toStringAsFixed(decimals));
        final lastUnit = double.parse(
            (i.price - perUnit * (i.quantity - 1)).toStringAsFixed(decimals));
        for (int q = 0; q < i.quantity - 1; q++) {
          _items.add(_EditableItem(
            nameController: TextEditingController(text: i.name),
            priceController: TextEditingController(
                text: perUnit.toStringAsFixed(decimals)),
          ));
        }
        _items.add(_EditableItem(
          nameController: TextEditingController(text: i.name),
          priceController: TextEditingController(
              text: lastUnit.toStringAsFixed(decimals)),
        ));
      } else {
        _items.add(_EditableItem(
          nameController: TextEditingController(text: i.name),
          priceController: TextEditingController(
              text: i.price.toStringAsFixed(decimals)),
        ));
      }
    }
    _subtotalController = TextEditingController(
      text: widget.receipt.subtotal?.toStringAsFixed(decimals) ?? '',
    );
    _taxController = TextEditingController(
      text: widget.receipt.tax?.toStringAsFixed(decimals) ?? '',
    );
    _serviceChargeController = TextEditingController(
      text:
          (widget.receipt.serviceCharge != null &&
                  widget.receipt.serviceCharge! > 0)
              ? widget.receipt.serviceCharge!.toStringAsFixed(decimals)
              : '',
    );
    _tipController = TextEditingController(
      text: widget.receipt.tip?.toStringAsFixed(decimals) ?? '',
    );
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.nameController.dispose();
      item.priceController.dispose();
    }
    _subtotalController.dispose();
    _taxController.dispose();
    _serviceChargeController.dispose();
    _tipController.dispose();
    _newNameController.dispose();
    _newPriceController.dispose();
    super.dispose();
  }

  String get _currencyPrefix {
    final symbol = widget.receipt.currencySymbol;
    if (symbol != null && symbol.isNotEmpty) return symbol;
    final code = widget.receipt.currencyCode;
    if (code != null && code.isNotEmpty && code != 'USD') return '$code ';
    return '\$';
  }

  double get _itemsSum {
    var totalCents = 0;
    for (final item in _items) {
      final price = double.tryParse(item.priceController.text.trim());
      if (price != null && price > 0) {
        totalCents += (price * 100).round();
      }
    }
    return totalCents / 100.0;
  }

  bool _subtotalMatchesSum(double sum) {
    final raw = _subtotalController.text.trim();
    if (raw.isEmpty) return true;
    final parsed = double.tryParse(raw);
    if (parsed == null) return false;
    return (parsed - sum).abs() <= 0.02;
  }

  void _syncSubtotalIfMatched(double previousSum) {
    if (!_subtotalMatchesSum(previousSum)) return;
    final nextSum = _itemsSum;
    _subtotalController.text = nextSum > 0 ? nextSum.toStringAsFixed(2) : '';
  }

  void _removeItem(int index) {
    final previousSum = _itemsSum;
    setState(() {
      _items[index].nameController.dispose();
      _items[index].priceController.dispose();
      _items.removeAt(index);
      _syncSubtotalIfMatched(previousSum);
    });
    HapticFeedback.mediumImpact();
  }

  void _addItem() {
    final name = _newNameController.text.trim();
    final price = double.tryParse(_newPriceController.text.trim());
    if (name.isEmpty || price == null || price <= 0) return;

    final previousSum = _itemsSum;
    setState(() {
      _items.add(_EditableItem(
        nameController: TextEditingController(text: name),
        priceController: TextEditingController(
            text: price.toStringAsFixed(2)),
      ));
      _syncSubtotalIfMatched(previousSum);
    });
    _newNameController.clear();
    _newPriceController.clear();
    HapticFeedback.mediumImpact();
  }

  void _apply() {
    final items = <ParsedItem>[];
    for (final item in _items) {
      final name = item.nameController.text.trim();
      final price = double.tryParse(item.priceController.text.trim());
      if (name.isNotEmpty && price != null && price > 0) {
        items.add(ParsedItem(
            name: name, price: price, quantity: 1));
      }
    }

    final subtotal = double.tryParse(_subtotalController.text.trim());
    final tax = double.tryParse(_taxController.text.trim());
    final serviceCharge = double.tryParse(_serviceChargeController.text.trim());
    final tip = double.tryParse(_tipController.text.trim());

    Navigator.pop(
      context,
      ParsedReceipt(
        vendor: widget.receipt.vendor,
        items: items,
        subtotal: subtotal,
        tax: (tax != null && tax > 0) ? tax : null,
        taxIncluded: _taxIncluded,
        serviceCharge:
            (serviceCharge != null && serviceCharge > 0) ? serviceCharge : null,
        tip: (tip != null && tip > 0) ? tip : null,
        total: null,
        currencyCode: widget.receipt.currencyCode,
        currencySymbol: widget.receipt.currencySymbol,
        currencyConfidence: widget.receipt.currencyConfidence,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final brightness = Theme.of(context).brightness;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    final bgColor = brightness == Brightness.dark
        ? colorScheme.surface
        : Colors.white;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Drag handle
            const SizedBox(height: 12),
            Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(height: 16),

            // Title
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withValues(alpha: .1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(
                      Icons.receipt_long,
                      color: colorScheme.primary,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Review Scanned Receipt',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.bold,
                      color: colorScheme.onSurface,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 4),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                'Tap to edit or remove items',
                style: TextStyle(
                  fontSize: 13,
                  color: colorScheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Scrollable content
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                children: [
                  // Items section
                  if (_items.isNotEmpty) ...[
                    _buildSectionLabel('Items (${_items.length})', colorScheme),
                    const SizedBox(height: 8),
                    ..._buildItemsList(colorScheme, brightness),
                    const SizedBox(height: 12),
                  ],

                  // Add item row
                  _buildAddItemRow(colorScheme, brightness),
                  const SizedBox(height: 20),

                  // Summary fields
                  _buildSectionLabel('Totals', colorScheme),
                  const SizedBox(height: 8),
                  _buildSummaryField('Subtotal', _subtotalController, colorScheme, brightness),
                  if (_items.isNotEmpty &&
                      ((double.tryParse(_subtotalController.text.trim()) ?? 0) -
                                  _itemsSum)
                              .abs() >
                          0.01)
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _subtotalController.text =
                                _itemsSum.toStringAsFixed(2);
                          });
                        },
                        icon: const Icon(Icons.sync, size: 16),
                        label: Text(
                          'Set subtotal to items ($_currencyPrefix${_itemsSum.toStringAsFixed(2)})',
                        ),
                      ),
                    ),
                  const SizedBox(height: 10),
                  _buildSummaryField('Tax', _taxController, colorScheme, brightness),
                  if (_taxIncluded ||
                      (double.tryParse(_taxController.text.trim()) ?? 0) > 0 ||
                      (widget.receipt.currencyCode ?? 'USD').toUpperCase() !=
                          'USD')
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      dense: true,
                      title: const Text('Tax already included in item prices'),
                      subtitle: const Text(
                        'Avoids adding VAT or sales tax twice',
                      ),
                      value: _taxIncluded,
                      onChanged: (value) => setState(() => _taxIncluded = value),
                    ),
                  const SizedBox(height: 6),
                  _buildSummaryField(
                    'Service',
                    _serviceChargeController,
                    colorScheme,
                    brightness,
                  ),
                  const SizedBox(height: 10),
                  _buildSummaryField('Tip', _tipController, colorScheme, brightness),
                  const SizedBox(height: 24),
                ],
              ),
            ),

            // Action buttons
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: FilledButton.icon(
                        onPressed: _items.isNotEmpty ? _apply : null,
                        icon: const Icon(Icons.check, size: 20),
                        label: const Text(
                          'Apply to Bill',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        style: FilledButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionLabel(String label, ColorScheme colorScheme) {
    return Text(
      label,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: colorScheme.onSurfaceVariant,
      ),
    );
  }

  List<Widget> _buildItemsList(ColorScheme colorScheme, Brightness brightness) {
    final itemBgColor = brightness == Brightness.dark
        ? colorScheme.surfaceContainerHighest
        : Colors.grey.shade50;

    return List.generate(_items.length, (index) {
      final item = _items[index];
      return Dismissible(
        key: ValueKey(item),
        direction: DismissDirection.endToStart,
        background: Container(
          alignment: Alignment.centerRight,
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.only(right: 16),
          decoration: BoxDecoration(
            color: colorScheme.error.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Icon(Icons.delete_outline, color: colorScheme.error),
        ),
        onDismissed: (_) => _removeItem(index),
        child: Container(
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: itemBgColor,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: colorScheme.outline.withValues(alpha: .15),
            ),
          ),
          child: Row(
            children: [
              // Item name
              Expanded(
                flex: 3,
                child: TextField(
                  controller: item.nameController,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w500,
                    color: colorScheme.onSurface,
                  ),
                  decoration: const InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                  ),
                  textCapitalization: TextCapitalization.sentences,
                ),
              ),
              const SizedBox(width: 8),
              // Item price
              SizedBox(
                width: 80,
                child: TextField(
                  controller: item.priceController,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w600,
                    color: colorScheme.primary,
                  ),
                  decoration: InputDecoration(
                    isDense: true,
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.zero,
                    prefixText: _currencyPrefix,
                    prefixStyle: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w600,
                      color: colorScheme.primary,
                    ),
                  ),
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  inputFormatters: [CurrencyFormatter.currencyFormatter],
                  textAlign: TextAlign.right,
                  onChanged: (_) => setState(() {}),
                ),
              ),
              const SizedBox(width: 4),
              IconButton(
                visualDensity: VisualDensity.compact,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                padding: EdgeInsets.zero,
                tooltip: 'Remove item',
                icon: Icon(
                  Icons.close,
                  size: 18,
                  color: colorScheme.onSurfaceVariant,
                ),
                onPressed: () => _removeItem(index),
              ),
            ],
          ),
        ),
      );
    });
  }

  Widget _buildAddItemRow(ColorScheme colorScheme, Brightness brightness) {
    return Row(
      children: [
        Expanded(
          flex: 3,
          child: TextField(
            controller: _newNameController,
            style: TextStyle(
              fontSize: 14,
              color: colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              hintText: 'Add missed item...',
              hintStyle: TextStyle(
                color: colorScheme.onSurfaceVariant.withValues(alpha: .6),
              ),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: .2)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: .2)),
              ),
            ),
            textCapitalization: TextCapitalization.sentences,
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 80,
          child: TextField(
            controller: _newPriceController,
            style: TextStyle(
              fontSize: 14,
              color: colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              hintText: '0.00',
              prefixText: _currencyPrefix,
              hintStyle: TextStyle(
                color: colorScheme.onSurfaceVariant.withValues(alpha: .6),
              ),
              isDense: true,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: .2)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: .2)),
              ),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [CurrencyFormatter.currencyFormatter],
            textAlign: TextAlign.right,
            onSubmitted: (_) => _addItem(),
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          height: 38,
          width: 38,
          child: IconButton.filled(
            onPressed: _addItem,
            icon: const Icon(Icons.add, size: 18),
            style: IconButton.styleFrom(
              backgroundColor: colorScheme.primary,
              foregroundColor: colorScheme.onPrimary,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              padding: EdgeInsets.zero,
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSummaryField(
    String label,
    TextEditingController controller,
    ColorScheme colorScheme,
    Brightness brightness,
  ) {
    final fillColor = brightness == Brightness.dark
        ? colorScheme.surfaceContainerHighest
        : Colors.grey.shade50;

    return Row(
      children: [
        SizedBox(
          width: 80,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w500,
              color: colorScheme.onSurface,
            ),
          ),
        ),
        Expanded(
          child: TextField(
            controller: controller,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w600,
              color: colorScheme.onSurface,
            ),
            decoration: InputDecoration(
              prefixText: _currencyPrefix,
              hintText: '0.00',
              isDense: true,
              filled: true,
              fillColor: fillColor,
              contentPadding:
                  const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: .15)),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(
                    color: colorScheme.outline.withValues(alpha: .15)),
              ),
            ),
            keyboardType:
                const TextInputType.numberWithOptions(decimal: true),
            inputFormatters: [CurrencyFormatter.currencyFormatter],
            onChanged: (_) => setState(() {}),
          ),
        ),
      ],
    );
  }
}

class _EditableItem {
  final TextEditingController nameController;
  final TextEditingController priceController;

  _EditableItem({
    required this.nameController,
    required this.priceController,
  });
}
