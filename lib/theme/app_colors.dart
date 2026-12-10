import 'package:material_ui/material_ui.dart';

/// Every colour the app uses; `MyConstants` reads from here too. Ratios in
/// the comments are WCAG AA checks (4.5:1 text, 3:1 large text and icons).
class AppColors {
  AppColors._();

  /// White on it: 11.9:1.
  static const Color primary = Color(0xFF202E80);

  /// Predictions button while predictions are shown.
  static const Color primaryActive = Color(0xFF202ECE);

  static const Color secondary = Color(0xFF110863);

  static const Color onPrimary = Colors.white;

  /// 6.6:1 on [primary].
  static const Color onPrimaryMuted = Color(0xB3FFFFFF);

  /// Same grey as the dark glass bars. White on it: 16.9:1.
  static const Color chrome = Color(0xFF1C1D24);

  static const Color chromeRaised = Color(0xFF272935);

  static const Color backgroundDark = Color(0xFF121318);
  static const Color surfaceDark = chrome;
  static const Color backgroundLight = Color(0xFFFFFFFF);
  static const Color surfaceLight = Color(0xFFEEF0F9);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color background(bool dark) =>
      dark ? backgroundDark : backgroundLight;
  static Color surface(bool dark) => dark ? surfaceDark : surfaceLight;

  static Color text(bool dark) => dark ? Colors.white : Colors.black87;

  /// 17:1 on white, 14.9:1 on the light surface.
  static Color heading(bool dark) => dark ? Colors.white : secondary;

  static Color divider(bool dark) =>
      dark ? const Color(0x1FFFFFFF) : const Color(0xFFD7DBEF);

  static Color fieldFill(bool dark) => surface(dark);
  static Color fieldText(bool dark) => heading(dark);

  /// 8.5:1 on the indigo field, 5.9:1 on the light one.
  static Color fieldHint(bool dark) =>
      dark ? onPrimaryMuted : const Color(0xFF545A78);

  /// 3.5:1 on navy, 3.7:1 on white.
  static Color fieldOutline(bool dark) =>
      dark ? const Color(0xFF7986CB) : const Color(0xFF7C83AD);

  /// 6.8:1 on navy, 11.9:1 on white.
  static Color buttonFill(bool dark) => dark ? linkOnDark : primary;
  static Color onButton(bool dark) => dark ? secondary : onPrimary;

  /// 8.5:1 on the dark surface, 5.9:1 on the light one.
  static Color subtext(bool dark) =>
      dark ? Colors.white70 : const Color(0xFF5C5C5C);

  static Color hint(bool dark) =>
      dark ? const Color(0xFF9E9E9E) : const Color(0xFF666666);

  /// 4.8:1 on the navy page, 6.8:1 on the indigo surface, 7.7:1 on white.
  static const Color linkOnDark = Color(0xFF8C9EFF);
  static const Color linkOnLight = Color(0xFF3949AB);
  static Color link(bool dark) => dark ? linkOnDark : linkOnLight;

  /// 6.8:1 on the dark surface, 10.5:1 on the light one.
  static Color accent(bool dark) => dark ? linkOnDark : primary;

  /// White on it: 5.0:1.
  static const Color danger = Color(0xFFD32F2F);

  /// 5.2:1 on navy.
  static const Color dangerOnDark = Color(0xFFFF8A80);

  /// 5.2:1 on light surfaces.
  static const Color dangerOnLight = Color(0xFFC62828);
  static Color dangerText(bool dark) => dark ? dangerOnDark : dangerOnLight;

  /// White on it: 5.0:1.
  static const Color warning = Color(0xFFB45309);

  /// White on it: 5.1:1.
  static const Color success = Color(0xFF2E7D32);

  /// 8.3:1 on navy.
  static const Color successOnDark = Color(0xFF69F0AE);

  /// 6.5:1 on navy.
  static const Color cancelOnDark = Color(0xFFFFAB91);

  /// 7.3:1 on navy.
  static const Color highlight = Color(0xFFFFC107);

  /// 3.7:1 on the light surface.
  static const Color sunOnLight = Color(0xFFB26A00);

  /// Drawn as unoutlined rings (see `ZoneMapItems.circlesFor`).
  static const Color zoneFill = Colors.redAccent;

  static Color glass(bool dark) =>
      dark ? const Color(0xCC1C1D24) : const Color(0xD9FFFFFF);
  /// Lighter than [glass], since Liquid Glass also frosts what is behind.
  static Color liquidTint(bool dark) =>
      dark ? const Color(0xA6161820) : const Color(0xA6FFFFFF);
  static Color glassBorder(bool dark) =>
      dark ? const Color(0x26FFFFFF) : const Color(0x14000000);

  /// 14:1 or more on either glass.
  static Color glassText(bool dark) => dark ? Colors.white : secondary;

  /// 6.9:1 on light glass, 9:1 on dark glass.
  static Color glassMuted(bool dark) =>
      dark ? const Color(0xC7FFFFFF) : const Color(0xFF545A78);

  static Color glassAccent(bool dark) => dark ? linkOnDark : primary;

  /// Amber, quieter than the red of reported danger.
  static const Color hazard = highlight;

  /// Walking route and its chip; reads on both the light and dark maps.
  static const Color route = Color(0xFF2EE59D);
  static const Color onRoute = Color(0xFF06291B);

  static const Color scrim = secondary;

  static const Color loadingBarrier = Color(0xE6000000);

  static const Color inputFill = Color(0xFFEEEEEE);
  static const Color inputText = secondary;

  /// 5.3:1 on [inputFill].
  static const Color inputHint = Color(0xFF616161);

  /// 3.3:1 on white.
  static const Color inputBorderLight = Color(0xFF8E8E8E);

  /// Plain Material red, orange and green fail AA with white text.
  static Color snackBackground(Color requested) {
    final argb = requested.toARGB32();
    if (argb == Colors.red.toARGB32()) return danger;
    if (argb == Colors.orange.toARGB32()) return warning;
    if (argb == Colors.green.toARGB32()) return success;
    return requested;
  }

  static Color onColor(Color background) =>
      ThemeData.estimateBrightnessForColor(background) == Brightness.dark
          ? Colors.white
          : Colors.black;
}
