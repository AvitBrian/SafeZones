import 'package:material_ui/material_ui.dart';
import 'package:skeletonizer/skeletonizer.dart' show Bone, BoneMock;
import 'package:latlong2/latlong.dart' show LatLng;

import '../models/hazard.dart';
import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../utils/distance_text.dart';
import 'map_panel.dart';
import 'skeleton.dart';

/// Somewhere to go for help, rather than a camera.
bool isHelpPlace(Hazard h) => const {
  HazardKind.police,
  HazardKind.health,
  HazardKind.fire,
}.contains(h.kind);

/// Help before cameras; each group nearest first.
List<Hazard> safePlacesInOrder(List<Hazard> hazards, LatLng from) {
  const help = isHelpPlace;
  double away(Hazard h) => Zone.calculateDistance(from, h.center);
  return hazards
      .where((h) => h.kind.isSafetyPlace && away(h) <= HazardRules.searchRadius)
      .toList()
    ..sort(
      (a, b) =>
          help(a) != help(b) ? (help(a) ? -1 : 1) : away(a).compareTo(away(b)),
    );
}

String safePlaceLabel(HazardKind kind) => switch (kind) {
  HazardKind.police => 'Police',
  HazardKind.health => 'Medical help',
  HazardKind.fire => 'Fire and rescue',
  HazardKind.camera => 'Speed camera',
  HazardKind.cctv => 'Security camera',
  _ => 'Safe place',
};

/// "880 m away · Medical help".
String safePlaceDetail(Hazard place, LatLng from) =>
    '${distanceText(Zone.calculateDistance(from, place.center))}'
    ' · ${safePlaceLabel(place.kind)}';

/// Rebuilds as [updates] fires, so places found while it is open appear.
/// [message] replaces the list when it is empty.
void showSafePlacesSheet(
  BuildContext context, {
  required List<Hazard> Function() places,
  required bool Function() loading,
  required Listenable updates,
  required LatLng from,
  required bool dark,
  required String Function() message,
  required void Function(Hazard place) onSelected,
  required void Function(Hazard place) onWalk,
}) {
  showMapSheet(
    context,
    dark: dark,
    builder: (context) => ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final sorted = safePlacesInOrder(places(), from);
        void closeThen(void Function(Hazard) action, Hazard place) {
          Navigator.pop(context);
          action(place);
        }

        return SafePlacesList(
          places: sorted,
          busy: loading() && sorted.isEmpty,
          message: message(),
          from: from,
          dark: dark,
          onSelected: (place) => closeThen(onSelected, place),
          onWalk: (place) => closeThen(onWalk, place),
        );
      },
    ),
  );
}

class SafePlacesList extends StatelessWidget {
  final List<Hazard> places;
  final bool busy;
  final String message;
  final LatLng from;
  final bool dark;
  final void Function(Hazard place) onSelected;
  final void Function(Hazard place) onWalk;

  const SafePlacesList({
    super.key,
    required this.places,
    required this.busy,
    required this.message,
    required this.from,
    required this.dark,
    required this.onSelected,
    required this.onWalk,
  });

  static const String intro =
      'Where to go for help within 5 km, and the cameras watching the area';

  @override
  Widget build(BuildContext context) {
    final heading = Semantics(
      header: true,
      child: Text(
        'Safe places',
        style: AppTextStyles.title.copyWith(color: AppColors.glassText(dark)),
      ),
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.md,
            AppSpacing.sm,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              heading,
              const SizedBox(height: AppSpacing.xs),
              Text(
                places.isEmpty ? message : intro,
                style: AppTextStyles.bodySmall.copyWith(
                  color: AppColors.glassMuted(dark),
                ),
              ),
            ],
          ),
        ),
        if (places.isNotEmpty)
          Flexible(
            child: ListView.separated(
              shrinkWrap: true,
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              itemCount: places.length,
              separatorBuilder: (_, __) => Divider(
                height: 1,
                indent: AppSpacing.md + AppSizes.iconLarge + AppSpacing.md,
                color: AppColors.glassBorder(dark),
              ),
              itemBuilder: (context, index) {
                final place = places[index];
                return ListTile(
                  leading: Image.asset(
                    place.kind.asset,
                    width: AppSizes.iconLarge,
                    height: AppSizes.iconLarge,
                  ),
                  minLeadingWidth: AppSizes.iconLarge,
                  title: Text(
                    place.title,
                    style: AppTextStyles.body.copyWith(
                      color: AppColors.glassText(dark),
                    ),
                  ),
                  subtitle: Text(
                    safePlaceDetail(place, from),
                    style: AppTextStyles.caption.copyWith(
                      color: AppColors.glassMuted(dark),
                    ),
                  ),
                  trailing: isHelpPlace(place)
                      ? IconButton(
                          tooltip: 'Walk there',
                          icon: Icon(
                            AppIcons.walk,
                            color: AppColors.glassAccent(dark),
                          ),
                          onPressed: () => onWalk(place),
                        )
                      : null,
                  onTap: () => onSelected(place),
                );
              },
            ),
          )
        else if (busy)
          LoadingRows(
            dark: dark,
            child: Column(
              children: [
                for (var i = 0; i < 3; i++)
                  ListTile(
                    leading: const Bone.circle(size: AppSizes.iconLarge),
                    minLeadingWidth: AppSizes.iconLarge,
                    title: Text(BoneMock.chars(18), style: AppTextStyles.body),
                    subtitle: Text(
                      BoneMock.chars(14),
                      style: AppTextStyles.caption,
                    ),
                    trailing: const Bone.circle(size: AppSizes.icon),
                  ),
              ],
            ),
          )
        else
          const SizedBox(height: AppSpacing.sm),
      ],
    );
  }
}
