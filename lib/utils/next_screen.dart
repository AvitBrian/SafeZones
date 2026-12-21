import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

/// The platform route, for the iOS edge swipe and Android predictive back.
/// The browser shows the page at once: animating it over the map stutters.
void nextScreen(BuildContext context, Widget screen) {
  Navigator.push(
    context,
    kIsWeb
        ? PageRouteBuilder<void>(
            transitionDuration: Duration.zero,
            reverseTransitionDuration: Duration.zero,
            pageBuilder: (_, __, ___) => screen,
          )
        : MaterialPageRoute<void>(builder: (_) => screen),
  );
}
