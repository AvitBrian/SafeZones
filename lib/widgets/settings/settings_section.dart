import 'package:material_ui/material_ui.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_spacing.dart';
import '../../theme/app_text_styles.dart';
import '../glass.dart';

class SettingsHeader extends StatelessWidget {
  final String title;
  final bool darkMode;

  const SettingsHeader({
    super.key,
    required this.title,
    required this.darkMode,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        left: AppSpacing.xs,
        top: AppSpacing.sm,
        bottom: AppSpacing.sm,
      ),
      child: Semantics(
        header: true,
        child: Text(
          title,
          style: AppTextStyles.label.copyWith(color: AppColors.link(darkMode)),
        ),
      ),
    );
  }
}

class SettingsCard extends StatelessWidget {
  final bool darkMode;
  final Widget child;
  final Color? color;

  const SettingsCard({
    super.key,
    required this.darkMode,
    required this.child,
    this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Glass(
      dark: darkMode,
      radius: AppRadius.panel,
      tint: color,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs),
        child: child,
      ),
    );
  }
}

class SettingsDivider extends StatelessWidget {
  final bool darkMode;

  const SettingsDivider({super.key, required this.darkMode});

  @override
  Widget build(BuildContext context) => Divider(
    height: 1,
    indent: AppSpacing.md,
    endIndent: AppSpacing.md,
    color: AppColors.divider(darkMode),
  );
}

TextStyle settingsTextStyle(bool darkMode) => AppTextStyles.body.copyWith(
  color: AppColors.heading(darkMode),
  fontWeight: FontWeight.w500,
);

TextStyle settingsSubtextStyle(bool darkMode) =>
    AppTextStyles.bodySmall.copyWith(color: AppColors.subtext(darkMode));
