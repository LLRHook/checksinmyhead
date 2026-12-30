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

import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/widgets/receipt_review_sheet.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/services/offline_receipt_queue.dart';
import 'package:checks_frontend/services/receipt_api_service.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:checks_frontend/widgets/billington_pixel_card.dart';
import 'package:checks_frontend/widgets/split_ways_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

/// Zero-roster modal for adding a quick flat expense (e.g. Uber) or a scanned
/// receipt directly inside a trip tab.
class TripAddExpenseSheet extends StatefulWidget {
  final int tabId;
  final String accessToken;
  final int? localTabId;
  final String tabName;
  final String settlementCurrency;
  final List<String> knownParticipants;
  final String? defaultPaidBy;
  final ApiService? apiService;
  final ParsedReceipt? initialScan;

  const TripAddExpenseSheet({
    super.key,
    required this.tabId,
    required this.accessToken,
    this.localTabId,
    required this.tabName,
    required this.settlementCurrency,
    this.knownParticipants = const [],
    this.defaultPaidBy,
    this.apiService,
    this.initialScan,
  });

  @override
  State<TripAddExpenseSheet> createState() => _TripAddExpenseSheetState();
}

class _TripAddExpenseSheetState extends State<TripAddExpenseSheet> {
  static const _quickCurrencies = [
    'USD',
    'EUR',
    'CHF',
    'JPY',
    'GBP',
    'CAD',
    'PEN',
  ];

  late final ApiService _api = widget.apiService ?? ApiService();
  final _nameController = TextEditingController();
  final _amountController = TextEditingController();
  final _taxController = TextEditingController();
  final _serviceChargeController = TextEditingController();
  final _tipController = TextEditingController();
  final _cardOverrideController = TextEditingController();
  final _paidByController = TextEditingController();
  final _payMethodNameController = TextEditingController(text: 'Venmo');
  final _payHandleController = TextEditingController();
  final _customCurrencyController = TextEditingController();
  final _preTagController = TextEditingController();

  bool _isItemized = false;
  bool _taxIncluded = false;
  bool _isScanning = false;
  bool _isSubmitting = false;
  String? _error;
  late String _currency;
  int _splitWays = 1;
  final Set<String> _preAssigned = <String>{};
  final List<_TripItemDraft> _items = [];
  List<Map<String, String>> _mySavedMethods = [];

  @override
  void initState() {
    super.initState();
    _currency = widget.settlementCurrency.toUpperCase();
    _paidByController.text = widget.defaultPaidBy ?? '';
    _loadSavedPaymentMethods();
    if (widget.initialScan != null) {
      _applyScan(widget.initialScan!);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _amountController.dispose();
    _taxController.dispose();
    _serviceChargeController.dispose();
    _tipController.dispose();
    _cardOverrideController.dispose();
    _paidByController.dispose();
    _payMethodNameController.dispose();
    _payHandleController.dispose();
    _customCurrencyController.dispose();
    _preTagController.dispose();
    for (final it in _items) {
      it.dispose();
    }
    super.dispose();
  }

  Future<void> _loadSavedPaymentMethods() async {
    final prefs = PreferencesService();
    final savedName = (await prefs.getDisplayName())?.trim() ?? '';
    final selected = await prefs.getSelectedPaymentMethods();
    final ids = await prefs.getAllPaymentIdentifiers();
    final methods =
        selected
            .map((m) => {'name': m, 'identifier': (ids[m] ?? '').trim()})
            .where((m) => m['identifier']!.isNotEmpty)
            .toList();
    if (!mounted) return;
    setState(() {
      _mySavedMethods = methods;
      if (_paidByController.text.trim().isEmpty && savedName.isNotEmpty) {
        _paidByController.text = savedName;
      }
      if (_payHandleController.text.trim().isEmpty && methods.isNotEmpty) {
        _payMethodNameController.text = methods.first['name']!;
        _payHandleController.text = methods.first['identifier']!;
      }
    });
  }

  String get _effectiveCurrency {
    final custom = _customCurrencyController.text.trim().toUpperCase();
    return RegExp(r'^[A-Z]{3}$').hasMatch(custom) ? custom : _currency;
  }

  bool get _isForeign =>
      _effectiveCurrency != widget.settlementCurrency.toUpperCase();

  void _applyScan(ParsedReceipt receipt) {
    final decimals =
        CurrencyFormatter.isZeroDecimal(receipt.currencyCode ?? _currency)
            ? 0
            : 2;
    setState(() {
      _isItemized = true;
      if (receipt.vendor != null && receipt.vendor!.trim().isNotEmpty) {
        _nameController.text = receipt.vendor!.trim();
      }
      if (receipt.currencyCode != null &&
          RegExp(r'^[A-Za-z]{3}$').hasMatch(receipt.currencyCode!.trim())) {
        final code = receipt.currencyCode!.trim().toUpperCase();
        if (_quickCurrencies.contains(code)) {
          _currency = code;
          _customCurrencyController.clear();
        } else {
          _customCurrencyController.text = code;
        }
      }
      _taxIncluded = receipt.taxIncluded;
      _taxController.text =
          (receipt.tax != null && receipt.tax! > 0)
              ? receipt.tax!.toStringAsFixed(decimals)
              : '';
      _serviceChargeController.text =
          (receipt.serviceCharge != null && receipt.serviceCharge! > 0)
              ? receipt.serviceCharge!.toStringAsFixed(decimals)
              : '';
      _tipController.text =
          (receipt.tip != null && receipt.tip! > 0)
              ? receipt.tip!.toStringAsFixed(decimals)
              : '';
      for (final old in _items) {
        old.dispose();
      }
      _items.clear();
      for (final item in receipt.items) {
        final unitPrice = item.quantity > 1 ? item.price / item.quantity : item.price;
        for (int i = 0; i < (item.quantity > 1 ? item.quantity : 1); i++) {
          _items.add(
            _TripItemDraft(
              name: item.name,
              price: unitPrice.toStringAsFixed(decimals),
            ),
          );
        }
      }
      final itemsSum = _items.fold<double>(
        0.0,
        (sum, it) => sum + (double.tryParse(it.priceController.text) ?? 0.0),
      );
      _amountController.text =
          (receipt.subtotal ?? itemsSum).toStringAsFixed(decimals);
    });
  }

  Future<void> _scanReceipt(ImageSource source) async {
    final picker = ImagePicker();
    XFile? picked;
    try {
      picked = await picker.pickImage(
        source: source,
        maxWidth: 1500,
        imageQuality: 75,
      );
    } on PlatformException {
      if (mounted) {
        setState(() => _error = 'Camera or photo library unavailable.');
      }
      return;
    }
    if (picked == null || !mounted) return;

    setState(() {
      _isScanning = true;
      _error = null;
    });
    try {
      final parsed = await ReceiptApiService().parseReceipt(picked.path);
      if (!mounted) return;
      setState(() => _isScanning = false);
      final confirmed = await showModalBottomSheet<ParsedReceipt>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (_) => ReceiptReviewSheet(receipt: parsed),
      );
      if (confirmed != null && mounted) {
        _applyScan(confirmed);
      }
    } on ReceiptParseException catch (e) {
      if (!mounted) return;
      setState(() => _isScanning = false);
      if (e.isNetworkError) {
        await OfflineReceiptQueue.instance.enqueue(
          sourceImagePath: picked.path,
          targetTabBackendId: widget.tabId,
          targetTabAccessToken: widget.accessToken,
          targetTabLocalId: widget.localTabId,
          targetTabName: widget.tabName,
          targetTabCurrency: widget.settlementCurrency,
          paidByName: _paidByController.text.trim(),
        );
        if (mounted) {
          Navigator.pop(context, null);
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Offline — receipt saved to trip queue. Parse it when back online.',
              ),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
        return;
      }
      setState(() => _error = e.message);
    } catch (_) {
      if (mounted) {
        setState(() {
          _isScanning = false;
          _error = 'Could not scan receipt.';
        });
      }
    }
  }

  Future<void> _submit() async {
    final name = _nameController.text.trim();
    final paidBy = _paidByController.text.trim();
    final currency = _effectiveCurrency;

    if (name.isEmpty) {
      setState(() => _error = 'Enter a title (e.g. Airport Uber).');
      return;
    }
    if (paidBy.isEmpty) {
      setState(() => _error = 'Enter who paid for this expense.');
      return;
    }

    double subtotal;
    final tax = double.tryParse(_taxController.text.trim()) ?? 0.0;
    final serviceCharge =
        double.tryParse(_serviceChargeController.text.trim()) ?? 0.0;
    final tip = double.tryParse(_tipController.text.trim()) ?? 0.0;
    final itemPayload = <Map<String, dynamic>>[];

    if (_isItemized && _items.isNotEmpty) {
      subtotal = 0.0;
      for (final draft in _items) {
        final itName = draft.nameController.text.trim();
        final itPrice = double.tryParse(draft.priceController.text.trim()) ?? 0;
        if (itName.isEmpty || itPrice <= 0) continue;
        subtotal += itPrice;
        itemPayload.add({
          'name': itName,
          'price': itPrice,
          'split_ways': draft.splitWays,
        });
      }
      if (itemPayload.isEmpty) {
        setState(() => _error = 'Add at least one valid item price.');
        return;
      }
    } else {
      subtotal = double.tryParse(_amountController.text.trim()) ?? 0.0;
      if (subtotal <= 0) {
        setState(() => _error = 'Enter a valid amount.');
        return;
      }
    }

    final total = CurrencyFormatter.roundCurrency(
      _taxIncluded
          ? subtotal + serviceCharge + tip
          : subtotal + tax + serviceCharge + tip,
      currency,
    );
    final cardOverride = double.tryParse(_cardOverrideController.text.trim());

    final methods = <Map<String, String>>[];
    final handle = _payHandleController.text.trim();
    final methodLabel = _payMethodNameController.text.trim();
    if (handle.isNotEmpty && methodLabel.isNotEmpty) {
      methods.add({'name': methodLabel, 'identifier': handle});
    } else if (_mySavedMethods.isNotEmpty &&
        paidBy.toLowerCase() ==
            (widget.defaultPaidBy ?? '').trim().toLowerCase()) {
      methods.addAll(_mySavedMethods);
    }

    setState(() {
      _isSubmitting = true;
      _error = null;
    });

    try {
      final updatedTab = await _api.createBillInTab(
        tabId: widget.tabId,
        accessToken: widget.accessToken,
        name: name,
        paidByName: paidBy,
        currencyCode: currency,
        subtotal: subtotal,
        tax: tax,
        taxIncluded: _taxIncluded,
        serviceCharge: serviceCharge,
        tipAmount: tip,
        total: total,
        cardOverrideTotal:
            (cardOverride != null && cardOverride > 0) ? cardOverride : null,
        splitWays: _isItemized ? 1 : _splitWays,
        preAssignedNames: _isItemized ? const [] : _preAssigned.toList(),
        paymentMethods: methods,
        items: itemPayload,
      );
      if (!mounted) return;
      HapticFeedback.mediumImpact();
      Navigator.pop(context, updatedTab);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isSubmitting = false;
        _error = 'Could not add expense.';
      });
    }
  }

  void _addPreTag() {
    final name = _preTagController.text.trim();
    if (name.isEmpty) return;
    setState(() {
      _preAssigned.add(name);
      _preTagController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.9,
      ),
      decoration: BoxDecoration(
        color: isDark ? BillingtonPalette.paperDark : BillingtonPalette.paperLight,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: Border.all(color: BillingtonPalette.border(context), width: 1.5),
      ),
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 10),
            Container(
              width: 38,
              height: 4,
              decoration: BoxDecoration(
                color: colorScheme.onSurface.withValues(alpha: 0.2),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Add Trip Expense',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ),
                  SegmentedButton<bool>(
                    segments: const [
                      ButtonSegment(value: false, label: Text('Quick')),
                      ButtonSegment(value: true, label: Text('Receipt')),
                    ],
                    selected: {_isItemized},
                    onSelectionChanged:
                        (s) => setState(() => _isItemized = s.first),
                    showSelectedIcon: false,
                    style: const ButtonStyle(
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 20),
              child: ReceiptRule(),
            ),
            Flexible(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 16),
                shrinkWrap: true,
                children: [
                  if (_isItemized) ...[
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed:
                                _isScanning
                                    ? null
                                    : () => _scanReceipt(ImageSource.camera),
                            icon:
                                _isScanning
                                    ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                    : const Icon(Icons.camera_alt_outlined, size: 18),
                            label: Text(_isScanning ? 'Scanning…' : 'Scan photo'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton.icon(
                          onPressed:
                              _isScanning
                                  ? null
                                  : () => _scanReceipt(ImageSource.gallery),
                          icon: const Icon(Icons.photo_library_outlined, size: 18),
                          label: const Text('Library'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  TextField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Title',
                      hintText: 'Airport Uber, Ramen dinner…',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Currency',
                    style: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w700,
                      color: BillingtonPalette.mutedInk(context),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      for (final code in _quickCurrencies)
                        ChoiceChip(
                          label: Text(code),
                          selected:
                              _customCurrencyController.text.trim().isEmpty &&
                              _currency == code,
                          onSelected: (_) {
                            setState(() {
                              _currency = code;
                              _customCurrencyController.clear();
                            });
                          },
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _customCurrencyController,
                    maxLength: 3,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      hintText: 'Other 3-letter ISO code (e.g. MXN)',
                      counterText: '',
                      isDense: true,
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: 12),
                  if (!_isItemized) ...[
                    TextField(
                      controller: _amountController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [CurrencyFormatter.currencyFormatter],
                      decoration: InputDecoration(
                        labelText: 'Total ($_effectiveCurrency)',
                        hintText: '0.00',
                        prefixText:
                            _effectiveCurrency == 'USD'
                                ? '\$'
                                : '$_effectiveCurrency ',
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Split how many ways?',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: BillingtonPalette.mutedInk(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    SplitWaysChipRow(
                      value: _splitWays,
                      onChanged: (n) => setState(() => _splitWays = n),
                      itemName: _nameController.text.trim(),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      'Pre-tag riders (optional)',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w700,
                        color: BillingtonPalette.mutedInk(context),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (widget.knownParticipants.isNotEmpty)
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final person in widget.knownParticipants)
                            FilterChip(
                              label: Text(person),
                              selected: _preAssigned.contains(person),
                              onSelected: (selected) {
                                setState(() {
                                  if (selected) {
                                    _preAssigned.add(person);
                                  } else {
                                    _preAssigned.remove(person);
                                  }
                                });
                              },
                            ),
                        ],
                      ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _preTagController,
                            textCapitalization: TextCapitalization.words,
                            decoration: const InputDecoration(
                              hintText: 'Add rider name…',
                              isDense: true,
                            ),
                            onSubmitted: (_) => _addPreTag(),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          onPressed: _addPreTag,
                          child: const Text('Tag'),
                        ),
                      ],
                    ),
                  ] else ...[
                    for (var i = 0; i < _items.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: TextField(
                                controller: _items[i].nameController,
                                decoration: const InputDecoration(
                                  hintText: 'Item',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              flex: 2,
                              child: TextField(
                                controller: _items[i].priceController,
                                keyboardType:
                                    const TextInputType.numberWithOptions(
                                      decimal: true,
                                    ),
                                inputFormatters: [
                                  CurrencyFormatter.currencyFormatter,
                                ],
                                decoration: const InputDecoration(
                                  hintText: '0.00',
                                  isDense: true,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            InkWell(
                              onTap: () async {
                                final chosen = await showSplitWaysSheet(
                                  context,
                                  currentWays: _items[i].splitWays,
                                  itemName: _items[i].nameController.text.trim(),
                                );
                                if (chosen != null) {
                                  setState(() => _items[i].splitWays = chosen);
                                }
                              },
                              child: PixelBadge(
                                label: formatSplitWaysBadge(
                                  _items[i].splitWays,
                                ),
                                monospace: true,
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.close, size: 18),
                              onPressed: () {
                                setState(() {
                                  _items[i].dispose();
                                  _items.removeAt(i);
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () {
                          setState(() {
                            _items.add(_TripItemDraft(name: '', price: ''));
                          });
                        },
                        icon: const Icon(Icons.add, size: 18),
                        label: const Text('Add item'),
                      ),
                    ),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _taxController,
                            onChanged: (_) => setState(() {}),
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: InputDecoration(
                              labelText: _taxIncluded ? 'Tax (incl.)' : 'Tax',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: TextField(
                            controller: _tipController,
                            keyboardType: const TextInputType.numberWithOptions(
                              decimal: true,
                            ),
                            decoration: const InputDecoration(
                              labelText: 'Tip',
                              isDense: true,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (_taxIncluded ||
                        (double.tryParse(_taxController.text.trim()) ?? 0) >
                            0 ||
                        _currency.toUpperCase() != 'USD')
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        dense: true,
                        title: const Text(
                          'Tax already included in item prices',
                        ),
                        value: _taxIncluded,
                        onChanged: (v) => setState(() => _taxIncluded = v),
                      ),
                    TextField(
                      controller: _serviceChargeController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Service charge (optional)',
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  const ReceiptRule(),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _paidByController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Paid by',
                      hintText: 'Your name or friend who paid',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      SizedBox(
                        width: 110,
                        child: TextField(
                          controller: _payMethodNameController,
                          decoration: const InputDecoration(
                            labelText: 'App',
                            hintText: 'Venmo',
                            isDense: true,
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: TextField(
                          controller: _payHandleController,
                          decoration: const InputDecoration(
                            labelText: 'Payment handle (optional)',
                            hintText: '@handle or phone/email',
                            isDense: true,
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (_isForeign) ...[
                    const SizedBox(height: 12),
                    TextField(
                      controller: _cardOverrideController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      inputFormatters: [CurrencyFormatter.currencyFormatter],
                      decoration: InputDecoration(
                        labelText:
                            'Exact amount charged on card (${widget.settlementCurrency}, optional)',
                        hintText: 'Leave blank to use daily FX rate',
                      ),
                    ),
                  ],
                  if (_error != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      style: TextStyle(color: colorScheme.error, fontSize: 13),
                    ),
                  ],
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 16),
              child: SafeArea(
                top: false,
                child: SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _isSubmitting ? null : _submit,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: Text(
                      _isSubmitting ? 'Adding…' : 'Add to Trip',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TripItemDraft {
  final TextEditingController nameController;
  final TextEditingController priceController;
  int splitWays;

  _TripItemDraft({
    required String name,
    required String price,
  }) : nameController = TextEditingController(text: name),
       priceController = TextEditingController(text: price),
       splitWays = 1;

  void dispose() {
    nameController.dispose();
    priceController.dispose();
  }
}
