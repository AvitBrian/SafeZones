import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/zone_model.dart';
import '../providers/map_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../utils/snack_bar.dart';
import 'app_dialog.dart';

String? placedAgo(DateTime? createdAt, DateTime now) {
  if (createdAt == null) return null;
  final days = DateUtils.dateOnly(now)
      .difference(DateUtils.dateOnly(createdAt))
      .inDays;
  if (days <= 0) return 'Placed today';
  if (days == 1) return 'Placed yesterday';
  return 'Placed $days days ago';
}

Future<void> showRemoveFlagDialog(BuildContext context, Zone zone) {
  final placed = placedAgo(zone.createdAt, DateTime.now());
  return showAppDialog(
    context,
    builder: (dialogContext) => _RemoveDialog(
      title: 'Your ${zone.dangerTag ?? 'danger'} flag',
      message: [
        if (placed != null) '$placed.',
        'Remove it if it was a mistake or the danger has passed. '
            'It will no longer show on the map for anyone.',
      ].join(' '),
      confirmLabel: 'Remove flag',
      onConfirm: () async {
        await context.read<MapProvider>().removeFlag(zone.id);
        return 'Flag removed';
      },
      snackContext: context,
    ),
  );
}

Future<void> showRemoveAllFlagsDialog(BuildContext context, String userId) {
  return showAppDialog(
    context,
    builder: (dialogContext) => _RemoveDialog(
      title: 'Remove all your flags?',
      message:
          'Every flag you have placed will stop showing on the map '
          'for everyone. This can\'t be undone in the app.',
      confirmLabel: 'Remove all',
      onConfirm: () async {
        final removed = await context.read<MapProvider>().removeAllFlagsOf(
          userId,
        );
        return switch (removed) {
          0 => 'You have no flags to remove',
          1 => '1 flag removed',
          _ => '$removed flags removed',
        };
      },
      snackContext: context,
    ),
  );
}

class _RemoveDialog extends StatefulWidget {
  final String title;
  final String message;
  final String confirmLabel;
  final Future<String> Function() onConfirm;

  /// Below the page's Scaffold, so the snack bar outlives the dialog.
  final BuildContext snackContext;

  const _RemoveDialog({
    required this.title,
    required this.message,
    required this.confirmLabel,
    required this.onConfirm,
    required this.snackContext,
  });

  @override
  State<_RemoveDialog> createState() => _RemoveDialogState();
}

class _RemoveDialogState extends State<_RemoveDialog> {
  bool _working = false;

  Future<void> _confirm() async {
    HapticFeedback.mediumImpact();
    setState(() => _working = true);
    String message;
    ToastificationType type;
    try {
      message = await widget.onConfirm();
      type = ToastificationType.success;
    } catch (e) {
      debugPrint('Removing flags failed: $e');
      message = 'Could not remove. Check your connection and try again.';
      type = ToastificationType.error;
    }
    if (mounted) Navigator.of(context).pop();
    if (widget.snackContext.mounted) {
      openSnackBar(widget.snackContext, message, type);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: Text(widget.message),
      actions: [
        TextButton(
          onPressed: _working ? null : () => Navigator.of(context).pop(),
          child: const Text('Keep'),
        ),
        TextButton(
          onPressed: _working ? null : _confirm,
          child: _working
              ? const SizedBox.square(
                  dimension: AppSizes.icon,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppColors.onPrimary,
                  ),
                )
              : Text(
                  widget.confirmLabel,
                  style: const TextStyle(color: AppColors.dangerOnDark),
                ),
        ),
      ],
    );
  }
}
