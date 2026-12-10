import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';

void openSnackBar(context, snackMessage, color) {
  final background = AppColors.snackBackground(color as Color);
  final foreground = AppColors.onColor(background);
  ScaffoldMessenger.of(context).showSnackBar(SnackBar(
    backgroundColor: background,
    behavior: SnackBarBehavior.floating,
    // Since Flutter 3.38 a snack bar with an action stays until tapped.
    persist: false,
    action: SnackBarAction(
      label: "OK",
      textColor: foreground,
      onPressed: () {},
    ),
    content: Text(
      snackMessage,
      style: AppTextStyles.bodySmall.copyWith(color: foreground),
    ),
  ));
}
