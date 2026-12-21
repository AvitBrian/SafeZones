import 'package:material_ui/material_ui.dart';

/// Five clearly separate sizes (32, 20, 16, 14, 12; 11 only for the map
/// attribution and tab labels, 48 only for the website's landing headline).
/// Flutter scales them with the system font size, so layouts holding them
/// must not have fixed heights. The font (Atkinson Hyperlegible Next) keeps
/// look-alikes such as I, l, 1 distinct.
class AppTextStyles {
  AppTextStyles._();

  static const TextStyle hero = TextStyle(
    fontSize: 48,
    fontWeight: FontWeight.w700,
    height: 1.1,
    letterSpacing: -0.5,
  );

  static const TextStyle display = TextStyle(
    fontSize: 32,
    fontWeight: FontWeight.w700,
    height: 1.15,
    letterSpacing: -0.5,
  );

  static const TextStyle title = TextStyle(
    fontSize: 20,
    fontWeight: FontWeight.w600,
    height: 1.25,
    letterSpacing: -0.2,
  );

  static const TextStyle label = TextStyle(
    fontSize: 16,
    fontWeight: FontWeight.w600,
    height: 1.3,
  );

  static const TextStyle body = TextStyle(fontSize: 16, height: 1.5);

  static const TextStyle bodySmall = TextStyle(fontSize: 14, height: 1.45);

  static const TextStyle caption = TextStyle(
    fontSize: 12,
    height: 1.35,
    letterSpacing: 0.1,
  );

  static const TextStyle tab = TextStyle(
    fontSize: 11,
    fontWeight: FontWeight.w600,
    height: 1.2,
    letterSpacing: 0.1,
  );

  static const TextStyle attribution = TextStyle(
    fontSize: 11,
    height: 1.3,
    letterSpacing: 0.1,
  );
}
