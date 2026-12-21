import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../models/zone_model.dart';
import '../providers/map_provider.dart';
import '../services/firestore_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/snack_bar.dart';
import '../theme/app_icons.dart';

void showVoteDialog(
  BuildContext context,
  Zone zone,
  String userId, {
  VoidCallback? onDone,
}) {
  showDialog(
    context: context,
    builder: (context) => AlertDialog(
      backgroundColor: AppColors.chrome,
      title: Text(
        "Vote on ${zone.dangerTag ?? "Zone"}",
        style: AppTextStyles.title.copyWith(color: AppColors.onPrimary),
      ),
      content: Wrap(
        alignment: WrapAlignment.spaceEvenly,
        spacing: AppSpacing.sm,
        runSpacing: AppSpacing.sm,
        children: [
          TextButton.icon(
            onPressed: () => _submitVote(context, zone, userId, true, onDone),
            icon: const Icon(
              AppIcons.thumbsUpFill,
              color: AppColors.linkOnDark,
              size: AppSizes.iconLarge,
            ),
            label: const Text(
              "Agree",
              style: TextStyle(color: AppColors.onPrimary),
            ),
          ),
          TextButton.icon(
            onPressed: () => _submitVote(context, zone, userId, false, onDone),
            icon: const Icon(
              AppIcons.thumbsDownFill,
              color: AppColors.dangerOnDark,
              size: AppSizes.iconLarge,
            ),
            label: const Text(
              "Disagree",
              style: TextStyle(color: AppColors.onPrimary),
            ),
          ),
        ],
      ),
    ),
  );
}

Future<void> _submitVote(
  BuildContext context,
  Zone zone,
  String userId,
  bool isUpvote,
  VoidCallback? onDone,
) async {
  final mapProvider = context.read<MapProvider>();
  // Before the network call, so the tap feels acknowledged.
  HapticFeedback.mediumImpact();
  try {
    final recorded = await FirestoreService().voteOnZone(
      zoneId: zone.id,
      userId: userId,
      isUpvote: isUpvote,
    );
    // MapProvider owns the zones, so the card shows the new count.
    if (recorded) mapProvider.applyVote(zone.id, userId, isUpvote);

    if (context.mounted) {
      openSnackBar(
        context,
        recorded ? "Vote saved" : "You already voted on this prediction",
        AppColors.success,
      );
    }
  } catch (e) {
    debugPrint("Error saving vote: $e");
    if (context.mounted) {
      openSnackBar(
        context,
        "Could not save your vote. Check your connection and try again.",
        AppColors.danger,
      );
    }
  }

  if (context.mounted) {
    Navigator.of(context).pop();
    onDone?.call();
  }
}
