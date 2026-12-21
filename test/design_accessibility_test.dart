// None of these widgets needs Firebase.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_floating_bottom_bar/flutter_floating_bottom_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/services/location_service.dart';
import 'package:safezones/widgets/alert_card.dart';
import 'package:safezones/widgets/location_unavailable.dart';
import 'package:safezones/widgets/alert_carousel.dart';
import 'package:safezones/widgets/map_bottom_bar.dart';
import 'package:safezones/widgets/map_buttons.dart';
import 'package:safezones/widgets/osm_attribution.dart';
import 'package:safezones/widgets/sos_button.dart';
import 'package:safezones/widgets/map_card.dart';
import 'package:safezones/widgets/map_controls.dart';
import 'package:safezones/widgets/notification_manager.dart';

import 'helpers/large_text.dart';

final flag = Zone(
  id: 'flag-near',
  center: north(100),
  type: ZoneType.flag,
  userId: 'user-1',
  dangerTag: 'Natural Hazard',
);

final prediction = Zone(
  id: 'ai-near',
  center: north(200),
  type: ZoneType.flag,
  userId: Zone.aiUserId,
  source: Zone.modelSource,
  dangerTag: 'Assault',
  zoneProbability: 0.8,
  voteIds: {'user-2': 'yes'},
);

void main() {
  for (final theme in themes.entries) {
    testWidgets('map controls, alert row and cards fit at large text '
        '(${theme.key})', (tester) async {
      usePhoneWithLargeText(tester);
      final semantics = tester.ensureSemantics();
      final settings = await loadSettings(darkMode: theme.value);

      await tester.pumpWidget(
        app(
          settings,
          MapBottomBar(
            userLocation: userAt(kigali),
            dangerZones: [flag, prediction],
            onSearch: () {},
            onFlag: () {},
            onSafePlaces: () {},
            onProfile: () {},
            body: Scaffold(
              body: Stack(
                children: [
                  AlertsCarousel(
                    userLocation: userAt(kigali),
                    dangerZones: [flag, prediction],
                    onZoneSelected: (_) {},
                    userId: 'user-1',
                  ),
                  BottomBarBodyPadding(
                    child: MapControls(
                      attribution: const OsmAttribution(),
                      controls: [
                        PredictionsButton(
                          predictionsShown: true,
                          onPressed: () {},
                          dark: theme.value,
                        ),
                        RecenterButton(onPressed: () {}, dark: theme.value),
                      ],
                      sos: SosButton(userLocation: userAt(kigali)),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await expectAccessibleLayout(tester);

      // Icon-only buttons are named for screen readers.
      expect(find.byTooltip(PredictionsButton.label), findsOneWidget);
      expect(find.byTooltip(RecenterButton.label), findsOneWidget);
      expect(find.bySemanticsLabel(SosButton.semanticLabel), findsOneWidget);
      expect(
        find.bySemanticsLabel(RegExp('Alerts: 2 nearby zones')),
        findsOneWidget,
      );
      expect(
        find.bySemanticsLabel(RegExp('OpenStreetMap contributors')),
        findsOneWidget,
      );
      // Each card is one button with its full text.
      expect(find.bySemanticsLabel(RegExp('Tap to')), findsWidgets);

      // The bar's items are named by their tooltips (plus "Tab n of 4").
      for (final name in [
        'Safe places near me',
        'Search a place',
        'Profile',
        'Flag a place where you are',
      ]) {
        expect(
          find.bySemanticsLabel(RegExp('^${RegExp.escape(name)}')),
          findsOneWidget,
        );
      }

      for (final finder in [
        find.byType(PredictionsButton),
        find.byType(RecenterButton),
        find.byType(SosButton),
        find.byType(BottomBarItem).first,
        find.byType(BottomBarItem).last,
      ]) {
        final size = tester.getSize(finder);
        expect(size.width, greaterThanOrEqualTo(48));
        expect(size.height, greaterThanOrEqualTo(48));
      }
      semantics.dispose();
    });
  }

  testWidgets('cards grow with the text size instead of clipping it', (
    tester,
  ) async {
    final heights = <double, double>{};
    for (final scale in [1.0, largeText]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(textScaler: TextScaler.linear(scale)),
          child: Builder(
            builder: (context) {
              heights[scale] = AlertCard.heightFor(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
    }
    expect(heights[largeText]!, greaterThan(heights[1.0]!));
  });

  testWidgets("the alerting zone's card glows and says how to silence it", (
    tester,
  ) async {
    usePhoneWithLargeText(tester);
    final semantics = tester.ensureSemantics();
    final settings = await loadSettings();
    NotificationManager.alertingZone.value = flag.id;
    addTearDown(() => NotificationManager.alertingZone.value = null);
    await tester.pumpWidget(
      app(
        settings,
        Scaffold(
          body: AlertsCarousel(
            userLocation: userAt(kigali),
            dangerZones: [prediction, flag],
            userId: 'user-1',
          ),
        ),
      ),
    );
    await tester.pump();

    await expectAccessibleLayout(tester);
    // The alerting card comes first, even though the prediction is listed
    // first.
    expect(find.text('Tap to silence the alarm'), findsOneWidget);
    expect(tester.widget<MapCard>(find.byType(MapCard).first).glow, isTrue);
    semantics.dispose();
  });

  for (final problem in LocationProblem.values) {
    testWidgets('location page for ${problem.name} is readable on white', (
      tester,
    ) async {
      usePhoneWithLargeText(tester);
      final semantics = tester.ensureSemantics();
      await tester.pumpWidget(
        MaterialApp(
          home: LocationUnavailable(
            problem: problem,
            backgroundColor: Colors.white,
            onRetry: () {},
            onTurnOnTracking: () {},
          ),
        ),
      );

      final title = tester.widget<Text>(find.byType(Text).first);
      expect(title.style?.color, isNot(Colors.white));
      await expectAccessibleLayout(tester);
      semantics.dispose();
    });
  }

  testWidgets('location page buttons call the right action', (tester) async {
    var retries = 0;
    var trackingOn = 0;
    Widget page(LocationProblem problem) => MaterialApp(
      home: LocationUnavailable(
        problem: problem,
        backgroundColor: Colors.white,
        onRetry: () => retries++,
        onTurnOnTracking: () => trackingOn++,
      ),
    );

    await tester.pumpWidget(page(LocationProblem.noFix));
    await tester.tap(find.text('Try again'));
    expect(retries, 1);

    await tester.pumpWidget(page(LocationProblem.trackingOff));
    await tester.tap(find.text('Turn on tracking'));
    expect(trackingOn, 1);
  });
}
