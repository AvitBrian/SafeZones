import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../theme/app_spacing.dart';

const Duration _defaultDuration = AppMotion.medium;

enum ScreenTransition {
  fade,
  slideRightToLeft,
  slideLeftToRight,
  slideFade,
  scale,
  rotate,
}

RouteTransitionsBuilder slideRightToLeft = (context, animation, _, child) {
  final offsetTween = Tween<Offset>(
    begin: const Offset(1, 0),
    end: Offset.zero,
  );
  return SlideTransition(
    position: animation
        .drive(CurveTween(curve: Curves.easeInOut))
        .drive(offsetTween),
    child: child,
  );
};

RouteTransitionsBuilder slideLeftToRight = (context, animation, _, child) {
  final offsetTween = Tween<Offset>(
    begin: const Offset(-1, 0),
    end: Offset.zero,
  );
  return SlideTransition(
    position: animation
        .drive(CurveTween(curve: Curves.easeInOut))
        .drive(offsetTween),
    child: child,
  );
};

RouteTransitionsBuilder slideFadeFromBottom = (context, animation, _, child) {
  final slideTween = Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero);
  final fadeTween = Tween<double>(begin: 0.0, end: 1.0);
  return SlideTransition(
    position: animation
        .drive(CurveTween(curve: Curves.easeOut))
        .drive(slideTween),
    child: FadeTransition(
      opacity: animation
          .drive(CurveTween(curve: Curves.easeIn))
          .drive(fadeTween),
      child: child,
    ),
  );
};

RouteTransitionsBuilder scaleIn = (context, animation, _, child) {
  return ScaleTransition(
    scale: animation.drive(CurveTween(curve: Curves.fastOutSlowIn)),
    child: child,
  );
};

RouteTransitionsBuilder rotateFade = (context, animation, _, child) {
  return RotationTransition(
    turns: animation,
    child: FadeTransition(opacity: animation, child: child),
  );
};

RouteTransitionsBuilder fadeIn = (context, animation, _, child) {
  return FadeTransition(opacity: animation, child: child);
};

RouteTransitionsBuilder _getTransitionBuilder(ScreenTransition? transition) {
  switch (transition) {
    case ScreenTransition.slideRightToLeft:
      return slideRightToLeft;
    case ScreenTransition.slideLeftToRight:
      return slideLeftToRight;
    case ScreenTransition.slideFade:
      return slideFadeFromBottom;
    case ScreenTransition.scale:
      return scaleIn;
    case ScreenTransition.rotate:
      return rotateFade;
    case ScreenTransition.fade:
    default:
      return fadeIn;
  }
}

/// Sideways slides use the platform route, for the iOS edge swipe and
/// Android predictive back.
Route<void> _route(Widget screen, ScreenTransition? transition) {
  // In the browser, animating a page over the map makes it stutter, and
  // websites switch pages at once anyway.
  if (kIsWeb) {
    return PageRouteBuilder<void>(
      transitionDuration: Duration.zero,
      reverseTransitionDuration: Duration.zero,
      pageBuilder: (_, __, ___) => screen,
    );
  }
  if (transition == null ||
      transition == ScreenTransition.slideRightToLeft ||
      transition == ScreenTransition.slideLeftToRight) {
    return MaterialPageRoute<void>(builder: (_) => screen);
  }
  return PageRouteBuilder<void>(
    transitionDuration: _defaultDuration,
    pageBuilder: (_, __, ___) => screen,
    transitionsBuilder: _getTransitionBuilder(transition),
  );
}

void nextScreen(
  BuildContext context,
  Widget screen, {
  ScreenTransition? transition,
}) {
  Navigator.push(context, _route(screen, transition));
}

void nextScreenReplacement(
  BuildContext context,
  Widget screen, {
  ScreenTransition? transition,
}) {
  Navigator.pushReplacement(context, _route(screen, transition));
}
