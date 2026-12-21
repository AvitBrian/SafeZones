import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

import '../models/hazard.dart';
import '../models/zone_model.dart';
import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/distance_text.dart';
import 'glass.dart';
import 'hazard_card.dart' show HazardCard;
import '../map/hazard_badges.dart';
import 'map_item_sheet.dart' show distanceLabel;

List<Hazard> nearbyHazards(
  List<Hazard> hazards,
  LatLng? from, {
  double radius = 1500,
}) {
  if (from == null) return const [];
  double away(Hazard h) => Zone.calculateDistance(from, h.center);
  return hazards
      .where((h) => !h.kind.isSafetyPlace && away(h) <= radius)
      .toList()
    ..sort((a, b) => away(a).compareTo(away(b)));
}

void showAlertsSheet(
  BuildContext context, {
  required List<Zone> nearbyZones,
  required LatLng user,
  List<Hazard> hazards = const [],
  LatLng? hazardsFrom,
  void Function(Zone zone)? onZoneSelected,
  void Function(Hazard hazard)? onHazardSelected,
}) {
  final dark = context.read<SettingsProvider>().darkMode;
  final from = hazardsFrom ?? user;
  final muted = AppTextStyles.caption.copyWith(
    color: AppColors.glassMuted(dark),
  );
  List<Widget> rows(BuildContext sheet) => [
    for (final zone in nearbyZones)
      _row(
        dark,
        leading: zone.isAiPrediction
            ? Icon(
                AppIcons.predictionsFill,
                size: AppSizes.icon,
                color: AppColors.glassAccent(dark),
              )
            : Icon(
                AppIcons.warning,
                size: AppSizes.icon,
                color: AppColors.dangerText(dark),
              ),
        title: _zoneTitle(zone),
        subtitle: [
          distanceAwayText(zone.edgeDistanceFrom(user)),
          if (zone.isAiPrediction) 'AI prediction',
        ].join(' · '),
        onTap: () {
          Navigator.pop(sheet);
          onZoneSelected?.call(zone);
        },
      ),
    if (hazards.isNotEmpty)
      Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.md,
          AppSpacing.xs,
        ),
        child: Semantics(
          header: true,
          child: Text('Possible hazards, from map data', style: muted),
        ),
      ),
    for (final hazard in hazards)
      _row(
        dark,
        leading: MarkerImage(
          HazardBadges.asset(hazard.kind),
          size: AppSizes.icon + 4,
        ),
        title: hazard.title,
        subtitle:
            '${distanceLabel(Zone.calculateDistance(from, hazard.center))}'
            ' · ${HazardCard.kindLabel(hazard.kind)}',
        onTap: () {
          Navigator.pop(sheet);
          onHazardSelected?.call(hazard);
        },
      ),
  ];
  showModalBottomSheet(
    context: context,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    isScrollControlled: true,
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
      child: Glass(
        dark: dark,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SheetGrabber(dark: dark),
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.md,
                AppSpacing.sm,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text(
                        "Nearby Alerts",
                        style: AppTextStyles.title.copyWith(
                          color: AppColors.glassText(dark),
                        ),
                      ),
                    ),
                  ),
                  Flexible(
                    child: Text(
                      nearbyZones.isEmpty
                          ? "No reported danger"
                          : "${nearbyZones.length} active zones",
                      textAlign: TextAlign.end,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: nearbyZones.isEmpty
                            ? AppColors.glassMuted(dark)
                            : AppColors.dangerText(dark),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                children: rows(context),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

String _zoneTitle(Zone zone) {
  if (zone.isAiPrediction) return "Predicted: ${zone.dangerTag ?? 'Danger'}";
  return zone.type == ZoneType.flag ? "Flagged Zone" : "Danger Zone";
}

Widget _row(
  bool dark, {
  required Widget leading,
  required String title,
  required String subtitle,
  required VoidCallback onTap,
}) => ListTile(
  leading: SizedBox(
    width: AppSizes.icon + 4,
    child: Center(child: leading),
  ),
  minLeadingWidth: AppSizes.icon + 4,
  title: Text(
    title,
    style: AppTextStyles.body.copyWith(color: AppColors.glassText(dark)),
  ),
  subtitle: Text(
    subtitle,
    style: AppTextStyles.caption.copyWith(color: AppColors.glassMuted(dark)),
  ),
  onTap: onTap,
);
