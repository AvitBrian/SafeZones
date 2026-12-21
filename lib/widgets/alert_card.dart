import 'package:material_ui/material_ui.dart';

import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'map_card.dart';
import 'notification_manager.dart';
import 'vote_dialog.dart';

class AlertCard extends StatelessWidget {
  final Zone zone;
  final String? userId;

  /// e.g. "0.2 km away".
  final String distance;
  final void Function(Zone zone)? onSelected;

  final bool dark;

  final bool alerting;

  const AlertCard({
    super.key,
    required this.zone,
    required this.userId,
    required this.distance,
    this.onSelected,
    this.dark = false,
    this.alerting = false,
  });

  /// A prediction's score is the likelihood of a report here in the current
  /// time window.
  static String cardTitle(Zone zone) {
    if (zone.isAiPrediction) {
      final score = zone.zoneScore;
      return score == null
          ? "Predicted danger"
          : "Predicted danger (${(score * 100).toStringAsFixed(0)}% likelihood)";
    }
    return zone.dangerTag ??
        (zone.type == ZoneType.flag ? "Flagged Zone" : "Danger Zone");
  }

  static String cardDetail(Zone zone, String distance) {
    if (zone.isAiPrediction && zone.dangerTag != null) {
      return "$distance · most likely ${zone.dangerTag}";
    }
    return distance;
  }

  static String cardHint({required bool opensVote, bool alerting = false}) {
    if (alerting) return "Tap to silence the alarm";
    if (opensVote) return "Tap to agree or disagree";
    return "Tap to show on map";
  }

  /// Up to four lines at the user's text size, so large text never overflows.
  static double heightFor(BuildContext context, {bool votes = true}) {
    final scaler = MediaQuery.textScalerOf(context);
    final text =
        scaler.scale(AppTextStyles.label.fontSize!) +
        scaler.scale(AppTextStyles.bodySmall.fontSize!) +
        scaler.scale(AppTextStyles.caption.fontSize!) +
        (votes ? scaler.scale(AppTextStyles.bodySmall.fontSize!) : 0);
    // 1.5 covers the line heights of the type scale and of the test font.
    return text * 1.5 +
        (votes ? 3 : 2) * MapCard.lineGap +
        MapCard.padding.vertical +
        2 * AppSpacing.xs;
  }

  @override
  Widget build(BuildContext context) {
    final isAi = zone.isAiPrediction;
    final voteData = (zone.voteIds ?? <String, dynamic>{});
    final hasVoted = voteData.containsKey(userId);
    final opensVote = isAi && !hasVoted && userId != null;
    final upVotes = zone.voteIds?.values.where((v) => v == 'yes').length ?? 0;
    final downVotes = zone.voteIds?.values.where((v) => v == 'no').length ?? 0;
    final isFlag = zone.type == ZoneType.flag;

    void onTap() {
      if (alerting) {
        NotificationManager.snooze();
        onSelected?.call(zone);
      } else if (opensVote) {
        showVoteDialog(
          context,
          zone,
          userId!,
          onDone: () => onSelected?.call(zone),
        );
      } else {
        onSelected?.call(zone);
      }
    }

    const small = AppTextStyles.bodySmall;
    Widget votes(IconData icon, Color color, int count) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: AppSizes.iconSmall),
        const SizedBox(width: AppSpacing.xs),
        Text('$count', style: small.copyWith(color: AppColors.glassText(dark))),
      ],
    );

    return Semantics(
      button: true,
      label: [
        cardTitle(zone),
        cardDetail(zone, distance),
        if (isAi) '$upVotes agree, $downVotes disagree',
        cardHint(opensVote: opensVote, alerting: alerting),
      ].join('. '),
      onTap: onTap,
      excludeSemantics: true,
      child: GestureDetector(
        onTap: onTap,
        child: MapCard(
          dark: dark,
          glow: alerting,
          picture: Container(
            decoration: BoxDecoration(
              color: isFlag
                  ? AppColors.secondary.withAlpha(100)
                  : AppColors.zoneFill.withAlpha(100),
              borderRadius: AppRadius.small,
            ),
            padding: const EdgeInsets.all(AppSpacing.xs),
            child: Image.asset(_getAvatarPath(zone), fit: BoxFit.contain),
          ),
          title: cardTitle(zone),
          lines: [
            MapCard.line(cardDetail(zone, distance), small, dark),
            MapCard.line(
              cardHint(opensVote: opensVote, alerting: alerting),
              AppTextStyles.caption,
              dark,
              icon: alerting ? AppIcons.alertsOff : AppIcons.place,
            ),
            if (isAi)
              Row(
                children: [
                  votes(
                    AppIcons.thumbsUpFill,
                    dark ? AppColors.successOnDark : AppColors.success,
                    upVotes,
                  ),
                  const SizedBox(width: AppSpacing.md),
                  votes(
                    AppIcons.thumbsDownFill,
                    AppColors.dangerText(dark),
                    downVotes,
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  String _getAvatarPath(Zone zone) {
    var tag = zone.dangerTag ?? 'Other';
    if (tag == 'Natural Hazard') tag = 'hazard';
    return zone.isAiPrediction
        ? 'assets/avatars/prediction.png'
        : 'assets/avatars/${tag.toLowerCase()}_near.png';
  }
}
