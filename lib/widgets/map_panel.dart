import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:pointer_interceptor/pointer_interceptor.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_theme.dart';
import '../utils/wide_layout.dart';
import 'glass.dart';

/// The website's version of a bottom sheet: a panel that grows upward out of
/// the card or button it belongs to. Give [left] to line it up with a card's
/// left edge, or [right] to open it beside the buttons on the right.
Future<T?> showMapPanel<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  double? left,
  double? right,
  double bottom = AppSpacing.screenEdge,
  double width = AppSizes.wideCard,
  bool dismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: dismissible,
    barrierLabel: 'Close',
    barrierColor: AppColors.scrim,
    pageBuilder: (context, animation, _) {
      final grow = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
      );
      // Covers the screen, so the map under the scrim takes no clicks either;
      // the clear barrier takes the clicks outside the panel.
      return PointerInterceptor(
        child: Stack(
          children: [
            ModalBarrier(dismissible: dismissible),
            Positioned(
              left: left,
              right: left == null ? right ?? AppSpacing.screenEdge : null,
              bottom: bottom,
              width: width,
              child: FadeTransition(
                opacity: grow,
                child: SizeTransition(
                  sizeFactor: grow,
                  alignment: AlignmentDirectional.bottomStart,
                  // Dark like the panel, whatever the app's theme.
                  child: Theme(
                    data: AppTheme.chrome(Theme.of(context)),
                    child: Material(
                      color: AppColors.chrome,
                      elevation: 8,
                      clipBehavior: Clip.antiAlias,
                      shape: const RoundedRectangleBorder(
                        borderRadius: AppRadius.panel,
                      ),
                      child: Builder(builder: builder),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    },
    transitionBuilder: (_, __, ___, child) => child,
  );
}

/// Glass floating above the bottom of the phone screen; on the website's
/// wide layout, a panel beside the buttons on the right.
Future<T?> showMapSheet<T>(
  BuildContext context, {
  required bool dark,
  required WidgetBuilder builder,
  bool dismissible = true,
}) {
  if (wideLayout(MediaQuery.sizeOf(context))) {
    return showMapPanel<T>(
      context,
      right: AppSpacing.screenEdge + AppSizes.minTapTarget + AppSpacing.md,
      bottom: AppSpacing.xxl,
      dismissible: dismissible,
      builder: builder,
    );
  }
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: true,
    isDismissible: dismissible,
    enableDrag: dismissible,
    showDragHandle: dismissible,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.7,
    ),
    builder: (context) => Padding(
      padding: EdgeInsets.fromLTRB(
        AppSpacing.screenEdge,
        0,
        AppSpacing.screenEdge,
        AppSpacing.sm + MediaQuery.paddingOf(context).bottom,
      ),
      child: PointerInterceptor(
        intercepting: kIsWeb,
        // Solid on the website, where the glass would be see-through.
        child: Glass(
          dark: dark,
          tint: kIsWeb ? AppColors.surface(dark) : null,
          child: builder(context),
        ),
      ),
    ),
  );
}
