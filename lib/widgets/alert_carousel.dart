import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:safezones/models/hazard.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/models/zone_queries.dart';
import 'package:safezones/theme/app_spacing.dart';
import 'package:safezones/utils/distance_text.dart';
import 'package:safezones/providers/settings_provider.dart';

import 'alert_card.dart';
import 'hazard_card.dart';
import 'map_item_sheet.dart' show distanceLabel;
import 'notification_manager.dart';

class AlertsCarousel extends StatefulWidget {
  final Position? userLocation;
  final List<Zone> dangerZones;
  final Function(Zone zone)? onZoneSelected;

  final String? userId;

  final List<Hazard> hazards;
  final LatLng? hazardsFrom;
  final void Function(Hazard hazard)? onHazardSelected;
  final double inset;

  /// Metres.
  static const double hazardCardRadius = 1500;

  const AlertsCarousel({
    super.key,
    required this.userLocation,
    required this.dangerZones,
    this.onZoneSelected,
    this.userId,
    this.hazards = const [],
    this.hazardsFrom,
    this.onHazardSelected,
    this.inset = AppSpacing.screenEdge,
  });

  @override
  State<AlertsCarousel> createState() => _AlertsCarouselState();
}

class _AlertsCarouselState extends State<AlertsCarousel> {
  List<Widget> _cards = const [];
  final PageController _pages = PageController();
  Timer? _autoplay;

  @override
  void initState() {
    super.initState();
    _autoplay = Timer.periodic(const Duration(seconds: 5), (_) => _next());
    NotificationManager.alertingZone.addListener(_onAlert);
  }

  @override
  void dispose() {
    NotificationManager.alertingZone.removeListener(_onAlert);
    _autoplay?.cancel();
    _pages.dispose();
    super.dispose();
  }

  void _onAlert() {
    setState(() {});
    if (NotificationManager.isShowing && _pages.hasClients) {
      _pages.animateToPage(0, duration: AppMotion.long, curve: Curves.easeOut);
    }
  }

  void _next() {
    if (!mounted || !_pages.hasClients || _cards.length < 2) return;
    if (NotificationManager.isShowing) return;
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return;
    if (_pages.position.isScrollingNotifier.value) return;
    final current = (_pages.page ?? 0).round();
    _pages.animateToPage(
      (current + 1) % _cards.length,
      duration: AppMotion.long,
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsProvider>();
    final userId = widget.userId;

    if (widget.userLocation == null) return const SizedBox.shrink();

    // Predictions scoring under 50% stay off the cards unless they alert.
    final alerting = NotificationManager.alertingZone.value;
    final candidates = ZoneQueries.visibleZones(
      widget.dangerZones,
      showAiPredictions: settings.showAiPredictions,
    ).where((zone) => zone.meetsCardThreshold || zone.id == alerting).toList();
    final ranked = ZoneQueries.zonesWithinAlertRadius(
      candidates,
      LatLng(widget.userLocation!.latitude, widget.userLocation!.longitude),
      settings.alertRadius,
    );
    final nearbyZones = [
      ...ranked.where((zone) => zone.id == alerting),
      ...ranked.where((zone) => zone.id != alerting),
    ];

    final from = widget.hazardsFrom;
    double away(Hazard h) =>
        from == null ? double.infinity : Zone.calculateDistance(from, h.center);
    final nearbyHazards =
        widget.hazards
            .where(
              (h) =>
                  !h.kind.isSafetyPlace &&
                  away(h) <= AlertsCarousel.hazardCardRadius,
            )
            .toList()
          ..sort((a, b) => away(a).compareTo(away(b)));

    _cards = [
      for (final zone in nearbyZones.take(5))
        _buildCard(
          context,
          zone,
          userId,
          settings.darkMode,
          alerting: zone.id == alerting,
        ),
      for (final hazard in nearbyHazards.take(3))
        HazardCard(
          hazard: hazard,
          distance: away(hazard) < 30 ? 'Here' : distanceLabel(away(hazard)),
          onSelected: () => widget.onHazardSelected?.call(hazard),
          dark: settings.darkMode,
        ),
    ];
    if (_cards.isEmpty) return const SizedBox.shrink();

    final height = AlertCard.heightFor(
      context,
      votes: nearbyZones.take(5).any((zone) => zone.isAiPrediction),
    );
    return SizedBox(
      height: height,
      child: _cards.length == 1
          ? Padding(
              padding: EdgeInsets.symmetric(horizontal: widget.inset),
              child: _cards.first,
            )
          // PageView, so swiping and the autoplay timer never fight.
          : PageView.builder(
              controller: _pages,
              itemCount: _cards.length,
              itemBuilder: (context, index) => Padding(
                padding: EdgeInsets.symmetric(horizontal: widget.inset),
                child: _cards[index],
              ),
            ),
    );
  }

  Widget _buildCard(
    BuildContext context,
    Zone zone,
    String? userId,
    bool dark, {
    bool alerting = false,
  }) {
    return AlertCard(
      zone: zone,
      dark: dark,
      alerting: alerting,
      userId: userId,
      distance: _getDistance(zone),
      onSelected: widget.onZoneSelected,
    );
  }

  String _getDistance(Zone zone) {
    return distanceAwayText(
      zone.edgeDistanceFrom(
        LatLng(widget.userLocation!.latitude, widget.userLocation!.longitude),
      ),
    );
  }
}
