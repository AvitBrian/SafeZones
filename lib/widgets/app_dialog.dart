import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// Dialogs use the dark theme in both modes, like the glass bars.
Future<T?> showAppDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool dismissible = true,
}) => showDialog<T>(
  context: context,
  barrierDismissible: dismissible,
  builder: (context) => Theme(
    data: AppTheme.chrome(Theme.of(context)),
    child: Builder(builder: builder),
  ),
);
