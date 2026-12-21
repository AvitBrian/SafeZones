import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/pages/settings_page.dart';
import 'package:safezones/pages/sign_in.dart';

import 'helpers/large_text.dart';

void main() {
  testWidgets('settings fit at large text in both themes', (tester) async {
    // Tall enough that the whole list is built.
    usePhoneWithLargeText(tester, height: 2000);
    final semantics = tester.ensureSemantics();
    final settings = await loadSettings();

    for (final dark in [true, false]) {
      await settings.setDarkMode(dark);
      await tester.pumpWidget(app(settings, const SettingsPage()));
      await tester.pumpAndSettle();
      await expectAccessibleLayout(tester);
    }
    semantics.dispose();
  });

  for (final theme in themes.entries) {
    testWidgets('sign-in form fits at large text (${theme.key})', (
      tester,
    ) async {
      // Tall enough that the whole form is on screen.
      usePhoneWithLargeText(tester, height: 1400);
      final semantics = tester.ensureSemantics();
      final settings = await loadSettings(darkMode: theme.value);
      await tester.pumpWidget(
        app(
          settings,
          const Scaffold(body: SingleChildScrollView(child: SignInForm())),
        ),
      );
      await tester.pump();

      await expectAccessibleLayout(tester);
      expect(find.bySemanticsLabel('Sign in with Google'), findsOneWidget);
      semantics.dispose();
    });
  }
}
