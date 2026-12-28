import 'package:checks_frontend/models/exchange_rate_quote.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/models/bill_data.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('USD is immediately ready without a network quote', () {
    final data = BillData();
    addTearDown(data.dispose);

    expect(data.currencyCode, 'USD');
    expect(data.hasUsableExchangeRate, isTrue);
    expect(data.exchangeRateQuote.usdRate, 1);
  });

  test('foreign currency blocks until a matching quote is available', () {
    final data = BillData();
    addTearDown(data.dispose);

    data.selectCurrency('EUR');
    expect(data.hasUsableExchangeRate, isFalse);

    data.setExchangeRateQuote(
      const ExchangeRateQuote(
        currencyCode: 'EUR',
        usdRate: 1.2,
        rateDate: '2026-08-29',
        source: 'frankfurter-v2-blended',
      ),
    );
    data.subtotalController.text = '10.00';

    expect(data.hasUsableExchangeRate, isTrue);
    expect(data.usdTotal, 14.16);
  });

  test('failed quote stays explicit and blocks continuation', () {
    final data = BillData();
    addTearDown(data.dispose);

    data.selectCurrency('GBP');
    data.setExchangeRateError('Daily rate unavailable');

    expect(data.hasUsableExchangeRate, isFalse);
    expect(data.exchangeRateError, 'Daily rate unavailable');
  });

  test('invalid amount text falls back to zero', () {
    final data = BillData();
    addTearDown(data.dispose);

    data.useCustomTipAmount = true;
    data.subtotalController.text = 'not a number';
    data.taxController.text = 'also invalid';
    data.customTipController.text = 'still invalid';

    expect(data.subtotal, 0);
    expect(data.tax, 0);
    expect(data.tipAmount, 0);
    expect(data.total, 0);
  });

  test('scanning a receipt without tip resets tip to 0% and matches total', () {
    final data = BillData();
    addTearDown(data.dispose);

    data.populateFromScan(
      ParsedReceipt(
        vendor: 'Patsy\'s',
        subtotal: 152.60,
        tax: 15.26,
        tip: null,
        items: [ParsedItem(name: 'Burger', price: 152.60, quantity: 1)],
      ),
    );

    expect(data.useCustomTipAmount, isFalse);
    expect(data.tipPercentage, 0);
    expect(data.tipAmount, 0);
    expect(data.total, 167.86);
  });

  test('percentage tip and total round to cents', () {
    final data = BillData();
    addTearDown(data.dispose);

    data.subtotalController.text = '152.60';
    data.taxController.text = '15.26';
    data.setTipPercentage(18);

    expect(data.tipAmount, 27.47);
    expect(data.total, 195.33);
  });
}
