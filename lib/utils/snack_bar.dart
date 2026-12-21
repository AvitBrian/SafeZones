import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../screens/map_screen.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../widgets/top_panel.dart';

OverlayEntry? _shown;

/// Shows [message] at a fixed place under the top bar, whatever its height:
/// on the website it sits in the top bar, in the column of the route bar.
void openSnackBar(BuildContext context, String message, Color color) {
  void hide(OverlayEntry? entry) {
    if (entry == null || _shown != entry) return;
    _shown = null;
    entry.remove();
    entry.dispose();
  }

  hide(_shown);
  late final OverlayEntry entry;
  void close() => hide(entry);

  entry = OverlayEntry(
    builder: (context) =>
        _Message(message: message, color: color, onClose: close),
  );
  _shown = entry;
  Overlay.of(context, rootOverlay: true).insert(entry);
}

class _Message extends StatefulWidget {
  final String message;
  final Color color;
  final VoidCallback onClose;

  const _Message({
    required this.message,
    required this.color,
    required this.onClose,
  });

  @override
  State<_Message> createState() => _MessageState();
}

class _MessageState extends State<_Message> {
  late final Timer _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer(const Duration(seconds: 4), widget.onClose);
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final m = MediaQuery.of(context);
    var top = m.padding.top + TopBar.contentHeight + AppSpacing.sm;
    var left = AppSpacing.screenEdge;
    var width = m.size.width - 2 * AppSpacing.screenEdge;
    if (MapScreen.wideLayout(m.size)) {
      const column = MapScreen.wideCardWidth + 2 * AppSpacing.screenEdge;
      const buttons = 2 * AppSizes.minTapTarget + AppSpacing.sm + AppSpacing.md;
      final center = (column + m.size.width) / 2;
      final half = [
        260.0,
        center - column,
        m.size.width - AppSpacing.screenEdge - buttons - center,
      ].reduce(math.min);
      top = m.padding.top + AppSpacing.sm;
      left = center - half;
      width = 2 * half;
    }
    final background = AppColors.snackBackground(widget.color);
    final foreground = AppColors.onColor(background);
    return Positioned(
      top: top,
      left: left,
      width: width,
      child: Material(
        color: background,
        elevation: 4,
        shape: const RoundedRectangleBorder(borderRadius: AppRadius.panel),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.minTapTarget),
          child: Padding(
            padding: const EdgeInsets.only(left: AppSpacing.md),
            child: Row(
              children: [
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      vertical: AppSpacing.sm,
                    ),
                    child: Text(
                      widget.message,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: foreground,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: widget.onClose,
                  child: Text('OK', style: TextStyle(color: foreground)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
