import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:toastification/toastification.dart';

import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';

export 'package:toastification/toastification.dart' show ToastificationType;

/// On the map's chip row: messages from the map, and from the sheets and
/// dialogs over it, start just below the chips, centred over them.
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
  toastification.dismissAll(delayForAnimation: false);
  toastification.show(
    context: context,
    type: type,
    style: ToastificationStyle.fillColored,
    primaryColor: color,
    backgroundColor: color,
    foregroundColor: AppColors.onPrimary,
    margin: EdgeInsets.fromLTRB(
      left - safe.left,
      area.bottom + AppSpacing.sm - safe.top,
      screen.width - left - width - safe.right,
      0,
    ),
    title: Text(message),
    autoCloseDuration: const Duration(seconds: 4),
    showProgressBar: false,
  );
}
