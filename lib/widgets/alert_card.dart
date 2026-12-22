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

  /// e.g. "240 m away".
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

  /// A prediction the user has not voted on yet opens the vote.
  static bool opensVote(Zone zone, String? userId) =>
      zone.isAiPrediction &&
      userId != null &&
      !(zone.voteIds ?? const {}).containsKey(userId);

  /// What tapping the zone's card or row does: silences an alarm, asks for
  /// a vote, then shows the zone.
  static void open(
    BuildContext context,
    Zone zone, {
    required String? userId,
    required bool alerting,
    void Function(Zone zone)? onSelected,
  }) {
    if (alerting) {
      NotificationManager.snooze();
      onSelected?.call(zone);
    } else if (opensVote(zone, userId)) {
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

  static String picture(Zone zone) {
    var tag = zone.dangerTag ?? 'Other';
    if (tag == 'Natural Hazard') tag = 'hazard';
    return zone.isAiPrediction
        ? 'assets/avatars/prediction.png'
        : 'assets/avatars/${tag.toLowerCase()}_near.png';
  }

  /// Agree and disagree counts of a prediction.
  static Widget votes(Zone zone, bool dark, TextStyle style) {
    Widget count(IconData icon, Color color, int? count) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, color: color, size: AppSizes.iconSmall),
        const SizedBox(width: AppSpacing.xs),
        Text(
          '${count ?? 0}',
          style: style.copyWith(color: AppColors.glassText(dark)),
        ),
      ],
    );
    return Row(
      children: [
        count(
          AppIcons.thumbsUpFill,
          dark ? AppColors.successOnDark : AppColors.success,
          zone.upVotes,
        ),
        const SizedBox(width: AppSpacing.md),
        count(
          AppIcons.thumbsDownFill,
          AppColors.dangerText(dark),
          zone.downVotes,
        ),
      ],
    );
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
    final opensVote = AlertCard.opensVote(zone, userId);
    final upVotes = zone.upVotes ?? 0;
    final downVotes = zone.downVotes ?? 0;
    final isFlag = zone.type == ZoneType.flag;

    const small = AppTextStyles.bodySmall;
    return MapCard(
      dark: dark,
      glow: alerting,
      semanticLabel: [
        cardTitle(zone),
        cardDetail(zone, distance),
        if (isAi) '$upVotes agree, $downVotes disagree',
        cardHint(opensVote: opensVote, alerting: alerting),
      ].join('. '),
      onTap: () => open(
        context,
        zone,
        userId: userId,
        alerting: alerting,
        onSelected: onSelected,
      ),
      picture: Container(
        decoration: BoxDecoration(
          color: isFlag
              ? AppColors.secondary.withAlpha(100)
              : AppColors.zoneFill.withAlpha(100),
          borderRadius: AppRadius.small,
        ),
        padding: const EdgeInsets.all(AppSpacing.xs),
        child: Image.asset(picture(zone), fit: BoxFit.contain),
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
        if (isAi) votes(zone, dark, small),
      ],
    );
  }
}
