import 'package:material_ui/material_ui.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

/// The website's version of a bottom sheet: a panel that grows upward out of
/// the card or button it belongs to, whose left edge is [left].
Future<T?> showMapPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double left = AppSpacing.screenEdge,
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
      final grow =
          CurvedAnimation(parent: animation, curve: Curves.easeOutCubic);
      return Align(
        alignment: Alignment.bottomLeft,
        child: Padding(
          padding: EdgeInsets.only(left: left, bottom: AppSpacing.screenEdge),
          child: FadeTransition(
            opacity: grow,
            child: SizeTransition(
              sizeFactor: grow,
              axisAlignment: 1,
              child: SizedBox(
                width: width,
                child: Material(
                  color: AppColors.chrome,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                      borderRadius: AppRadius.panel,
                      side: BorderSide(color: AppColors.glassBorder(true))),
                  child: builder(context),
                ),
              ),
            ),
          ),
        ),
      );
    },
    transitionBuilder: (_, __, ___, child) => child,
  );
}
