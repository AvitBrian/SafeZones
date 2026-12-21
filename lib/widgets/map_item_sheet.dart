import 'package:material_ui/material_ui.dart';
import 'package:latlong2/latlong.dart' show LatLng;

import '../map/map_items.dart';
import '../models/zone_model.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../map/hazard_badges.dart';
import '../theme/app_text_styles.dart';
import 'map_panel.dart';

String distanceLabel(double metres) => metres < 1000
    ? '${(metres / 10).round() * 10} m away'
    : '${(metres / 1000).toStringAsFixed(1)} km away';

final ButtonStyle _actionStyle = ButtonStyle(
  minimumSize: const WidgetStatePropertyAll(Size(128, 40)),
  shape: const WidgetStatePropertyAll(
    RoundedRectangleBorder(borderRadius: AppRadius.small),
  ),
);

/// On the website, [panelFrom] is the card the panel grows out of, in place
/// of a sheet from the bottom.
Future<void> showMapItemSheet(
  BuildContext context, {
  required SafeMapMarker marker,
  LatLng? from,
  String? extra,
  List<Widget> actions = const [],
  Rect? panelFrom,
}) {
  final details = [
    if (marker.snippet != null && marker.snippet!.isNotEmpty) marker.snippet!,
    if (extra != null) extra,
  ];
  Widget content(BuildContext context, {Widget? close}) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          MarkerImage(marker.iconAsset, size: 44),
          const SizedBox(width: AppSpacing.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    marker.title,
                    style: AppTextStyles.title.copyWith(
                      color: AppColors.onPrimary,
                    ),
                  ),
                ),
                if (from != null)
                  Text(
                    distanceLabel(Zone.calculateDistance(from, marker.point)),
                    style: AppTextStyles.label.copyWith(
                      color: AppColors.linkOnDark,
                    ),
                  ),
              ],
            ),
          ),
          if (close != null) close,
        ],
      ),
      for (final line in details) ...[
        const SizedBox(height: AppSpacing.sm),
        Text(
          line,
          style: AppTextStyles.body.copyWith(color: AppColors.onPrimaryMuted),
        ),
      ],
      if (actions.isNotEmpty) ...[
        const SizedBox(height: AppSpacing.md),
        FilledButtonTheme(
          data: FilledButtonThemeData(style: _actionStyle),
          child: TextButtonTheme(
            data: TextButtonThemeData(style: _actionStyle),
            child: Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              children: actions,
            ),
          ),
        ),
      ],
    ],
  );

  if (panelFrom != null) {
    return showMapPanel<void>(
      context,
      left: panelFrom.left,
      bottom: MediaQuery.sizeOf(context).height - panelFrom.bottom,
      width: panelFrom.width,
      builder: (context) => Padding(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: content(
          context,
          close: IconButton(
            tooltip: 'Close',
            color: AppColors.onPrimaryMuted,
            icon: const Icon(AppIcons.chevronDown),
            onPressed: () => Navigator.pop(context),
          ),
        ),
      ),
    );
  }
  return showModalBottomSheet<void>(
    context: context,
    backgroundColor: AppColors.chrome,
    shape: const RoundedRectangleBorder(borderRadius: AppRadius.sheet),
    builder: (context) => SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.lg,
          AppSpacing.sm,
          AppSpacing.lg,
          AppSpacing.md,
        ),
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
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            content(context),
          ],
        ),
      ),
    ),
  );
}
