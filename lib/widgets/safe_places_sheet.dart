import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../models/hazard.dart';
import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import 'glass.dart';
import '../map/hazard_badges.dart';
import 'map_item_sheet.dart' show distanceLabel;

/// Somewhere to go for help, rather than a camera.
bool isHelpPlace(Hazard h) =>
    const {HazardKind.police, HazardKind.health, HazardKind.fire}
        .contains(h.kind);

/// Help before cameras; each group nearest first.
List<Hazard> safePlacesInOrder(List<Hazard> hazards, LatLng from) {
  const help = isHelpPlace;
  double away(Hazard h) => Zone.calculateDistance(from, h.center);
  return hazards.where((h) => h.kind.isSafetyPlace).toList()
    ..sort((a, b) => help(a) != help(b)
        ? (help(a) ? -1 : 1)
        : away(a).compareTo(away(b)));
}

String safePlaceLabel(HazardKind kind) => switch (kind) {
      HazardKind.police => 'Police',
      HazardKind.health => 'Medical help',
      HazardKind.fire => 'Fire and rescue',
      HazardKind.camera => 'Speed camera',
      HazardKind.cctv => 'Security camera',
      _ => 'Safe place',
    };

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
  showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    useSafeArea: true,
    builder: (context) => ListenableBuilder(
      listenable: updates,
      builder: (context, _) {
        final sorted = safePlacesInOrder(places(), from);
        final busy = loading() && sorted.isEmpty;
        return Padding(
          padding: EdgeInsets.fromLTRB(AppSpacing.screenEdge, 0,
              AppSpacing.screenEdge, AppSpacing.sm + MediaQuery.paddingOf(context).bottom),
          child: ConstrainedBox(
            constraints: BoxConstraints(
                maxHeight: MediaQuery.sizeOf(context).height * 0.7),
            child: Glass(
            dark: dark,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              SheetGrabber(dark: dark),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text('Safe places',
                          style: AppTextStyles.title
                              .copyWith(color: AppColors.glassText(dark))),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                        sorted.isEmpty
                            ? message()
                            : 'Where to go for help within 5 km, and the '
                                'cameras watching the area',
                        style: AppTextStyles.bodySmall
                            .copyWith(color: AppColors.glassMuted(dark))),
                  ],
                ),
              ),
              if (sorted.isNotEmpty)
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    itemCount: sorted.length,
                    separatorBuilder: (_, __) => Divider(
                        height: 1,
                        indent: AppSpacing.md + 32 + AppSpacing.md,
                        color: AppColors.glassBorder(dark)),
                    itemBuilder: (context, index) {
                      final place = sorted[index];
                      return ListTile(
                        leading: MarkerImage(HazardBadges.asset(place.kind),
                            size: 32),
                        minLeadingWidth: 32,
                        title: Text(place.title,
                            style: AppTextStyles.body
                                .copyWith(color: AppColors.glassText(dark))),
                        subtitle: Text(
                            '${distanceLabel(Zone.calculateDistance(from, place.center))}'
                            ' · ${safePlaceLabel(place.kind)}',
                            style: AppTextStyles.caption
                                .copyWith(color: AppColors.glassMuted(dark))),
                        trailing: isHelpPlace(place)
                            ? IconButton(
                                tooltip: 'Walk there',
                                icon: Icon(AppIcons.walk,
                                    color: AppColors.glassAccent(dark)),
                                onPressed: () {
                                  Navigator.pop(context);
                                  onWalk(place);
                                },
                              )
                            : null,
                        onTap: () {
                          Navigator.pop(context);
                          onSelected(place);
                        },
                      );
                    },
                  ),
                )
              else if (busy)
                Padding(
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  child: SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: AppColors.glassAccent(dark))),
                )
              else
                const SizedBox(height: AppSpacing.sm),
            ]),
          )),
        );
      },
    ),
  );
}
