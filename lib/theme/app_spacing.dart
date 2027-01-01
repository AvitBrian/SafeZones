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

  /// Fits "Walk there", so a button keeps its width as its label changes.
  static const double labelledButton = 128;

  /// The sign-in buttons in the app.
  static const double authButton = 52;

  /// The SOS button, the widest in the column of map buttons on the right.
  static const double sosButton = 60;

  /// The glass bar at the top of the pages other than the map.
  static const double topBar = 64;

  /// About 70 characters of body text, for tablets and landscape.
  static const double readableWidth = 600;

  /// The cards and panels of the website's wide layout.
  static const double wideCard = 400;

  static const double authCardWidth = 480;

  /// The website's landing page: two [authCardWidth] columns with room
  /// between them.
  static const double landingWidth = 1200;

  /// Of the website's search results.
  static const double searchResultsHeight = 480;

  static const double onboardingWidth = 520;

  /// The picture of an alert card and of the map item sheet.
  static const double cardPicture = 44;

  /// From this width the website floats its panels over a full map.
  static const double wideLayoutWidth = 960;

  /// The pictures that go with a message, such as on the sign-in card.
  static const double illustration = 200;

  static const double iconSmall = 16;
  static const double icon = 24;
  static const double iconLarge = 32;
}

class AppMotion {
  AppMotion._();

  static const Duration short = Duration(milliseconds: 200);
  static const Duration medium = Duration(milliseconds: 350);
  static const Duration long = Duration(milliseconds: 500);

  /// How far a pulsing ring grows before it fades out.
  static const double pulseScale = 1.6;
}
