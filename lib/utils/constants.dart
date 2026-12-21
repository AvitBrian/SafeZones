import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';

/// Older names for theme tokens in `lib/theme/`.
class MyConstants {
  static double screenWidth(BuildContext context) =>
      MediaQuery.of(context).size.width;

  static Color primaryColor = AppColors.primary;
}
