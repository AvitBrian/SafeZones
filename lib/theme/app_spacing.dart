import 'package:material_ui/material_ui.dart';

/// 4-point grid; the larger steps stay modest so pages are compact on a phone.
class AppSpacing {
  AppSpacing._();

  static const double xs = 4;
  static const double sm = 8;
  static const double md = 16;
  static const double lg = 20;
  static const double xl = 24;
  static const double xxl = 40;

  /// Side margin of the bars and cards over the map.
  static const double screenEdge = md;

  /// Side margin of every page.
  static const double page = lg;
}

class AppRadius {
  AppRadius._();

  /// Small labels on the map.
  static const BorderRadius tag = BorderRadius.all(Radius.circular(4));

  /// Inputs, chips and small boxes inside cards.
  static const BorderRadius small = BorderRadius.all(Radius.circular(8));

  static const BorderRadius card = BorderRadius.all(Radius.circular(10));

  /// Bars over the map, settings groups and dialogs.
  static const BorderRadius panel = BorderRadius.all(Radius.circular(12));

  static const BorderRadius pill = BorderRadius.all(Radius.circular(999));

  static const BorderRadius sheet = BorderRadius.vertical(
    top: Radius.circular(14),
  );
}

class AppSizes {
  AppSizes._();

  /// 48 dp on Android (Material), above the 44 pt of iOS.
  static const double minTapTarget = 48;

  static const double mapButton = 56;

  /// About 70 characters of body text, for tablets and landscape.
  static const double readableWidth = 600;

  static const double iconSmall = 16;
  static const double icon = 24;
  static const double iconLarge = 32;

  /// Border of navy surfaces.
  static const double hairline = 0.9;
}

class AppMotion {
  AppMotion._();

  static const Duration short = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 350);
  static const Duration long = Duration(milliseconds: 500);
}
