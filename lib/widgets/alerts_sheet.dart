import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

import '../models/hazard.dart';
import '../models/zone_model.dart';
import '../providers/map_provider.dart';
import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/distance_text.dart';
import 'hazard_card.dart' show HazardCard;
import 'map_panel.dart';

/// Metres.
const double hazardRadius = 1500;

/// Hazards within [hazardRadius] of [from], nearest first.
List<Hazard> nearbyHazards(List<Hazard> hazards, LatLng from) {
  double away(Hazard h) => Zone.calculateDistance(from, h.center);
  return hazards
      .where((h) => !h.kind.isSafetyPlace && away(h) <= hazardRadius)
      .toList()
    ..sort((a, b) => away(a).compareTo(away(b)));
}

/// A reported zone or a hazard from the map data, [metres] from the user.
typedef Danger = ({double metres, Zone? zone, Hazard? hazard});

/// The zones and hazards around [from], the user or the place they are
/// exploring, nearest first, with the alerting zone at the top. Zones count
/// within the radius they are loaded in, since exploring keeps the ones
/// near the user loaded for the alerts.
List<Danger> dangersInOrder({
  required List<Zone> zones,
  required List<Hazard> hazards,
  required LatLng from,
  String? alerting,
}) {
  int rank(Danger d) => d.zone != null && d.zone!.id == alerting ? 0 : 1;
  return [
    for (final zone in zones)
      if (zone.edgeDistanceFrom(from) <= MapProvider.zoneLoadRadiusKm * 1000 ||
          zone.id == alerting)
        (metres: zone.edgeDistanceFrom(from), zone: zone, hazard: null),
    for (final hazard in nearbyHazards(hazards, from))
      (
        metres: Zone.calculateDistance(from, hazard.center),
        zone: null,
        hazard: hazard,
      ),
  ]..sort(
    (a, b) =>
        rank(a) != rank(b) ? rank(a) - rank(b) : a.metres.compareTo(b.metres),
  );
}

void showAlertsSheet(
  BuildContext context, {
  required List<Zone> nearbyZones,
  required LatLng user,
  List<Hazard> hazards = const [],
  required LatLng hazardsFrom,
  void Function(Zone zone)? onZoneSelected,
  void Function(Hazard hazard)? onHazardSelected,
}) {
  final dark = context.read<SettingsProvider>().darkMode;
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
          zoneDistanceText(zone.edgeDistanceFrom(user)),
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
        leading: Image.asset(
          hazard.kind.asset,
          width: AppSizes.icon + 4,
          height: AppSizes.icon + 4,
        ),
        title: hazard.title,
        subtitle:
            '${distanceText(Zone.calculateDistance(hazardsFrom, hazard.center))}'
            ' · ${HazardCard.kindLabel(hazard.kind)}',
        onTap: () {
          Navigator.pop(sheet);
          onHazardSelected?.call(hazard);
        },
      ),
  ];
  showMapSheet(
    context,
    dark: dark,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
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
