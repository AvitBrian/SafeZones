// WCAG AA: 4.5:1 for text.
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
  test('text colours meet 4.5:1 on their backgrounds', () {
    final pairs = {
      'white on danger': (AppColors.onPrimary, AppColors.danger),
      'white on warning': (AppColors.onPrimary, AppColors.warning),
      'white on success': (AppColors.onPrimary, AppColors.success),
      'white on navy': (AppColors.onPrimary, AppColors.primary),
      'muted white on dialogs': (AppColors.onPrimaryMuted, AppColors.chrome),
      'links on dialogs': (AppColors.linkOnDark, AppColors.chrome),
      'danger text on dialogs': (AppColors.dangerOnDark, AppColors.chrome),
      'route chip': (AppColors.onRoute, AppColors.route),
      'landing text over a white map': (
        AppColors.onPrimary,
        Color.alphaBlend(AppColors.mapScrim, Colors.white),
      ),
      for (final dark in [true, false]) ...{
        'text on glass, dark $dark': (
          AppColors.glassText(dark),
          AppColors.glass(dark),
        ),
        'muted text on glass, dark $dark': (
          AppColors.glassMuted(dark),
          AppColors.glass(dark),
        ),
        'links on the page, dark $dark': (
          AppColors.link(dark),
          AppColors.background(dark),
        ),
      },
    };
    final failing = [
      for (final MapEntry(key: name, value: (fg, bg)) in pairs.entries)
        if (contrast(fg, bg) < 4.5) name,
    ];
    expect(failing, isEmpty);
  });
}
