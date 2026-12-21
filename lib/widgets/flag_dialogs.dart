import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/wide_layout.dart';
import 'app_dialog.dart';
import 'map_panel.dart';

const Map<String, IconData> _dangerIcons = {
  'Theft': IconData(0xe29c, fontFamily: 'PhosphorFill'),
  'Assault': IconData(0xe57a, fontFamily: 'PhosphorFill'),
  'Accident': IconData(0xe8cc, fontFamily: 'PhosphorFill'),
  'Natural Hazard': IconData(0xe1b2, fontFamily: 'PhosphorFill'),
};

/// [onConfirm] receives the sheet's context.
Future<void> showFlagDialog(
  BuildContext context, {
  required List<String> dangerTypes,
  required Future<void> Function(String dangerTag, BuildContext dialogContext)
  onConfirm,
}) async {
  final dark =
      wideLayout(MediaQuery.sizeOf(context)) ||
      context.read<SettingsProvider>().darkMode;
  String? picked;
  bool saving = false;

  await showMapSheet<void>(
    context,
    dark: dark,
    dismissible: false,
    builder: (context) => StatefulBuilder(
      builder: (context, setState) {
        final text = AppColors.glassText(dark);
        final muted = AppColors.glassMuted(dark);
        return Padding(
          padding: const EdgeInsets.all(AppSpacing.md),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(
                  'Report this place',
                  style: AppTextStyles.title.copyWith(color: text),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'What happened here?',
                style: AppTextStyles.bodySmall.copyWith(color: muted),
              ),
              const SizedBox(height: AppSpacing.md),
              Wrap(
                spacing: AppSpacing.sm,
                runSpacing: AppSpacing.sm,
                children: [
                  for (final type in dangerTypes)
                    ChoiceChip(
                      avatar: Icon(
                        _dangerIcons[type] ?? AppIcons.warningOutline,
                        size: AppSizes.iconSmall,
                        color: picked == type ? AppColors.onPrimary : text,
                      ),
                      label: Text(type),
                      showCheckmark: false,
                      selected: picked == type,
                      selectedColor: AppColors.danger,
                      backgroundColor: text.withValues(alpha: 0.08),
                      side: BorderSide(color: AppColors.glassBorder(dark)),
                      labelStyle: AppTextStyles.body.copyWith(
                        color: picked == type ? AppColors.onPrimary : text,
                      ),
                      onSelected: saving
                          ? null
                          : (_) => setState(() => picked = type),
                    ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  foregroundColor: AppColors.onPrimary,
                ),
                onPressed: saving || picked == null
                    ? null
                    : () async {
                        HapticFeedback.heavyImpact();
                        setState(() => saving = true);
                        await onConfirm(picked!, context);
                        if (context.mounted) Navigator.of(context).pop();
                      },
                child: saving
                    ? const SizedBox.square(
                        dimension: AppSizes.icon,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: AppColors.onPrimary,
                        ),
                      )
                    : const Text('Report'),
              ),
              TextButton(
                onPressed: saving ? null : () => Navigator.pop(context),
                child: Text('Cancel', style: TextStyle(color: muted)),
              ),
            ],
          ),
        );
      },
    ),
  );
}

Future<void> showInvalidLocationDialog(BuildContext context) {
  return showAppDialog(
    context,
    dismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Invalid Location'),
      content: const Text(
        "The selected location is too close to a building (less than 20 "
        "meters). Please select a different location.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('OK'),
        ),
      ],
    ),
  );
}

Future<void> showZoneExistsDialog(BuildContext context) {
  return showAppDialog(
    context,
    dismissible: false,
    builder: (context) => AlertDialog(
      title: const Text('Place a flag?'),
      content: const Text(" Zone already exists at this Location!"),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Confirm'),
        ),
      ],
    ),
  );
}
