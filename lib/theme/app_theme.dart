import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_icons.dart';
import 'app_spacing.dart';
import 'app_text_styles.dart';

class AppTheme {
  AppTheme._();

  static ThemeData? _light;
  static ThemeData? _dark;

  /// Cached, since the app rebuilds on every setting change.
  static ThemeData light() => _light ??= build(Brightness.light);
  static ThemeData dark() => _dark ??= build(Brightness.dark);

  static ThemeMode modeFor(bool darkMode) =>
      darkMode ? ThemeMode.dark : ThemeMode.light;

  /// Bundled in pubspec.yaml.
  static const String fontFamily = 'AtkinsonHyperlegibleNext';

  /// Maps Material's text roles onto [AppTextStyles] so default widgets match.
  static TextTheme textTheme(TextTheme base) {
    TextStyle? as(TextStyle? role, TextStyle token, [FontWeight? weight]) =>
        role?.merge(token).copyWith(fontWeight: weight ?? token.fontWeight);
    return base.copyWith(
      displayLarge: as(base.displayLarge, AppTextStyles.display),
      displayMedium: as(base.displayMedium, AppTextStyles.display),
      displaySmall: as(base.displaySmall, AppTextStyles.display),
      headlineLarge: as(base.headlineLarge, AppTextStyles.display),
      headlineMedium: as(base.headlineMedium, AppTextStyles.display),
      headlineSmall: as(base.headlineSmall, AppTextStyles.title),
      titleLarge: as(base.titleLarge, AppTextStyles.title),
      titleMedium: as(base.titleMedium, AppTextStyles.body, FontWeight.w500),
      titleSmall: as(base.titleSmall, AppTextStyles.bodySmall, FontWeight.w600),
      bodyLarge: as(base.bodyLarge, AppTextStyles.body),
      bodyMedium: as(base.bodyMedium, AppTextStyles.bodySmall),
      bodySmall: as(base.bodySmall, AppTextStyles.caption),
      labelLarge: as(base.labelLarge, AppTextStyles.label),
      labelMedium: as(base.labelMedium, AppTextStyles.caption, FontWeight.w600),
      labelSmall: as(base.labelSmall, AppTextStyles.tab),
    );
  }

  /// The app's firm corners instead of Material's pill shapes.
  static ThemeData shapes(ThemeData theme) {
    const button = RoundedRectangleBorder(borderRadius: AppRadius.card);
    const size = Size(64, AppSizes.minTapTarget);
    final dark = theme.brightness == Brightness.dark;
    return theme.copyWith(
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(shape: button, minimumSize: size),
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(shape: button, minimumSize: size),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(shape: button, minimumSize: size),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          shape: button,
          foregroundColor: dark ? AppColors.linkOnDark : null,
        ),
      ),
      dialogTheme: DialogThemeData(
        barrierColor: AppColors.scrim,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
        backgroundColor: dark ? AppColors.chrome : null,
        // From the text theme, which carries the app's font.
        titleTextStyle: dark
            ? theme.textTheme.titleLarge?.copyWith(color: AppColors.onPrimary)
            : null,
        contentTextStyle: dark
            ? theme.textTheme.bodyLarge?.copyWith(
                color: AppColors.onPrimaryMuted,
              )
            : null,
      ),
      bottomSheetTheme: const BottomSheetThemeData(
        modalBarrierColor: AppColors.scrim,
        shape: RoundedRectangleBorder(borderRadius: AppRadius.sheet),
        dragHandleColor: AppColors.onPrimaryMuted,
      ),
      chipTheme: theme.chipTheme.copyWith(
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
      ),
      cardTheme: const CardThemeData(
        shape: RoundedRectangleBorder(borderRadius: AppRadius.panel),
      ),
    );
  }

  /// [appFont] false is for widget tests that measure text in the test font.
  static ThemeData build(Brightness brightness, {bool appFont = true}) {
    final dark = brightness == Brightness.dark;
    var scheme = ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      brightness: brightness,
    );
    if (!dark) {
      // Plain surfaces instead of the seed's tinted ones read better in sunlight.
      scheme = scheme.copyWith(
        primary: AppColors.primary,
        onPrimary: AppColors.onPrimary,
        surface: AppColors.backgroundLight,
        onSurface: AppColors.text(false),
        onSurfaceVariant: AppColors.subtext(false),
        surfaceContainerHighest: AppColors.surfaceLight,
      );
    } else {
      // Match the map overlays rather than the seed's near-black.
      scheme = scheme.copyWith(
        surface: AppColors.backgroundDark,
        onSurface: AppColors.text(true),
        onSurfaceVariant: AppColors.subtext(true),
        surfaceContainerHighest: AppColors.surfaceDark,
      );
    }
    final base = ThemeData(
      brightness: brightness,
      useMaterial3: true,
      fontFamily: appFont ? fontFamily : null,
    );
    return shapes(
      ThemeData(
        colorScheme: scheme,
        useMaterial3: true,
        fontFamily: appFont ? fontFamily : null,
        scaffoldBackgroundColor: AppColors.background(dark),
        textTheme: textTheme(base.textTheme),
        primaryTextTheme: textTheme(base.primaryTextTheme),
        // One-line rows stay 48 high, the minimum tap target.
        listTileTheme: const ListTileThemeData(
          visualDensity: VisualDensity(vertical: -2),
        ),
        actionIconTheme: const ActionIconThemeData(
          backButtonIconBuilder: _backIcon,
        ),
      ),
    );
  }

  /// Dialogs, sheets and onboarding use the dark theme in both modes, to
  /// match the dark glass bars.
  static ThemeData chrome(ThemeData current) =>
      current.brightness == Brightness.dark ? current : dark();

  static Widget _backIcon(BuildContext context) => const Icon(AppIcons.back);
}
