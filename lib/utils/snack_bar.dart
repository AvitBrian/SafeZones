import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/map_surface.dart';

export 'package:toastification/toastification.dart' show ToastificationType;

/// On the map: messages from the map, and from the sheets and dialogs over
/// it, start just below this box, centred in it, a screen edge in from its
/// sides. On phones it is the chip row.
final GlobalKey messageAnchor = GlobalKey();

/// Each message places itself (see [openSnackBar]), so the stack spans the
/// screen with no margin of its own.
const ToastificationConfig messageConfig = ToastificationConfig(
  alignment: Alignment.topCenter,
  itemWidth: double.infinity,
  marginBuilder: _noMargin,
);

EdgeInsetsGeometry _noMargin(BuildContext context, AlignmentGeometry _) =>
    EdgeInsets.zero;

/// The screen's safe area, as the overlay that shows the messages sees it:
/// sheets and dialogs remove it from their own context.
EdgeInsets _safeArea(BuildContext context) =>
    MediaQuery.viewPaddingOf(Overlay.of(context).context);

/// Below [messageAnchor] on the map, else below the page bar, on the page.
Rect _messageArea(BuildContext context) {
  final anchor = messageAnchor.currentContext;
  final route = ModalRoute.of(context);
  if (anchor != null &&
      (route == ModalRoute.of(anchor) || route is PopupRoute)) {
    final box = anchor.findRenderObject()! as RenderBox;
    return box.localToGlobal(Offset.zero) & box.size;
  }
  return Rect.fromLTWH(
    0,
    0,
    MediaQuery.sizeOf(context).width,
    _safeArea(context).top + AppSizes.topBar,
  );
}

/// A new message replaces the one showing.
void openSnackBar(
  BuildContext context,
  String message,
  ToastificationType type,
) {
  final color = switch (type) {
    ToastificationType.success => AppColors.success,
    ToastificationType.warning => AppColors.warning,
    _ => AppColors.danger,
  };
  final area = _messageArea(context);
  final screen = MediaQuery.sizeOf(context);
  // toastification adds the safe area to every margin.
  final safe = _safeArea(context);
  final width = math.min(
    area.width - 2 * AppSpacing.screenEdge,
    AppSizes.wideCard,
  );
  final left = area.left + (area.width - width) / 2;
  final margin = EdgeInsets.fromLTRB(
    left - safe.left,
    area.bottom + AppSpacing.sm - safe.top,
    screen.width - left - width - safe.right,
    0,
  );
  const shown = Duration(seconds: 4);
  toastification.dismissAll(delayForAnimation: false);
  if (!kIsWeb) {
    toastification.show(
      context: context,
      type: type,
      style: ToastificationStyle.fillColored,
      primaryColor: color,
      backgroundColor: color,
      foregroundColor: AppColors.onPrimary,
      margin: margin,
      title: Text(message),
      autoCloseDuration: shown,
      showProgressBar: false,
    );
    return;
  }
  // The built-in message can't be wrapped, and over the website's map it
  // has to be, or the map takes its clicks.
  toastification.showCustom(
    context: context,
    autoCloseDuration: shown,
    builder: (context, item) => Padding(
      padding: margin,
      child: MapSurface(
        color: color,
        radius: AppRadius.card,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.only(
              left: AppSpacing.md,
              right: AppSpacing.xs,
            ),
            child: Row(
              spacing: AppSpacing.sm,
              children: [
                Icon(
                  type == ToastificationType.success
                      ? AppIcons.check
                      : AppIcons.warning,
                  color: AppColors.onPrimary,
                ),
                Expanded(
                  child: Text(
                    message,
                    style: AppTextStyles.bodySmall.copyWith(
                      color: AppColors.onPrimary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Close',
                  color: AppColors.onPrimary,
                  icon: const Icon(AppIcons.close),
                  onPressed: () => toastification.dismiss(item),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
