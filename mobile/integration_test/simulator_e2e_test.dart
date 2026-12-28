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

Future<void> _addParticipant(WidgetTester tester, String name) async {
  final field = find.widgetWithText(TextField, 'Enter name');
  if (field.evaluate().isEmpty) {
    final addPersonBtn = find.text('Add Person');
    if (addPersonBtn.evaluate().isNotEmpty) {
      await tester.tap(addPersonBtn);
      await tester.pumpAndSettle();
    }
  }
  await _pumpUntilFound(tester, find.byType(TextField).first);
  final input =
      find.widgetWithText(TextField, 'Enter name').evaluate().isNotEmpty
          ? find.widgetWithText(TextField, 'Enter name')
          : find.byType(TextField).first;
  await tester.enterText(input, name);
  await tester.pumpAndSettle();
  final addBtn = find.text('Add');
  if (addBtn.evaluate().isNotEmpty) {
    await tester.tap(addBtn.first);
  } else {
    await tester.testTextInput.receiveAction(TextInputAction.done);
  }
  await tester.pumpAndSettle();
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Full end-to-end iOS Simulator smoke test', (tester) async {
    // Start cleanly on first launch so Flow A covers Onboarding too.
    final prefs = PreferencesService();
    await prefs.saveDisplayName('');

    app.main();
    await tester.pumpAndSettle();

    // Flow A: Onboarding (if shown) -> Landing -> Settings & Payment Methods
    final getStarted = find.text('Get Started');
    final quickSplit = find.text('Quick Split');
    final endWait = DateTime.now().add(const Duration(seconds: 8));
    while (DateTime.now().isBefore(endWait) &&
        getStarted.evaluate().isEmpty &&
        quickSplit.evaluate().isEmpty) {
      await tester.pump(const Duration(milliseconds: 250));
    }

    if (getStarted.evaluate().isNotEmpty) {
      final nameField = find.byType(TextField).first;
      await tester.enterText(nameField, 'Alex');
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();

      // Open PaymentMethodSheet during onboarding to verify Continue/Done buttons.
      final addPayBtn = find.widgetWithText(
        FilledButton,
        'Add Payment Methods',
      );
      if (addPayBtn.evaluate().isNotEmpty) {
        await tester.ensureVisible(addPayBtn.first);
        await tester.tap(addPayBtn.first);
        await tester.pumpAndSettle();

        expect(find.text('Continue'), findsOneWidget);
        await tester.tap(find.text('Venmo'));
        await tester.pumpAndSettle();

        final handleField = find.byType(TextField).last;
        await tester.enterText(handleField, '@alex-test');
        await tester.pumpAndSettle();
        await tester.tap(find.text('Done'));
        await tester.pumpAndSettle();

        await tester.tap(find.text('Continue'));
        await tester.pumpAndSettle();
      }

      await tester.ensureVisible(getStarted);
      await tester.tap(getStarted);
      await tester.pumpAndSettle();
    }

    await _pumpUntilFound(tester, find.text('Quick Split'));

    // Open Settings and verify display name persisted + payment methods accessible.
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings'), findsOneWidget);
    expect(find.text('Your Name'), findsOneWidget);
    expect(find.text('Version 2.1.0'), findsOneWidget);

    await tester.tap(find.byType(BackButton).first);
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text('Quick Split'));

    // Flow B: Quick Split itemized dinner bill hitting IEEE-754 cent boundary (14.15 * 3 = 42.45)
    await tester.tap(find.text('Quick Split'));
    await tester.pumpAndSettle();
    await _pumpUntilFound(tester, find.text("Who's splitting this bill?"));

    if (find.text('Alex').evaluate().isEmpty) {
      await _addParticipant(tester, 'Alex');
    }
    if (find.text('Sam').evaluate().isEmpty) {
      await _addParticipant(tester, 'Sam');
    }

    final participantsContinue = find.text('Continue').last;
    await tester.ensureVisible(participantsContinue);
    await tester.tap(participantsContinue);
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

    // All three $14.15 items should be accepted (42.45 == 42.45 without float rejection).
    expect(find.text('Burger'), findsOneWidget);
    expect(find.text('Pasta'), findsOneWidget);
    expect(find.text('Salad'), findsOneWidget);

    final billContinue = find.text('Continue').last;
    await _scrollTo(tester, billContinue);
    await tester.tap(billContinue);
    await tester.pumpAndSettle();

    // Item assignment screen: dismiss first-time tutorial overlay if shown.
    await _pumpUntilFound(
      tester,
      find.text('Tap to split evenly among participants'),
    );
    await tester.pumpAndSettle(const Duration(milliseconds: 300));
    if (find.textContaining('Step 1 of').evaluate().isNotEmpty) {
      final closeBtn = find.byIcon(Icons.close);
      if (closeBtn.evaluate().isNotEmpty) {
        await tester.tap(closeBtn.first);
        await tester.pumpAndSettle();
      }
    }

    // Split all unassigned items evenly among participants, then continue.
    final splitBanner = find.text('Tap to split evenly among participants');
    if (splitBanner.evaluate().isNotEmpty) {
      await tester.tap(splitBanner);
      await tester.pumpAndSettle();
    }
    final summaryContinue = find.text('Continue').last;
    await tester.tap(summaryContinue);
    await tester.pumpAndSettle();

    await _pumpUntilFound(tester, find.byType(BillSummaryScreen));
    expect(find.text('Paid by'), findsWidgets);

    // Return to Landing.
    while (find.text('Quick Split').evaluate().isEmpty &&
        find.byTooltip('Back').evaluate().isNotEmpty) {
      await tester.tap(find.byTooltip('Back').first);
      await tester.pumpAndSettle();
    }
    if (find.text('Quick Split').evaluate().isEmpty) {
      final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
      nav.popUntil((route) => route.isFirst);
      await tester.pumpAndSettle();
    }

    // Flow C: Quick Split 1-tap even split (0 items)
    await _pumpUntilFound(tester, find.text('Quick Split'));
    await tester.tap(find.text('Quick Split'));
    await tester.pumpAndSettle();
    if (find.text('Alex').evaluate().isEmpty) {
      await _addParticipant(tester, 'Alex');
    }
    if (find.text('Sam').evaluate().isEmpty) {
      await _addParticipant(tester, 'Sam');
    } else if (find.byTooltip('Remove Sam').evaluate().isEmpty) {
      await tester.tap(find.text('Sam').first);
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text('Continue').last);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.widgetWithText(TextFormField, 'Subtotal'),
      '30.00',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    final splitEvenlyBtn = find.text('Split Evenly & Continue');
    await _scrollTo(tester, splitEvenlyBtn);
    expect(splitEvenlyBtn, findsOneWidget);
    await tester.tap(splitEvenlyBtn);
    await tester.pumpAndSettle();

    await _pumpUntilFound(tester, find.byType(BillSummaryScreen));
    // Default manual tip is 18% ($30.00 + $5.40 = $35.40 -> $17.70 each).
    expect(find.textContaining('\$17.70'), findsWidgets);

    // Pop back to Landing for Flow D.
    final nav = tester.state<NavigatorState>(find.byType(Navigator).first);
    nav.popUntil((route) => route.isFirst);
    await tester.pumpAndSettle();

    // Flow D: Trip Tabs screen renders cleanly
    await _pumpUntilFound(tester, find.text('Tabs'));
    await tester.tap(find.text('Tabs'));
    await tester.pumpAndSettle();
    expect(find.text('Tabs'), findsWidgets);
  });
}
