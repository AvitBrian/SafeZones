import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/screens/onboarding_screen.dart';
import 'package:safezones/theme/app_theme.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'helpers/large_text.dart';

Widget onboarding(VoidCallback onFinished) => MaterialApp(
      theme: AppTheme.build(Brightness.light, appFont: false),
      home: OnboardingScreen(onFinished: onFinished),
    );

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('Next walks through the pages, then Get started finishes',
      (tester) async {
    var finished = false;
    await tester.pumpWidget(onboarding(() => finished = true));
    expect(find.text('See danger before you reach it'), findsOneWidget);
    expect(find.text('1 of 4'), findsOneWidget);

    for (var page = 2; page <= 4; page++) {
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('$page of 4'), findsOneWidget);
    }
    expect(find.text('Help is two taps away'), findsOneWidget);

    await tester.tap(find.text('Get started'));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
    expect(await OnboardingScreen.seen(), isTrue);
  });

  testWidgets('Skip finishes at once', (tester) async {
    var finished = false;
    await tester.pumpWidget(onboarding(() => finished = true));
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();
    expect(finished, isTrue);
  });

  testWidgets('every page fits at large text', (tester) async {
    usePhoneWithLargeText(tester);
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(onboarding(() {}));
    for (var page = 1; page <= 4; page++) {
      await tester.pumpAndSettle();
      await expectAccessibleLayout(tester);
      if (page < 4) await tester.tap(find.text('Next'));
    }
    semantics.dispose();
  });
}
