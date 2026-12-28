import 'package:checks_frontend/models/person.dart';
import 'package:checks_frontend/screens/quick_split/bill_entry/bill_entry_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets(
    'entering subtotal with zero items splits evenly and shows Paid by chips',
    (tester) async {
      SharedPreferences.setMockInitialValues({'display_name': 'Alice'});
      final participants = [
        Person(name: 'Alice', color: Colors.teal),
        Person(name: 'Bob', color: Colors.blue),
        Person(name: 'Cara', color: Colors.orange),
      ];

      await tester.pumpWidget(
        MaterialApp(home: BillEntryScreen(participants: participants)),
      );
      await tester.pumpAndSettle();

      // Enter subtotal = 60.00 in the first currency TextField on BillEntryScreen.
      final fields = find.byType(TextField);
      expect(fields, findsWidgets);
      await tester.enterText(fields.first, '60.00');
      await tester.pumpAndSettle();

      // Select 0% tip (e.g. Uber or hotel expense without tip).
      await tester.scrollUntilVisible(
        find.text('0%'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('0%'));
      await tester.pumpAndSettle();

      await tester.scrollUntilVisible(
        find.text('Split Evenly & Continue'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('Split Evenly & Continue'), findsOneWidget);
      await tester.tap(find.text('Split Evenly & Continue'));
      await tester.pumpAndSettle();

      expect(find.text('Bill Summary'), findsOneWidget);
      expect(find.text('Paid by'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Alice'), findsOneWidget);
      expect(find.widgetWithText(ChoiceChip, 'Bob'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('Cara'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('\$20.00'), findsNWidgets(3));
    },
  );
}
