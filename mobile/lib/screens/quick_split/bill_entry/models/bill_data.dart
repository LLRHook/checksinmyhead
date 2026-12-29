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
import 'package:checks_frontend/models/exchange_rate_quote.dart';
import 'package:flutter/material.dart';
import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/person.dart';

/// BillData - ChangeNotifier class that manages bill calculation state
///
/// Handles input controllers, calculations, and state management for
/// bill splitting functionality including subtotal, tax, tip, and itemized expenses.
///
/// Provides methods to:
/// - Calculate bill totals based on user inputs
/// - Manage bill items (add, remove, calculate totals)
/// - Control tip settings (percentage or custom amount)
///
/// Notifies listeners when bill data changes to update UI components.
class BillData extends ChangeNotifier {
  static const defaultCurrencyCode = 'USD';
  static const supportedCurrencies = <String, String>{
    'USD': 'US Dollar',
    'EUR': 'Euro',
    'GBP': 'British Pound',
    'CAD': 'Canadian Dollar',
    'AUD': 'Australian Dollar',
    'CHF': 'Swiss Franc',
    'JPY': 'Japanese Yen',
    'PEN': 'Peruvian Sol',
    'MXN': 'Mexican Peso',
    'BRL': 'Brazilian Real',
    'COP': 'Colombian Peso',
    'KRW': 'South Korean Won',
    'SGD': 'Singapore Dollar',
    'THB': 'Thai Baht',
    'CNY': 'Chinese Yuan',
    'INR': 'Indian Rupee',
  };
  String currencyCode = defaultCurrencyCode;
  ExchangeRateQuote _exchangeRateQuote = const ExchangeRateQuote.usd();
  bool _isLoadingExchangeRate = false;
  String? _exchangeRateError;

  ExchangeRateQuote get exchangeRateQuote => _exchangeRateQuote;
  bool get isLoadingExchangeRate => _isLoadingExchangeRate;
  String? get exchangeRateError => _exchangeRateError;
  bool get hasUsableExchangeRate =>
      currencyCode == defaultCurrencyCode ||
      (_exchangeRateQuote.currencyCode == currencyCode &&
          _exchangeRateQuote.isValid);
  bool hasUsableRateOrCardOverride({bool hasTab = false}) =>
      hasUsableExchangeRate || (hasTab && (cardOverrideTotal ?? 0) > 0);
  double get usdTotal => _exchangeRateQuote.convertToUSD(total);

  void selectCurrency(String value) {
    currencyCode = value.toUpperCase();
    _exchangeRateQuote =
        currencyCode == defaultCurrencyCode
            ? const ExchangeRateQuote.usd()
            : ExchangeRateQuote(
              currencyCode: currencyCode,
              usdRate: 0,
              rateDate: '',
              source: '',
            );
    _isLoadingExchangeRate = false;
    _exchangeRateError = null;
    notifyListeners();
  }

  void setExchangeRateLoading() {
    _isLoadingExchangeRate = true;
    _exchangeRateError = null;
    notifyListeners();
  }

  void setExchangeRateQuote(ExchangeRateQuote quote) {
    if (quote.currencyCode != currencyCode || !quote.isValid) {
      setExchangeRateError('The daily rate response was invalid.');
      return;
    }
    _exchangeRateQuote = quote;
    _isLoadingExchangeRate = false;
    _exchangeRateError = null;
    notifyListeners();
  }

  void setExchangeRateError(String message) {
    _isLoadingExchangeRate = false;
    _exchangeRateError = message;
    notifyListeners();
  }

  // Text input controllers
  final TextEditingController subtotalController = TextEditingController();
  final TextEditingController taxController = TextEditingController();
  final TextEditingController serviceChargeController = TextEditingController();
  final TextEditingController cardOverrideController = TextEditingController();
  final TextEditingController customTipController = TextEditingController();
  final TextEditingController itemNameController = TextEditingController();
  final TextEditingController itemPriceController = TextEditingController();

  // Tip settings
  double tipPercentage = 18.0;
  bool useCustomTipAmount = false;

  // Foreign receipt / spot-splitting settings
  bool taxIncluded = false;
  double serviceCharge = 0.0;
  int flatSplitWays = 1;
  double? cardOverrideTotal;

  // Bill calculation values
  double subtotal = 0.0;
  double tax = 0.0;
  double tipAmount = 0.0;
  double total = 0.0;

  // List of items to split
  List<BillItem> items = [];

  // Items total tracking
  double itemsTotal = 0.0;
  double animatedItemsTotal = 0.0;

  // Vendor name from receipt scan (used to pre-fill bill name)
  String? scannedVendor;

  // Birthday person tracking
  Person? _birthdayPerson;
  Person? get birthdayPerson => _birthdayPerson;
  set birthdayPerson(Person? person) {
    _birthdayPerson = person;
    notifyListeners();
  }

  BillData() {
    // Add listeners to controllers for real-time calculation updates
    subtotalController.addListener(calculateBill);
    taxController.addListener(calculateBill);
    serviceChargeController.addListener(calculateBill);
    cardOverrideController.addListener(calculateBill);
    customTipController.addListener(calculateBill);
  }

  @override
  void dispose() {
    // Clean up controllers to prevent memory leaks
    subtotalController.dispose();
    taxController.dispose();
    serviceChargeController.dispose();
    cardOverrideController.dispose();
    itemNameController.dispose();
    itemPriceController.dispose();
    customTipController.dispose();
    super.dispose();
  }

  /// Calculates bill totals based on current input values
  void calculateBill() {
    subtotal = double.tryParse(subtotalController.text) ?? 0.0;
    tax = double.tryParse(taxController.text) ?? 0.0;
    serviceCharge = double.tryParse(serviceChargeController.text) ?? 0.0;
    final parsedOverride = double.tryParse(cardOverrideController.text.trim());
    cardOverrideTotal =
        (parsedOverride != null && parsedOverride > 0) ? parsedOverride : null;

    // Calculate tip based on mode (percentage or custom amount)
    if (useCustomTipAmount) {
      tipAmount = double.tryParse(customTipController.text) ?? 0.0;
    } else {
      tipAmount = CurrencyFormatter.roundCurrency(
        subtotal * (tipPercentage / 100),
        currencyCode,
      );
    }

    // Do not double-tax receipts where VAT/MwSt/IGV/内税 is already included.
    final rawTotal =
        taxIncluded
            ? subtotal + serviceCharge + tipAmount
            : subtotal + tax + serviceCharge + tipAmount;
    total = CurrencyFormatter.roundCurrency(rawTotal, currencyCode);

    notifyListeners();
  }

  void setTaxIncluded(bool value) {
    taxIncluded = value;
    calculateBill();
  }

  void setFlatSplitWays(int ways) {
    flatSplitWays = ways < 1 ? 1 : (ways > 50 ? 50 : ways);
    notifyListeners();
  }

  void setItemSplitWays(int index, int ways) {
    if (index < 0 || index >= items.length) return;
    final clamped = ways < 1 ? 1 : (ways > 50 ? 50 : ways);
    items[index] = items[index].copyWith(splitWays: clamped);
    notifyListeners();
  }

  /// Recalculates the total of all items in the list
  void calculateItemsTotal() {
    double total = 0.0;
    for (var item in items) {
      total += item.price;
    }
    itemsTotal = total;
    notifyListeners();
  }

  /// Adds a new item to the list and updates totals
  void addItem(String name, double price) {
    items.add(BillItem(name: name, price: price, assignments: {}));
    calculateItemsTotal();
    notifyListeners();
  }

  /// Removes an item from the list and updates totals
  void removeItem(int index) {
    items.removeAt(index);
    calculateItemsTotal();
    notifyListeners();
  }

  /// Updates the animated total for UI transitions
  void updateAnimatedItemsTotal(double value) {
    animatedItemsTotal = value;
    notifyListeners();
  }

  /// Sets the tip percentage and recalculates the bill
  void setTipPercentage(double value) {
    tipPercentage = value;
    calculateBill();
  }

  /// Toggles between percentage-based and custom tip amounts
  void toggleCustomTipAmount(bool value) {
    useCustomTipAmount = value;
    calculateBill();
  }

  /// Updates the items list with new items that may have assignments
  void updateItems(List<BillItem> newItems) {
    // Clear current items
    items.clear();

    // Add all new items with their assignments
    items.addAll(newItems);

    // Recalculate totals
    calculateItemsTotal();
    notifyListeners();
  }

  /// Populates bill fields from a scanned receipt.
  ///
  /// Clears existing items and replaces them with the parsed data.
  /// Sets subtotal, tax, and tip from the scan results.
  void populateFromScan(ParsedReceipt receipt) {
    if (receipt.currencyCode != null &&
        receipt.currencyCode!.trim().isNotEmpty) {
      selectCurrency(receipt.currencyCode!.trim().toUpperCase());
    }
    final decimals = CurrencyFormatter.isZeroDecimal(currencyCode) ? 0 : 2;

    // Clear existing items
    while (items.isNotEmpty) {
      items.removeLast();
    }

    // Set subtotal (compute from items if OCR didn't detect one)
    if (receipt.subtotal != null) {
      subtotalController.text = receipt.subtotal!.toStringAsFixed(decimals);
    } else if (receipt.items.isNotEmpty) {
      final computed = receipt.items.fold(0.0, (sum, item) => sum + item.price);
      subtotalController.text = computed.toStringAsFixed(decimals);
    }

    // Preserve tax-included flag so foreign VAT/MwSt/IGV receipts aren't double-taxed.
    taxIncluded = receipt.taxIncluded;

    // Set tax
    if (receipt.tax != null) {
      taxController.text = receipt.tax!.toStringAsFixed(decimals);
    } else {
      taxController.clear();
    }

    // Set service charge if detected
    if (receipt.serviceCharge != null && receipt.serviceCharge! > 0) {
      serviceChargeController.text = receipt.serviceCharge!.toStringAsFixed(
        decimals,
      );
    } else {
      serviceChargeController.clear();
    }

    // Set tip if detected; otherwise reset to 0% so totals match the receipt
    if (receipt.tip != null && receipt.tip! > 0) {
      useCustomTipAmount = true;
      customTipController.text = receipt.tip!.toStringAsFixed(decimals);
    } else {
      useCustomTipAmount = false;
      customTipController.clear();
      tipPercentage = 0.0;
    }

    // Store vendor for bill name pre-fill
    scannedVendor = receipt.vendor;

    // Add scanned items, expanding quantity > 1 into individual line items
    for (final item in receipt.items) {
      if (item.quantity > 1) {
        final perUnit = double.parse(
          (item.price / item.quantity).toStringAsFixed(decimals),
        );
        final lastUnit = double.parse(
          (item.price - perUnit * (item.quantity - 1)).toStringAsFixed(decimals),
        );
        for (int i = 0; i < item.quantity - 1; i++) {
          addItem(item.name, perUnit);
        }
        addItem(item.name, lastUnit);
      } else {
        addItem(item.name, item.price);
      }
    }

    calculateBill();
    // Sync animated total so items_section shows correct value immediately
    animatedItemsTotal = itemsTotal;
  }
}
