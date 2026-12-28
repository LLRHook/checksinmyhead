import 'package:checks_frontend/models/bill_item.dart';
import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/screens/lazy_bill_claim_screen.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/widgets/receipt_review_sheet.dart';
import 'package:checks_frontend/screens/quick_split/item_assignment/providers/assignment_provider.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:checks_frontend/services/api_service.dart';
import 'package:checks_frontend/services/receipt_parser.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _FakeSharedBillApiService extends ApiService {
  _FakeSharedBillApiService(this.bill);

  final Map<String, dynamic> bill;
  bool? lastPaidValue;
  int? lastShareId;

  @override
  Future<Map<String, dynamic>> getSharedBill(
    String billId,
    String token,
  ) async {
    return bill;
  }

  @override
  Future<void> updateSharedBillPaid({
    required String billId,
    required int shareId,
    required String token,
    required bool paid,
  }) async {
    lastShareId = shareId;
    lastPaidValue = paid;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PreferencesService.saveDisplayName', () {
    test('clears saved display name when given blank string', () async {
      final prefs = PreferencesService();
      await prefs.saveDisplayName('Alice');
      expect(await prefs.getDisplayName(), 'Alice');

      await prefs.saveDisplayName('   ');
      expect(await prefs.getDisplayName(), isNull);
    });
  });

  group('ReceiptReviewSheet', () {
    testWidgets('preserves foreign currency and syncs subtotal on delete', (
      tester,
    ) async {
      ParsedReceipt? applied;
      const receipt = ParsedReceipt(
        vendor: 'Cafe de Flore',
        items: [
          ParsedItem(name: 'Croissant', price: 4.50),
          ParsedItem(name: 'Espresso', price: 3.50),
        ],
        subtotal: 8.00,
        tax: 0.80,
        currencyCode: 'EUR',
        currencySymbol: '€',
        currencyConfidence: 0.96,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder:
                  (context) => ElevatedButton(
                    onPressed: () async {
                      applied = await showModalBottomSheet<ParsedReceipt>(
                        context: context,
                        isScrollControlled: true,
                        builder:
                            (_) => const ReceiptReviewSheet(receipt: receipt),
                      );
                    },
                    child: const Text('Open'),
                  ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      // Remove the first item via its remove button.
      await tester.tap(find.byTooltip('Remove item').first);
      await tester.pumpAndSettle();

      await tester.tap(find.text('Apply to Bill'));
      await tester.pumpAndSettle();

      expect(applied, isNotNull);
      expect(applied!.currencyCode, 'EUR');
      expect(applied!.currencySymbol, '€');
      expect(applied!.currencyConfidence, 0.96);
      expect(applied!.items.length, 1);
      expect(applied!.subtotal, 3.50);
    });
  });

  group('LazyBillClaimScreen', () {
    testWidgets('renders non-lazy Quick Split shared bills cleanly', (
      tester,
    ) async {
      final api = _FakeSharedBillApiService({
        'id': 38,
        'name': 'Pizza Night',
        'lazy_mode': false,
        'currency_code': 'USD',
        'subtotal': 30.0,
        'tax': 3.0,
        'tip_amount': 6.0,
        'total': 39.0,
        'items': [
          {
            'id': 1,
            'name': 'Margherita',
            'price': 30.0,
            'assignments': [
              {'person_name': 'Alice', 'percentage': 50.0},
              {'person_name': 'Bob', 'percentage': 50.0},
            ],
          },
        ],
        'person_shares': [
          {'id': 10, 'person_name': 'Alice', 'total': 19.50, 'paid': true},
          {'id': 11, 'person_name': 'Bob', 'total': 19.50, 'paid': false},
        ],
        'payment_methods': [
          {'name': 'Zelle', 'identifier': '555-123-4567'},
        ],
      });

      await tester.pumpWidget(
        MaterialApp(
          home: LazyBillClaimScreen(
            billId: '38',
            token: 'token',
            apiService: api,
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('This link is not a lazy bill'), findsNothing);
      expect(find.text('Pizza Night'), findsOneWidget);
      expect(find.text('\$39.00'), findsOneWidget);
      expect(find.text('1 of 2 paid'), findsOneWidget);
      expect(find.text('How to pay'), findsOneWidget);
      expect(find.text('Zelle'), findsOneWidget);
      expect(find.text('555-123-4567'), findsOneWidget);

      await tester.tap(find.text('Mark paid'));
      await tester.pumpAndSettle();

      expect(api.lastShareId, 11);
      expect(api.lastPaidValue, isTrue);
      expect(find.text('2 of 2 paid'), findsOneWidget);
    });

    testWidgets(
      'shows returning user pay CTA and all payment methods on lazy bills',
      (tester) async {
        SharedPreferences.setMockInitialValues({'lazy_bill_name_42': 'Sam'});
        final api = _FakeSharedBillApiService({
          'id': 42,
          'name': 'Taco Run',
          'lazy_mode': true,
          'currency_code': 'USD',
          'subtotal': 10.0,
          'tax': 1.0,
          'tip_amount': 2.0,
          'total': 13.0,
          'items': [
            {
              'id': 1,
              'name': 'Tacos',
              'price': 10.0,
              'updated_at': '2026-12-28T00:00:00Z',
              'assignments': [
                {'person_name': 'Sam', 'percentage': 100.0},
              ],
            },
          ],
          'person_shares': [
            {
              'id': 21,
              'person_name': 'Sam',
              'subtotal': 10.0,
              'tax_share': 1.0,
              'tip_share': 2.0,
              'total': 13.0,
              'paid': false,
            },
          ],
          'payment_methods': [
            {'name': 'Zelle', 'identifier': 'sam-host@example.com'},
            {'name': 'Cash App', 'identifier': '\$hostcash'},
          ],
        });

        await tester.pumpWidget(
          MaterialApp(
            home: LazyBillClaimScreen(
              billId: '42',
              token: 'token',
              apiService: api,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Picking as Sam'), findsOneWidget);
        expect(find.text('Change'), findsOneWidget);
        expect(find.text('View total & pay (\$13.00)'), findsOneWidget);

        await tester.tap(find.text('View total & pay (\$13.00)'));
        await tester.pumpAndSettle();

        expect(find.text('Your total'), findsOneWidget);
        expect(find.text('Zelle'), findsOneWidget);
        expect(find.text('sam-host@example.com'), findsOneWidget);
        expect(find.text('Cash App'), findsOneWidget);
        expect(find.text('\$hostcash'), findsOneWidget);
      },
    );
  });

  group('AssignmentProvider', () {
    test('existing assignments round shares to sum to exact total', () {
      final alice = Person(name: 'Alice', color: Colors.blue);
      final bob = Person(name: 'Bob', color: Colors.green);
      final carol = Person(name: 'Carol', color: Colors.orange);
      final item = BillItem(
        name: 'Shared Platter',
        price: 100.00,
        assignments: {alice: 33.33, bob: 33.33, carol: 33.34},
      );

      final provider = AssignmentProvider(
        participants: [alice, bob, carol],
        items: [item],
        subtotal: 100.00,
        tax: 0.0,
        tipAmount: 0.0,
        total: 100.00,
        tipPercentage: 0.0,
        isCustomTipAmount: false,
      );

      final sumCents = provider.personFinalShares.values.fold<int>(
        0,
        (acc, value) => acc + (value * 100).round(),
      );
      expect(sumCents, 10000);
    });

    test('toggling birthday person recalculates shares when items exist', () {
      final alice = Person(name: 'Alice', color: Colors.blue);
      final bob = Person(name: 'Bob', color: Colors.green);
      final item = BillItem(
        name: 'Steak',
        price: 50.0,
        assignments: {alice: 50.0, bob: 50.0},
      );

      final provider = AssignmentProvider(
        participants: [alice, bob],
        items: [item],
        subtotal: 50.0,
        tax: 5.0,
        tipAmount: 5.0,
        total: 60.0,
        tipPercentage: 10.0,
        isCustomTipAmount: false,
      );

      expect(provider.personFinalShares[alice], closeTo(30.0, 0.01));
      expect(provider.personFinalShares[bob], closeTo(30.0, 0.01));

      provider.toggleBirthdayPerson(alice);
      expect(provider.personFinalShares[alice], 0.0);
      expect(provider.personFinalShares[bob], closeTo(60.0, 0.01));

      provider.toggleBirthdayPerson(alice);
      expect(provider.birthdayPerson, isNull);
      expect(provider.personFinalShares[bob], closeTo(60.0, 0.01));
    });
  });
}
