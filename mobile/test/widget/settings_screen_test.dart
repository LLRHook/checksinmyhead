import 'package:checks_frontend/config/theme.dart';
import 'package:checks_frontend/screens/settings/settings_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    AppTheme.setPrimaryColor(AppTheme.defaultPrimary);
  });

  tearDown(() {
    AppTheme.setPrimaryColor(AppTheme.defaultPrimary);
  });

  testWidgets(
    'SettingsScreen renders refreshed sections, privacy link arrow, and updates theme color',
    (tester) async {
      await tester.pumpWidget(
        ValueListenableBuilder<Color>(
          valueListenable: AppTheme.primaryColorNotifier,
          builder: (context, _, _) {
            return MaterialApp(
              theme: AppTheme.lightTheme,
              home: const SettingsScreen(),
            );
          },
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Settings'), findsOneWidget);
      expect(find.text('PROFILE'), findsOneWidget);
      expect(find.text('PAYMENT OPTIONS'), findsOneWidget);
      expect(find.text('APP COLOR'), findsOneWidget);
      expect(find.text('Billington Teal'), findsOneWidget);
      expect(find.text('PRIVACY & SUPPORT'), findsOneWidget);
      expect(find.text('Version 2.2.5'), findsOneWidget);

      // Select Pine color preset and confirm theme updates
      final pineSwatch = find.bySemanticsLabel('Pine');
      await tester.ensureVisible(pineSwatch);
      await tester.tap(pineSwatch);
      await tester.pumpAndSettle();
      expect(
        AppTheme.primaryColorNotifier.value.toARGB32(),
        const Color(0xFF2D6A4F).toARGB32(),
      );
      expect(find.text('Pine'), findsOneWidget);

      // Expand Privacy & Data and confirm arrow icon next to privacy policy link
      final privacyTile = find.text('Privacy & Data');
      await tester.ensureVisible(privacyTile);
      await tester.tap(privacyTile);
      await tester.pumpAndSettle();

      expect(find.text('Read the full privacy policy'), findsOneWidget);
      expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);
    },
  );
}
