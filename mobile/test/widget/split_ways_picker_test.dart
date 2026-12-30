import 'package:checks_frontend/widgets/split_ways_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('helpers clamp split ways to 1..50 and format plain labels', () {
    expect(clampSplitWays(0), 1);
    expect(clampSplitWays(-5), 1);
    expect(clampSplitWays(12), 12);
    expect(clampSplitWays(99), 50);

    expect(formatSplitWaysLabel(1), 'Just me');
    expect(formatSplitWaysLabel(3), '3 ways');
    expect(formatSplitWaysLabel(12), '12 ways');

    expect(formatSplitWaysBadge(1), 'Split');
    expect(formatSplitWaysBadge(4), '4 ways');
    expect(formatSplitWaysBadge(10), '10 ways');
  });

  testWidgets('SplitWaysChipRow selects presets and custom counts up to 50', (
    tester,
  ) async {
    int selected = 1;

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              return SplitWaysChipRow(
                value: selected,
                itemName: 'Party bus',
                onChanged: (ways) => setState(() => selected = ways),
              );
            },
          ),
        ),
      ),
    );

    expect(find.text('Just me'), findsOneWidget);
    expect(find.text('6 ways'), findsOneWidget);
    expect(find.text('Custom'), findsOneWidget);

    await tester.tap(find.text('3 ways'));
    await tester.pumpAndSettle();
    expect(selected, 3);

    await tester.tap(find.text('Custom'));
    await tester.pumpAndSettle();
    expect(find.text('Split how many ways?'), findsOneWidget);
    expect(find.text('Party bus'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '12');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(selected, 12);
    expect(find.text('12 ways'), findsOneWidget);

    // Re-open custom and verify values > 50 clamp to 50.
    await tester.tap(find.text('12 ways'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '99');
    await tester.tap(find.text('Apply'));
    await tester.pumpAndSettle();
    expect(selected, 50);
    expect(find.text('50 ways'), findsOneWidget);
  });
}
