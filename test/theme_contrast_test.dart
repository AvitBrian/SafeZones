// WCAG AA: 4.5:1 for text, 3:1 for large text, icons and map outlines.
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:safezones/theme/app_colors.dart';
import 'package:safezones/theme/app_theme.dart';

/// WCAG contrast ratio of [a] on [b] (alpha blended over [b] first).
double contrast(Color a, Color b) {
  final blended = Color.alphaBlend(a, b);
  final la = blended.computeLuminance();
  final lb = b.computeLuminance();
  final hi = la > lb ? la : lb;
  final lo = la > lb ? lb : la;
  return (hi + 0.05) / (lo + 0.05);
}

const double text = 4.5;
const double graphics = 3.0;

void main() {
  final pairs = <String, (Color, Color, double)>{
    'white on navy': (AppColors.onPrimary, AppColors.primary, text),
    'muted white on navy': (AppColors.onPrimaryMuted, AppColors.primary, text),
    'white on danger (SOS, warning)': (
      AppColors.onPrimary,
      AppColors.danger,
      text,
    ),
    'white on warning': (AppColors.onPrimary, AppColors.warning, text),
    'white on success': (AppColors.onPrimary, AppColors.success, text),
    'danger text on navy': (AppColors.dangerOnDark, AppColors.primary, text),
    'confirm on navy': (AppColors.successOnDark, AppColors.primary, text),
    'cancel on navy': (AppColors.cancelOnDark, AppColors.primary, text),
    'highlight on navy': (AppColors.highlight, AppColors.primary, text),
    'white on the grey dialogs': (AppColors.onPrimary, AppColors.chrome, text),
    'muted white on the grey dialogs': (
      AppColors.onPrimaryMuted,
      AppColors.chrome,
      text,
    ),
    'indigo accent on the grey dialogs': (
      AppColors.linkOnDark,
      AppColors.chrome,
      text,
    ),
    'muted white on raised grey': (
      AppColors.onPrimaryMuted,
      AppColors.chromeRaised,
      text,
    ),
    'danger text on the grey dialogs': (
      AppColors.dangerOnDark,
      AppColors.chrome,
      text,
    ),
    'link on dark background': (
      AppColors.linkOnDark,
      AppColors.backgroundDark,
      text,
    ),
    'link on light background': (
      AppColors.linkOnLight,
      AppColors.backgroundLight,
      text,
    ),
    'input hint on field': (AppColors.inputHint, AppColors.inputFill, text),
    'input text on field': (AppColors.inputText, AppColors.inputFill, text),
    'sun icon on light surface': (
      AppColors.sunOnLight,
      AppColors.surfaceLight,
      graphics,
    ),
  };
  for (final dark in [true, false]) {
    final mode = dark ? 'dark' : 'light';
    pairs['text on $mode surface'] = (
      AppColors.text(dark),
      AppColors.surface(dark),
      text,
    );
    pairs['subtext on $mode surface'] = (
      AppColors.subtext(dark),
      AppColors.surface(dark),
      text,
    );
    pairs['subtext on $mode background'] = (
      AppColors.subtext(dark),
      AppColors.background(dark),
      text,
    );
    pairs['accent on $mode surface'] = (
      AppColors.accent(dark),
      AppColors.surface(dark),
      graphics,
    );
    pairs['danger text on $mode surface'] = (
      AppColors.dangerText(dark),
      AppColors.surface(dark),
      text,
    );
    pairs['link on $mode surface'] = (
      AppColors.link(dark),
      AppColors.surface(dark),
      text,
    );
    pairs['link on $mode background'] = (
      AppColors.link(dark),
      AppColors.background(dark),
      text,
    );
    pairs['text on $mode background'] = (
      AppColors.text(dark),
      AppColors.background(dark),
      text,
    );
    pairs['hint on $mode surface'] = (
      AppColors.hint(dark),
      AppColors.surface(dark),
      text,
    );
    pairs['heading on $mode background'] = (
      AppColors.heading(dark),
      AppColors.background(dark),
      text,
    );
    pairs['heading on $mode surface'] = (
      AppColors.heading(dark),
      AppColors.surface(dark),
      text,
    );
    pairs['$mode field text'] = (
      AppColors.fieldText(dark),
      AppColors.fieldFill(dark),
      text,
    );
    pairs['$mode field hint'] = (
      AppColors.fieldHint(dark),
      AppColors.fieldFill(dark),
      text,
    );
    pairs['$mode field outline on the page'] = (
      AppColors.fieldOutline(dark),
      AppColors.background(dark),
      graphics,
    );
    pairs['$mode button label'] = (
      AppColors.onButton(dark),
      AppColors.buttonFill(dark),
      text,
    );
    pairs['$mode button on the page'] = (
      AppColors.buttonFill(dark),
      AppColors.background(dark),
      graphics,
    );

    final scheme = AppTheme.build(
      dark ? Brightness.dark : Brightness.light,
      appFont: false,
    ).colorScheme;
    pairs['$mode theme: text on surface'] = (
      scheme.onSurface,
      scheme.surface,
      text,
    );
    pairs['$mode theme: secondary text on surface'] = (
      scheme.onSurfaceVariant,
      scheme.surface,
      text,
    );
    pairs['$mode theme: primary on surface (controls)'] = (
      scheme.primary,
      scheme.surface,
      graphics,
    );
    pairs['$mode theme: text on primary'] = (
      scheme.onPrimary,
      scheme.primary,
      text,
    );
  }
  pairs['field outline on the light page'] = (
    AppColors.inputBorderLight,
    AppColors.backgroundLight,
    graphics,
  );

  pairs.forEach((name, pair) {
    final (foreground, background, minimum) = pair;
    test('$name meets ${minimum.toStringAsFixed(1)}:1', () {
      expect(contrast(foreground, background), greaterThanOrEqualTo(minimum));
    });
  });

  test('snack bars swap plain Material colours for accessible ones', () {
    expect(AppColors.snackBackground(Colors.red), AppColors.danger);
    expect(AppColors.snackBackground(Colors.orange), AppColors.warning);
    expect(AppColors.snackBackground(Colors.green), AppColors.success);
    for (final colour in [Colors.red, Colors.orange, Colors.green]) {
      final background = AppColors.snackBackground(colour);
      expect(
        contrast(AppColors.onColor(background), background),
        greaterThanOrEqualTo(text),
      );
    }
  });
}
