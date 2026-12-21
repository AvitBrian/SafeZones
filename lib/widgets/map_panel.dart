import 'package:material_ui/material_ui.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The website's version of a bottom sheet: a panel that grows upward out of
/// the card or button it belongs to. Give [left] to line it up with a card's
/// left edge, or [right] to open it beside the buttons on the right.
Future<T?> showMapPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double? left,
  double? right,
  double bottom = AppSpacing.screenEdge,
  double width = 400,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'Close',
    barrierColor: Colors.black26,
    transitionDuration: AppMotion.short,
    pageBuilder: (context, animation, _) {
      final grow = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      return Stack(
        children: [
          Positioned(
            left: left,
            right: left == null ? right ?? AppSpacing.screenEdge : null,
            bottom: bottom,
            width: width,
            child: FadeTransition(
              opacity: grow,
              child: SizeTransition(
                sizeFactor: grow,
                axisAlignment: 1,
                child: Material(
                  color: AppColors.chrome,
                  elevation: 8,
                  clipBehavior: Clip.antiAlias,
                  shape: const RoundedRectangleBorder(
                    borderRadius: AppRadius.panel,
                  ),
                  child: builder(context),
                ),
              ),
            ),
          ),
        ],
      );
    },
    transitionBuilder: (_, __, ___, child) => child,
  );
}
