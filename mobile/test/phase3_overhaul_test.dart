import 'dart:io';

import 'package:checks_frontend/models/tab.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/models/bill_data.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/utils/currency_formatter.dart';
import 'package:checks_frontend/screens/tabs/tab_detail_screen.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/services/offline_receipt_queue.dart';
import 'package:checks_frontend/services/receipt_api_service.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeReceiptApiService extends ReceiptApiService {
  @override
  Future<ParsedReceipt> parseReceipt(String imagePath) async {
    return const ParsedReceipt(
      vendor: 'Zurich Bakery',
      items: [ParsedItem(name: 'Croissant', price: 6.50)],
      subtotal: 6.50,
      tax: 0.50,
      taxIncluded: true,
      currencyCode: 'CHF',
    );
  }
}

class _FakeTripApiService extends ApiService {
  int? lastClaimItemId;
  String? lastPaidFrom;
  String? lastPaidTo;
  double? lastPaidAmount;

  Map<String, dynamic> _tabPayload;

  _FakeTripApiService(this._tabPayload);

  @override
  Future<Map<String, dynamic>> getTabData(int tabId, String accessToken) async {
    return _tabPayload;
  }

  @override
  Future<Map<String, dynamic>> toggleTabBillItemClaim({
    required int tabId,
    required int billId,
    required int itemId,
    required String accessToken,
    required String personName,
    int? splitWays,
    bool setSplitOnly = false,
  }) async {
    lastClaimItemId = itemId;
    return _tabPayload;
  }

  @override
  Future<Map<String, dynamic>> createTabPayment({
    required int tabId,
    required String accessToken,
    required String from,
    required String to,
    required double amount,
  }) async {
    lastPaidFrom = from;
    lastPaidTo = to;
    lastPaidAmount = amount;
    _tabPayload = {
      ..._tabPayload,
      'payments': [
        {'id': 99, 'from': from, 'to': to, 'amount': amount},
      ],
    };
    return _tabPayload;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({'display_name': 'Alex'});
  });

  group('CurrencyFormatter zero-decimal support', () {
    test('formats JPY and KRW without decimals', () {
      expect(
        CurrencyFormatter.formatCurrency(3000.4, currencyCode: 'JPY'),
        equals('JPY 3000'),
      );
      expect(
        CurrencyFormatter.formatCurrency(15000, currencyCode: 'krw'),
        equals('KRW 15000'),
      );
    });

    test('formats PEN and CHF with 2 decimals', () {
      expect(
        CurrencyFormatter.formatCurrency(42.5, currencyCode: 'PEN'),
        equals('PEN 42.50'),
      );
      expect(
        CurrencyFormatter.formatCurrency(45, currencyCode: 'chf'),
        equals('CHF 45.00'),
      );
    });
  });

  group('BillData foreign tax_included & service_charge', () {
    test('does not double-tax when taxIncluded is true', () {
      final data = BillData();
      addTearDown(data.dispose);

      data.populateFromScan(
        const ParsedReceipt(
          vendor: 'Lima Cevicheria',
          items: [ParsedItem(name: 'Ceviche', price: 100.0)],
          subtotal: 100.0,
          tax: 18.0,
          taxIncluded: true,
          serviceCharge: 10.0,
          currencyCode: 'PEN',
        ),
      );

      expect(data.taxIncluded, isTrue);
      expect(data.serviceCharge, 10.0);
      expect(data.total, 110.0);
    });

    test('rounds JPY scan totals to whole yen', () {
      final data = BillData();
      addTearDown(data.dispose);

      data.populateFromScan(
        const ParsedReceipt(
          vendor: 'Ichiran',
          items: [ParsedItem(name: 'Ramen', price: 1480)],
          subtotal: 1480,
          tax: 148,
          taxIncluded: true,
          currencyCode: 'JPY',
        ),
      );

      expect(data.currencyCode, 'JPY');
      expect(data.total, 1480.0);
      expect(data.subtotalController.text, '1480');
    });
  });

  group('OfflineReceiptQueue', () {
    test('enqueues photo and immediately deletes local file after parse', () async {
      final tempDir = await Directory.systemTemp.createTemp('billington_q_');
      addTearDown(() async {
        OfflineReceiptQueue.instance.directoryProviderForTesting = null;
        if (await tempDir.exists()) {
          await tempDir.delete(recursive: true);
        }
      });

      final source = File('${tempDir.path}/source.jpg');
      await source.writeAsBytes([1, 2, 3, 4]);

      OfflineReceiptQueue.instance.directoryProviderForTesting =
          () async => Directory('${tempDir.path}/queue');

      final queued = await OfflineReceiptQueue.instance.enqueue(
        sourceImagePath: source.path,
        targetTabName: 'Swiss Alps',
      );

      expect(File(queued.localImagePath).existsSync(), isTrue);
      expect(OfflineReceiptQueue.instance.queueNotifier.value.length, 1);

      final parsed = await OfflineReceiptQueue.instance.processScan(
        queued,
        api: _FakeReceiptApiService(),
      );

      expect(parsed.vendor, 'Zurich Bakery');
      expect(parsed.taxIncluded, isTrue);
      expect(File(queued.localImagePath).existsSync(), isFalse);
      expect(OfflineReceiptQueue.instance.queueNotifier.value, isEmpty);
    });
  });

  group('TabDetailScreen zero-roster multi-payer dashboard', () {
    testWidgets(
      'renders server-authoritative balances, Simplified/Direct toggle, and Mark Paid without double-converting currency',
      (tester) async {
        final payload = <String, dynamic>{
          'id': 20,
          'name': 'Alps & Tokyo',
          'display_currency': 'EUR',
          'total_amount': 120.00,
          'unclaimed_item_count': 1,
          'unclaimed_total': 15.00,
          'net_balances': [
            {
              'from': 'Sam',
              'to': 'Alex',
              'amount': 40.00,
              'replaces': ['Sam → Victor (EUR 20.00)', 'Victor → Alex (EUR 20.00)'],
              'payment_methods': [
                {'name': 'Venmo', 'identifier': '@alex-pay'},
              ],
            },
          ],
          'direct_balances': [
            {'from': 'Sam', 'to': 'Victor', 'amount': 20.00},
            {'from': 'Victor', 'to': 'Alex', 'amount': 20.00},
          ],
          'person_ledgers': [
            {'person_name': 'Alex', 'paid': 80.00, 'ate': 40.00, 'net': 40.00},
            {'person_name': 'Sam', 'paid': 0.00, 'ate': 40.00, 'net': -40.00},
          ],
          'payments': [],
          'bills': [
            {
              'id': 501,
              'name': 'Zurich Uber',
              'paid_by_name': 'Alex',
              'currency_code': 'CHF',
              'total': 45.00,
              'settlement_total': 48.00,
              'card_override_total': 48.00,
              'tax_included': true,
              'items': [
                {
                  'id': 701,
                  'name': 'Airport ride',
                  'price': 45.00,
                  'split_ways': 3,
                  'assignments': [
                    {'person_name': 'Alex', 'percentage': 33.33},
                  ],
                },
              ],
            },
          ],
        };

        final fakeApi = _FakeTripApiService(payload);
        final tab = AppTab(
          id: 1,
          name: 'Alps & Tokyo',
          createdAt: DateTime(2026, 12, 29),
          billIds: const [],
          backendId: 20,
          accessToken: 'tok',
          shareUrl: 'https://billingtonapp.vercel.app/t/20?t=tok',
          displayCurrency: 'EUR',
        );

        await tester.pumpWidget(
          MaterialApp(
            home: TabDetailScreen(
              tab: tab,
              apiService: fakeApi,
              initialRemoteTab: payload,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Totals render directly in EUR without double conversion.
        expect(find.text('EUR 120.00'), findsOneWidget);
        expect(find.text('Combines: Sam → Victor (EUR 20.00) · Victor → Alex (EUR 20.00)'), findsOneWidget);
        expect(find.text('Pay @alex-pay'), findsOneWidget);

        // Toggle to Direct balances.
        await tester.tap(find.text('Direct'));
        await tester.pumpAndSettle();
        expect(find.text('Sam → Victor'), findsOneWidget);
        expect(find.text('Victor → Alex'), findsOneWidget);

        // Toggle back to Simplified and tap Mark Paid.
        await tester.tap(find.text('Simplified'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Mark Paid'));
        await tester.pumpAndSettle();
        expect(fakeApi.lastPaidFrom, 'Sam');
        expect(fakeApi.lastPaidTo, 'Alex');
        expect(fakeApi.lastPaidAmount, 40.00);
        expect(find.text('Undo'), findsOneWidget);

        // Scroll to the bill card and tap item to trigger 1/N claim.
        await tester.scrollUntilVisible(
          find.text('Airport ride'),
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.pumpAndSettle();
        expect(find.text('Tax incl.'), findsOneWidget);
        await tester.tap(find.text('Airport ride'));
        await tester.pumpAndSettle();
        expect(fakeApi.lastClaimItemId, 701);
      },
    );
  });
}
