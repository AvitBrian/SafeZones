import 'package:material_ui/material_ui.dart';
import 'package:flutter_floating_bottom_bar/flutter_floating_bottom_bar.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';

import '../models/hazard.dart';
import '../models/zone_model.dart';
import '../models/zone_queries.dart';
import '../providers/settings_provider.dart';
import '../theme/app_colors.dart';
import '../theme/app_icons.dart';
import '../theme/app_spacing.dart';
import '../utils/snack_bar.dart';
import 'alerts_sheet.dart';

class MapBottomBar extends StatelessWidget {
  final Widget body;
  final BottomBarController? controller;
  final ValueChanged<bool>? onVisibilityChanged;
  final Position? userLocation;
  final List<Zone> dangerZones;
  final void Function(Zone zone)? onZoneSelected;
  final VoidCallback onSearch;
  final VoidCallback onFlag;
  final VoidCallback onSafePlaces;
  final VoidCallback onProfile;
  final Widget profileIcon;

  final List<Hazard> hazards;
  final LatLng? hazardsFrom;
  final void Function(Hazard hazard)? onHazardSelected;

  const MapBottomBar({
    super.key,
    required this.body,
    required this.userLocation,
    required this.dangerZones,
    required this.onSearch,
    required this.onFlag,
    required this.onSafePlaces,
    required this.onProfile,
    this.controller,
    this.onVisibilityChanged,
    this.profileIcon = const Icon(AppIcons.person),
    this.onZoneSelected,
    this.hazards = const [],
    this.hazardsFrom,
    this.onHazardSelected,
  });

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final dark = settings.darkMode;
    final nearby = _nearbyZones(settings);

    void openAlerts() {
      final at = userLocation;
      final near = at == null ? null : LatLng(at.latitude, at.longitude);
      final hazardsNear = nearbyHazards(hazards, hazardsFrom ?? near);
      if (at == null || (nearby.isEmpty && hazardsNear.isEmpty)) {
        openSnackBar(
          context,
          'No alerts within ${settings.alertRadius.round()} m of you',
          AppColors.success,
        );
        return;
      }
      showAlertsSheet(
        context,
        nearbyZones: nearby,
        user: near!,
        hazards: hazardsNear,
        hazardsFrom: hazardsFrom,
        onZoneSelected: onZoneSelected,
        onHazardSelected: onHazardSelected,
      );
    }

    final surface = BottomBarSurface.glass(
      tint: dark ? AppColors.chrome : AppColors.backgroundLight,
    );
    return BottomBar(
      controller: controller,
      onVisibilityChanged: onVisibilityChanged,
      showIcon: false,
      scrollBehavior: const BottomBarScrollBehavior(hideOnScroll: false),
      theme: BottomBarThemeData.glass(accent: AppColors.glassAccent(dark))
          .merge(
            BottomBarThemeData(
              surface: surface,
              scrollEdgeSurface: surface,
              items: BottomBarItemThemeData(color: AppColors.glassText(dark)),
            ),
          ),
      body: body,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.sm),
        child: BottomBarItems(
          centerAction: BottomBarCenterAction(
            icon: const Icon(AppIcons.add),
            tooltip: 'Flag a place where you are',
            style: BottomBarCenterActionStyle.notched,
            backgroundColor: AppColors.primary,
            foregroundColor: AppColors.onPrimary,
            onPressed: onFlag,
          ),
          children: [
            BottomBarItem(
              icon: Icon(
                nearby.isEmpty ? AppIcons.alerts : AppIcons.alertsFill,
              ),
              label: const Text('Alerts'),
              badge: BottomBarBadge.count(
                nearby.length,
                backgroundColor: AppColors.danger,
                semanticLabel: '',
              ),
              semanticLabel: nearby.isEmpty
                  ? 'Alerts: none nearby'
                  : 'Alerts: ${nearby.length} nearby '
                        'zone${nearby.length == 1 ? '' : 's'}',
              onTap: openAlerts,
            ),
            BottomBarItem(
              icon: const Icon(AppIcons.search),
              label: const Text('Search'),
              tooltip: 'Search a place',
              onTap: onSearch,
            ),
            BottomBarItem(
              icon: const Icon(AppIcons.safePlaces),
              label: const Text('Safety'),
              tooltip: 'Safe places near me',
              onTap: onSafePlaces,
            ),
            BottomBarItem(
              icon: profileIcon,
              label: const Text('Profile'),
              tooltip: 'Profile',
              onTap: onProfile,
            ),
          ],
        ),
      ),
    );
  }

  List<Zone> _nearbyZones(SettingsProvider settings) {
    final at = userLocation;
    if (at == null) return const [];
    final shown = settings.showAiPredictions
        ? dangerZones
        : dangerZones.where((zone) => !zone.isAiPrediction).toList();
    return ZoneQueries.zonesWithinAlertRadius(
      shown,
      LatLng(at.latitude, at.longitude),
      settings.alertRadius,
    );
  }
}
