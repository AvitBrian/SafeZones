import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import '../map/map_items.dart';
import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../map/hazard_badges.dart';
import '../theme/app_text_styles.dart';

String distanceLabel(double metres) => metres < 1000
    ? '${(metres / 10).round() * 10} m away'
    : '${(metres / 1000).toStringAsFixed(1)} km away';

Future<void> showMapItemSheet(
  BuildContext context, {
  required SafeMapMarker marker,
  LatLng? from,
  String? extra,
  List<Widget> actions = const [],
}) {
  final details = [
    if (marker.snippet != null && marker.snippet!.isNotEmpty) marker.snippet!,
    if (extra != null) extra,
  ];
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.chrome,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
            AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.md),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2)),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            Row(children: [
              MarkerImage(marker.iconAsset, size: 44),
              const SizedBox(width: AppSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Semantics(
                      header: true,
                      child: Text(marker.title,
                          style: AppTextStyles.title
                              .copyWith(color: AppColors.onPrimary)),
                    ),
                    if (from != null)
                      Text(
                          distanceLabel(
                              Zone.calculateDistance(from, marker.point)),
                          style: AppTextStyles.label
                              .copyWith(color: AppColors.linkOnDark)),
                  ],
                ),
              ),
            ]),
            for (final line in details) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(line,
                  style: AppTextStyles.body
                      .copyWith(color: AppColors.onPrimaryMuted)),
            ],
            if (actions.isNotEmpty) ...[
              const SizedBox(height: AppSpacing.md),
              Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: actions),
            ],
          ],
        ),
      ),
    ),
  );
}
