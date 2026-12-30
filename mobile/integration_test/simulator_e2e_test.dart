import 'package:checks_frontend/main.dart' as app;
import 'package:checks_frontend/screens/quick_split/bill_summary/bill_summary_screen.dart';
import 'package:checks_frontend/screens/settings/services/preferences_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

Future<void> _pumpUntilFound(
  WidgetTester tester,
  Finder finder, {
  Duration timeout = const Duration(seconds: 10),
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
  }
  expect(finder, findsWidgets);
}

Future<void> _scrollTo(WidgetTester tester, Finder finder) async {
  if (finder.evaluate().isEmpty) {
    await tester.scrollUntilVisible(
      finder,
      300,
      scrollable: find.byType(Scrollable).first,
    );
  }
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full end-to-end iOS Simulator smoke test (2.2.0)', (tester) async {
    final prefs = PreferencesService();
    await prefs.saveDisplayName('');

    app.main();
    await tester.pumpAndSettle();

    // Flow A: Onboarding (if shown) -> Landing -> Settings (Version 2.2.0)
    final getStarted = find.text('Get Started');
    final splitBill = find.text('Split a Bill');
    final endWait = DateTime.now().add(const Duration(seconds: 8));
    while (DateTime.now().isBefore(endWait) &&
        getStarted.evaluate().isEmpty &&
        splitBill.evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    if (getStarted.evaluate().isNotEmpty) {
      final nameField = find.byType(TextField).first;
      await tester.enterText(nameField, 'Alex');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      await tester.ensureVisible(getStarted);
      await tester.tap(getStarted);
      await tester.pumpAndSettle();
    }

    await _pumpUntilFound(tester, find.text('Split a Bill'));
    expect(find.text('I\'ll split it myself'), findsOneWidget);
    expect(find.text('Trips'), findsOneWidget);

    // Open Settings and verify Version 2.2.0
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.textContaining('Version 2.2.'), findsOneWidget);

    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Split a Bill'));

    // Flow B: Lazy-first Split a Bill (no upfront roster!) -> itemized bill with ÷2 spot
    await tester.tap(find.text('Split a Bill'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Enter Bill Details'));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subtotal'),
      '42.45',
    );
    await tester.enterText(find.widgetWithText(TextFormField, 'Tax'), '3.82');
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final itemNameField = find.widgetWithText(TextFormField, 'Item name');
    final itemPriceField = find.widgetWithText(TextFormField, 'Item price');
    for (final itemName in ['Burger', 'Pasta', 'Salad']) {
      await _scrollTo(tester, itemNameField);
      await tester.enterText(itemNameField, itemName);
      await tester.enterText(itemPriceField, '14.15');
      await tester.pumpAndSettle();
      final addItemBtn = find.widgetWithIcon(ElevatedButton, Icons.add).first;
      await tester.ensureVisible(addItemBtn);
      await tester.tap(addItemBtn);
      await tester.pumpAndSettle();
    }

    // Set first item split count via sheet: Split -> 2 ways
    final spotBtn = find.text('Split');
    if (spotBtn.evaluate().isNotEmpty) {
      await tester.ensureVisible(spotBtn.first);
      await tester.tap(spotBtn.first);
      await tester.pumpAndSettle();
      final twoWays = find.text('2 ways');
      if (twoWays.evaluate().isNotEmpty) {
        await tester.tap(twoWays.first);
        await tester.pumpAndSettle();
        expect(find.text('2 ways'), findsWidgets);
      }
    }

    await _scrollTo(tester, find.text('Continue'));
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();

    await _pumpUntilFound(tester, find.byType(BillSummaryScreen));
    expect(find.text('What did you have?'), findsOneWidget);
    expect(find.text('Bill title (optional)'), findsOneWidget);
    expect(find.text('Create Link'), findsOneWidget);

    // Pop back to Landing for Flow C (items-first auto-subtotal + no-subtotal gate removed!).
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();

    await _pumpUntilFound(tester, find.text('Split a Bill'));
    await tester.tap(find.text('Split a Bill'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Enter Bill Details'));

    final itemName2 = find.widgetWithText(TextFormField, 'Item name');
    final itemPrice2 = find.widgetWithText(TextFormField, 'Item price');
    await _scrollTo(tester, itemName2);
    await tester.enterText(itemName2, 'Tacos');
    await tester.enterText(itemPrice2, '12.00');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithIcon(ElevatedButton, Icons.add).first);
    await tester.pumpAndSettle();

    await tester.enterText(itemName2, 'Horchata');
    await tester.enterText(itemPrice2, '4.50');
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithIcon(ElevatedButton, Icons.add).first);
    await tester.pumpAndSettle();

    expect(find.text('Tacos'), findsOneWidget);
    expect(find.text('Horchata'), findsOneWidget);
    await _scrollTo(tester, find.text('Continue'));
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.byType(BillSummaryScreen));

    // Pop back to Landing for Flow D (0-item Uber + ÷3 + 1-tap No tip 0%).
    final nav1 = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav1.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();

    // Flow D: 0-item flat Uber expense with 3 ways and No tip (0%)
    await _pumpUntilFound(tester, find.text('Split a Bill'));
    await tester.tap(find.text('Split a Bill'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Enter Bill Details'));

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subtotal'),
      '45.00',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();

    final div3 = find.text('3 ways');
    await _scrollTo(tester, div3);
    await tester.tap(div3);
    await tester.pumpAndSettle();

    final noTipChip = find.text('No tip (0%)');
    await tester.ensureVisible(noTipChip);
    await tester.tap(noTipChip);
    await tester.pumpAndSettle();

    final splitContinue = find.text('Split Evenly & Continue');
    await _scrollTo(tester, splitContinue);
    await tester.tap(splitContinue);
    await tester.pumpAndSettle();

    await _pumpUntilFound(tester, find.byType(BillSummaryScreen));
    expect(find.textContaining('1/3 spot'), findsWidgets);
    expect(find.textContaining('\$15.00'), findsWidgets);

    // Pop back to Landing for Flow E.
    final nav2 = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav2.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();

    // Flow E: Trips screen renders cleanly and opens New Trip currency sheet
    await _pumpUntilFound(tester, find.text('Trips'));
    await tester.tap(find.text('Trips'));
    await tester.pumpAndSettle();
    expect(find.text('New Trip'), findsOneWidget);

    await tester.tap(find.text('New Trip'));
    await tester.pumpAndSettle();
    expect(find.text('Create New Trip'), findsOneWidget);
    expect(find.text('CHF'), findsOneWidget);
    expect(find.text('JPY'), findsOneWidget);
    expect(find.text('PEN'), findsOneWidget);
  });
}
