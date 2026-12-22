import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/theme/app_colors.dart';

/// WCAG contrast ratio of [a] on [b] (alpha blended over [b] first).
double contrast(Color a, Color b) {
  final la = Color.alphaBlend(a, b).computeLuminance();
  final lb = b.computeLuminance();
  return (la > lb ? la + 0.05 : lb + 0.05) / (la > lb ? lb + 0.05 : la + 0.05);
}

void main() {
  test('colours meet WCAG AA on their backgrounds', () {
    const text = 4.5;
    // Non-text parts, such as a field against its panel.
    const shape = 3.0;
    final pairs = {
      'white on danger': (AppColors.onPrimary, AppColors.danger, text),
      'white on warning': (AppColors.onPrimary, AppColors.warning, text),
      'white on success': (AppColors.onPrimary, AppColors.success, text),
      'white on navy': (AppColors.onPrimary, AppColors.primary, text),
      'muted white on dialogs': (
        AppColors.onPrimaryMuted,
        AppColors.chrome,
        text,
      ),
      'links on dialogs': (AppColors.linkOnDark, AppColors.chrome, text),
      'danger text on dialogs': (
        AppColors.dangerOnDark,
        AppColors.chrome,
        text,
      ),
      'route chip': (AppColors.onRoute, AppColors.route, text),
      'landing text over a white map': (
        AppColors.onPrimary,
        Color.alphaBlend(AppColors.mapScrim, Colors.white),
        text,
      ),
      'hints in the website fields': (
        AppColors.fieldHint(false),
        AppColors.fieldFill(false),
        text,
      ),
      'website fields on the panel': (
        AppColors.fieldFill(false),
        AppColors.chrome,
        shape,
      ),
      for (final dark in [true, false]) ...{
        'text on glass, dark $dark': (
          AppColors.glassText(dark),
          AppColors.glass(dark),
          text,
        ),
        'muted text on glass, dark $dark': (
          AppColors.glassMuted(dark),
          AppColors.glass(dark),
          text,
        ),
        'links on the page, dark $dark': (
          AppColors.link(dark),
          AppColors.background(dark),
          text,
        ),
      },
    };
    final failing = [
      for (final MapEntry(key: name, value: (fg, bg, least)) in pairs.entries)
        if (contrast(fg, bg) < least) name,
    ];
    expect(failing, isEmpty);
  });
}
