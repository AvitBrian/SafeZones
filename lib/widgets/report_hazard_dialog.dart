import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/hazard.dart';
import '../providers/map_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/snack_bar.dart';
import 'app_dialog.dart';

/// Stored as [code] in `hazardReports`.
enum HazardReportReason {
  missing('missing', 'It isn\'t there'),
  wrongPlace('wrong_place', 'It\'s in the wrong place'),
  notDangerous('not_dangerous', 'It isn\'t dangerous'),
  other('other', 'Something else');

  final String code;
  final String label;
  const HazardReportReason(this.code, this.label);
}

Future<void> showReportHazardDialog(
  BuildContext context,
  Hazard hazard,
  String uid,
) => showAppDialog(
  context,
  builder: (_) =>
      _ReportDialog(hazard: hazard, uid: uid, snackContext: context),
);

class _ReportDialog extends StatefulWidget {
  final Hazard hazard;
  final String uid;

  /// Below the page's Scaffold, so the message outlives the dialog.
  final BuildContext snackContext;

  const _ReportDialog({
    required this.hazard,
    required this.uid,
    required this.snackContext,
  });

  @override
  State<_ReportDialog> createState() => _ReportDialogState();
}

class _ReportDialogState extends State<_ReportDialog> {
  final _note = TextEditingController();
  var _reason = HazardReportReason.missing;
  bool _sending = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() => _sending = true);
    var sent = true;
    try {
      await context.read<MapProvider>().reportHazard(
        widget.hazard,
        widget.uid,
        _reason.code,
        _note.text.trim(),
      );
    } catch (e) {
      debugPrint('Hazard report failed: $e');
      sent = false;
    }
    if (mounted) Navigator.of(context).pop();
    if (widget.snackContext.mounted) {
      openSnackBar(
        widget.snackContext,
        sent
            ? 'Thanks, we\'ll check it'
            : 'Could not send the report. Check your connection and try '
                  'again.',
        sent ? ToastificationType.success : ToastificationType.error,
      );
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text('What\'s wrong with "${widget.hazard.title}"?'),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'It\'s hidden for you right away. Others still see it until '
            'it\'s checked.',
            style: AppTextStyles.bodySmall.copyWith(
              color: AppColors.onPrimaryMuted,
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          RadioGroup<HazardReportReason>(
            groupValue: _reason,
            onChanged: (value) {
              if (value != null && !_sending) setState(() => _reason = value);
            },
            child: Column(
              children: [
                for (final reason in HazardReportReason.values)
                  RadioListTile<HazardReportReason>(
                    contentPadding: EdgeInsets.zero,
                    title: Text(
                      reason.label,
                      style: const TextStyle(color: AppColors.onPrimary),
                    ),
                    value: reason,
                    activeColor: AppColors.linkOnDark,
                  ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.sm),
          TextField(
            controller: _note,
            enabled: !_sending,
            style: const TextStyle(color: AppColors.onPrimary),
            inputFormatters: [LengthLimitingTextInputFormatter(300)],
            decoration: const InputDecoration(
              filled: true,
              fillColor: AppColors.chromeRaised,
              hintText: 'Add a note (optional)',
              hintStyle: TextStyle(color: AppColors.onPrimaryMuted),
            ),
          ),
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: _sending ? null : () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      FilledButton(
        onPressed: _sending ? null : _send,
        child: const Text('Send report'),
      ),
    ],
  );
}
