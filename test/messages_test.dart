import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:safezones/theme/app_spacing.dart';
import 'package:safezones/utils/snack_bar.dart';
import 'package:toastification/toastification.dart';

import 'helpers/messages.dart';

/// A screen whose context shows messages; with [chips], the map's chip row.
Future<BuildContext> screen(WidgetTester tester, {double? chips}) async {
  late BuildContext context;
  await tester.pumpWidget(
    MaterialApp(
      builder: (context, child) =>
          ToastificationConfigProvider(config: messageConfig, child: child!),
      home: Builder(
        builder: (c) {
          context = c;
          return chips == null
              ? const SizedBox()
              : Align(
                  alignment: Alignment.topCenter,
                  child: SizedBox(
                    key: messageAnchor,
                    width: double.infinity,
                    height: chips,
                  ),
                );
        },
      ),
    ),
  );
  return context;
}

void main() {
  testWidgets('on a page, a new message replaces the one under the bar', (
    tester,
  ) async {
    final context = await screen(tester);
    openSnackBar(context, 'Could not save', ToastificationType.error);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Could not save')).dy,
      greaterThan(AppSizes.topBar),
    );

    openSnackBar(context, 'Saved', ToastificationType.success);
    await tester.pumpAndSettle();
    expect(find.text('Could not save'), findsNothing);
    expect(find.text('Saved'), findsOneWidget);

    await waitForMessagesToClose(tester);
    expect(find.text('Saved'), findsNothing);
  });

  testWidgets('a message from a sheet still starts below the page bar', (
    tester,
  ) async {
    // A status bar is in both, and toastification reads viewPadding.
    tester.view.padding = tester.view.viewPadding = const FakeViewPadding(
      top: 150,
    );
    addTearDown(tester.view.reset);
    final context = await screen(tester);
    showModalBottomSheet<void>(
      context: context,
      builder: (sheet) => TextButton(
        onPressed: () =>
            openSnackBar(sheet, 'Saved', ToastificationType.success),
        child: const Text('Save'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    final statusBar = 150 / tester.view.devicePixelRatio;
    final top = tester.getTopLeft(find.text('Saved')).dy;
    expect(top, greaterThan(statusBar + AppSizes.topBar));
    expect(top, lessThan(statusBar + AppSizes.topBar + AppSizes.minTapTarget));
    await waitForMessagesToClose(tester);
  });

  testWidgets('on the map, messages start below the chips', (tester) async {
    final context = await screen(tester, chips: 150);
    openSnackBar(context, 'Saved', ToastificationType.success);
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Saved')).dy, greaterThan(150));
    await waitForMessagesToClose(tester);
  });
}
