import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_floating_bottom_bar/flutter_floating_bottom_bar.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:lottie/lottie.dart' as lottie;
import 'package:pointer_interceptor/pointer_interceptor.dart';
import 'package:provider/provider.dart';

import '../map/google_safe_map.dart';
import '../map/map_backend.dart';
import '../map/safe_map.dart';
import '../map/safe_map_controller.dart';
import '../map/zone_map_items.dart';
import '../services/hazard_source.dart' show HazardPart;
import '../models/hazard.dart';
import '../models/zone_model.dart' as custom;
import '../models/zone_queries.dart';
import '../providers/dev_settings.dart';
import '../providers/map_provider.dart';
import '../providers/settings_provider.dart';
import '../services/auth_service.dart';
import '../services/location_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_spacing.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';
import '../utils/route_observer.dart';
import '../utils/distance_text.dart';
import '../utils/geo.dart';
import '../utils/snack_bar.dart';
import '../utils/time_of_day.dart';
import '../utils/wide_layout.dart';
import '../widgets/alert_carousel.dart';
import '../widgets/alerts_sheet.dart' show nearbyHazards;
import '../widgets/map_controls.dart';
import '../widgets/loading_overlay.dart';
import '../widgets/location_unavailable.dart';
import '../widgets/map_bottom_bar.dart';
import '../widgets/osm_attribution.dart';
import '../widgets/map_item_sheet.dart';
import '../widgets/place_search_panel.dart';
import '../theme/app_icons.dart';
import '../widgets/vote_dialog.dart';
import '../widgets/remove_flag_dialogs.dart';
import '../widgets/safe_places_sheet.dart';
import '../widgets/sos_button.dart';
import '../pages/profile_page.dart';
import '../pages/settings_page.dart';
import '../widgets/flag_selection.dart';
import '../widgets/map_buttons.dart';
import '../widgets/map_surface.dart';
import '../widgets/places_card.dart';
import '../widgets/report_hazard_dialog.dart';
import '../widgets/profile_avatar.dart';
import '../utils/next_screen.dart';
import '../widgets/top_panel.dart';
import '../widgets/notification_manager.dart';
import 'landing_screen.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with RouteAware {
  bool _showLottie = false;
  bool _mapInitialized = false;
  late final SettingsProvider _settings;
  late final DevSettings _dev;
  late final MapProvider _mapProvider;
  late final AuthService _auth;
  late bool _mapOpen;
  // Moves the map between the website's landing layout and the app's.
  final _mapKey = GlobalKey();
  bool _centredOnUser = false;
  late bool _tracking;
  late int _flagAge;
  bool _started = false;
  MapBackend? _backend;
  // Another page (such as Settings) is on top.
  bool _covered = false;
  // The alert cards take the bar's place while it is hidden.
  final _bar = BottomBarController();
  bool _barShown = true;
  Timer? _barTimer;
  static const _swap = Duration(milliseconds: 700);
  final _cardsKey = GlobalKey();
  final _wideCardsKey = GlobalKey();
  double _cardsHeight = 0;
  int _fingers = 0;
  bool _searching = false;
  final _sosOpen = ValueNotifier(false);
  bool _selecting = false;

  bool get _wide => wideLayout(MediaQuery.sizeOf(context));

  @override
  void initState() {
    super.initState();
    NotificationManager.alertingZone.addListener(_onAlert);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    routeObserver.subscribe(this, ModalRoute.of(context)!);
    if (_started) return;
    _started = true;
    _settings = context.read<SettingsProvider>()
      ..addListener(_onSettingsChanged);
    _tracking = _settings.locationTracking;
    _flagAge = _settings.flagMaxAgeDays;
    _dev = context.read<DevSettings>()..addListener(_onTestLocationChanged);
    _mapProvider = context.read<MapProvider>()..addListener(_onMapChanged);
    _auth = context.read<AuthService>()..addListener(_onAuthChanged);
    _mapOpen = _auth.canUseMap;
    if (!_mapOpen) return;
    // The check notifies listeners at once, which is not allowed during build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _openMap());
  }

  void _openMap() {
    _mapProvider
      ..checkLocationPermissions(context)
      ..loadHiddenHazards(uid: _auth.currentUser?.uid);
  }

  @override
  void didPushNext() => _covered = true;

  @override
  void didPopNext() => setState(() => _covered = false);

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _dev.removeListener(_onTestLocationChanged);
    _settings.removeListener(_onSettingsChanged);
    _auth.removeListener(_onAuthChanged);
    _mapProvider
      ..removeListener(_onMapChanged)
      ..clearMapController();
    NotificationManager.alertingZone.removeListener(_onAlert);
    _barTimer?.cancel();
    _bar.dispose();
    _sosOpen.dispose();
    super.dispose();
  }

  void _onTestLocationChanged() {
    if (_auth.canUseMap) _mapProvider.checkLocationPermissions(context);
  }

  /// The website keeps this screen until the account may use the map, with
  /// the landing page over it, and asks for the location only then.
  void _onAuthChanged() {
    if (_auth.canUseMap == _mapOpen) return;
    _mapOpen = _auth.canUseMap;
    _centredOnUser = false;
    if (_mapOpen) {
      _openMap();
    } else {
      _mapProvider.signOut();
    }
  }

  bool get _ready =>
      _auth.canUseMap &&
      _mapProvider.currentPosition != null &&
      _mapProvider.firebaseDataLoaded;

  void _onMapReady(SafeMapController controller) {
    _mapProvider.setMapController(controller);
    setState(() => _mapInitialized = true);
    _onMapChanged();
  }

  /// The website's map is made on Kigali and turns under the landing page,
  /// so once the app shows, it moves to the user at the map's own bearing.
  void _onMapChanged() {
    if (_centredOnUser || !_mapInitialized || !_ready) return;
    _centredOnUser = true;
    _mapProvider.centerOnUser(
      bearing: _backend == MapBackend.google ? GoogleSafeMap.bearing : 0,
    );
  }

  void _onSettingsChanged() {
    if (_tracking != _settings.locationTracking) {
      _tracking = _settings.locationTracking;
      if (_auth.canUseMap) _mapProvider.checkLocationPermissions(context);
    }
    if (_flagAge != _settings.flagMaxAgeDays) {
      _flagAge = _settings.flagMaxAgeDays;
      _mapProvider.applyFlagAge();
      return;
    }
    _mapProvider.updateMap();
  }

  /// Firestore gets only the search area's latitude band, never the user's
  /// position; the prediction service gets nothing.
  Future<void> _showNearbyPredictions() async {
    final settings = context.read<SettingsProvider>();
    final mapProvider = context.read<MapProvider>();
    setState(() {
      _showLottie = true;
    });
    bool loaded = false;
    try {
      loaded = await mapProvider.refreshZones();
    } finally {
      if (mounted) {
        setState(() {
          _showLottie = false;
        });
      }
    }
    if (!mounted) return;

    if (!loaded) {
      openSnackBar(
        context,
        'Could not load predictions',
        ToastificationType.error,
      );
    } else if (!settings.showAiPredictions) {
      openSnackBar(
        context,
        'AI predictions are turned off in Settings',
        ToastificationType.warning,
      );
    } else if (!mapProvider.centerOnClosestPrediction()) {
      final message = mapProvider.hasUnexpiredPredictions
          ? 'No predictions near you for ${timeOfDayHours(kigaliTime())}'
          : 'No AI predictions within '
                '${MapProvider.zoneLoadRadiusKm.round()} km of you yet';
      openSnackBar(context, message, ToastificationType.warning);
    }
  }

  void _showMarker(
    String id,
    MapProvider mapProvider,
    LatLng user,
    String? userId,
  ) {
    final matches = mapProvider.markers.where((m) => m.id == id).toList();
    if (matches.isEmpty) return;
    final zone = mapProvider.zoneById(id);
    void closeThen(VoidCallback action) {
      Navigator.of(context).pop();
      action();
    }

    final cards =
        _wideCardsKey.currentContext?.findRenderObject() as RenderBox?;
    showMapItemSheet(
      context,
      panelFrom: _wide && cards != null && cards.hasSize
          ? cards.localToGlobal(Offset.zero) & cards.size
          : null,
      marker: matches.first,
      from: user,
      extra: zone != null && !zone.isAiPrediction
          ? placedAgo(zone.createdAt, DateTime.now())
          : null,
      actions: [
        if (zone case final flag? when flag.isOwnFlag(userId))
          TextButton.icon(
            onPressed: () =>
                closeThen(() => showRemoveFlagDialog(context, flag)),
            icon: const Icon(AppIcons.delete, color: AppColors.dangerOnDark),
            label: const Text(
              'Remove flag',
              style: TextStyle(color: AppColors.dangerOnDark),
            ),
          ),
        if ((zone, userId) case (final prediction?, final uid?)
            when prediction.isAiPrediction)
          FilledButton(
            onPressed: () =>
                closeThen(() => showVoteDialog(context, prediction, uid)),
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.linkOnDark,
              foregroundColor: AppColors.secondary,
            ),
            child: const Text('Agree or disagree'),
          ),
        if ((mapProvider.hazards.where((h) => h.id == id).firstOrNull, userId)
            case (final hazard?, final uid?) when !hazard.kind.isSafetyPlace)
          TextButton(
            onPressed: () =>
                closeThen(() => showReportHazardDialog(context, hazard, uid)),
            child: const Text(
              'Report a mistake',
              style: TextStyle(color: AppColors.linkOnDark),
            ),
          ),
        if (mapProvider.hazards
                .where((h) => h.id == id && isHelpPlace(h))
                .toList()
            case [final place])
          FilledButton.icon(
            onPressed: () => closeThen(() => _walkTo(mapProvider, place)),
            icon: const Icon(AppIcons.walk),
            label: const Text('Walk there'),
          ),
      ],
    );
  }

  Future<void> _walkTo(MapProvider map, Hazard place) async {
    if (!await map.routeTo(place) && mounted) {
      openSnackBar(
        context,
        'Could not find a walking route to ${place.title}. '
        'Check your connection.',
        ToastificationType.warning,
      );
    }
  }

  String _routeText(MapProvider map) {
    final route = map.route;
    final to = map.routeTarget!.title;
    return route == null
        ? 'Finding a route to $to…'
        : '${distanceText(route.metres, away: false)}, '
              '${route.minutes} min walk to $to';
  }

  Widget _routeChip(MapProvider map) {
    const ink = AppColors.onRoute;
    return Material(
      color: AppColors.route,
      elevation: 3,
      borderRadius: AppRadius.small,
      child: Padding(
        padding: const EdgeInsets.only(left: AppSpacing.md),
        child: Row(
          children: [
            const Icon(AppIcons.walk, size: AppSizes.iconSmall, color: ink),
            const SizedBox(width: AppSpacing.sm),
            Expanded(
              child: Text(
                _routeText(map),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppTextStyles.bodySmall.copyWith(
                  color: ink,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            IconButton(
              tooltip: 'Stop directions',
              icon: const Icon(
                AppIcons.close,
                size: AppSizes.iconSmall,
                color: ink,
              ),
              onPressed: map.clearRoute,
            ),
          ],
        ),
      ),
    );
  }

  String _exploreLabel(MapProvider map, SettingsProvider settings) {
    final name = map.exploring?.name ?? '';
    if (!settings.showHazards) return name;
    if (map.loadingHazards) return '$name: finding hazards…';
    if (map.hazardProblems.length == HazardPart.values.length) {
      return '$name: hazards unavailable';
    }
    // The hazards the Dangers tab lists: hazards load for a wider area than
    // counts as near the place.
    final count = nearbyHazards(map.hazards, map.exploring!.center).length;
    return '$name: $count possible hazard${count == 1 ? '' : 's'}';
  }

  bool _hazardsFailed(MapProvider map, SettingsProvider settings) =>
      settings.showHazards &&
      !map.loadingHazards &&
      map.hazardProblems.length == HazardPart.values.length;

  /// The website's card: the place being explored, across the card's width.
  /// [hug] fits it to its text, between the top buttons on narrow screens.
  Widget _exploreBar(
    MapProvider map,
    SettingsProvider settings, {
    bool hug = false,
  }) {
    final fill = _hazardsFailed(map, settings)
        ? AppColors.warning
        : AppColors.primaryActive;
    // The text takes the camera back to the place; only the X stops.
    return Material(
      color: fill,
      borderRadius: AppRadius.card,
      clipBehavior: Clip.antiAlias,
      child: Row(
        mainAxisSize: hug ? MainAxisSize.min : MainAxisSize.max,
        children: [
          Flexible(
            fit: hug ? FlexFit.loose : FlexFit.tight,
            child: InkWell(
              onTap: map.showExplored,
              child: SizedBox(
                height: AppSizes.minTapTarget,
                child: Align(
                  widthFactor: 1,
                  alignment: Alignment.centerLeft,
                  child: Padding(
                    padding: const EdgeInsets.only(left: AppSpacing.md),
                    child: Text(
                      _exploreLabel(map, settings),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppTextStyles.bodySmall.copyWith(
                        color: AppColors.onPrimary,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'Back to my location',
            color: AppColors.onPrimary,
            icon: const Icon(AppIcons.close, size: AppSizes.iconSmall),
            onPressed: map.stopExploring,
          ),
        ],
      ),
    );
  }

  String _noSafePlaces(MapProvider map, SettingsProvider settings) {
    if (!settings.showHazards) {
      return 'Turn on Possible hazards in Settings: safe places come from '
          'the same map data.';
    }
    if (map.loadingHazards) {
      return 'Looking for police, hospitals and cameras nearby…';
    }
    return 'No police, hospitals or cameras found within 5 km in the '
        'map data.';
  }

  void _showSafePlaces(
    MapProvider map,
    SettingsProvider settings,
    LatLng user,
    String? userId,
  ) {
    showSafePlacesSheet(
      context,
      places: () => settings.showHazards ? map.hazards : const [],
      loading: () => map.loadingHazards,
      updates: map,
      from: map.exploring?.center ?? user,
      dark: settings.darkMode,
      message: () => _noSafePlaces(map, settings),
      onSelected: (place) {
        map.centerOnPoint(place.center);
        _showMarker(place.id, map, user, userId);
      },
      onWalk: (place) => _walkTo(map, place),
    );
  }

  static const double _cardTop =
      AppSpacing.screenEdge + AppSizes.minTapTarget + AppSpacing.sm;

  Widget _searchBar() =>
      MapSurface(child: _SearchBar(() => _setSearching(true)));

  void _showBarUnlessBusy() {
    if (_wide || !_ready) return;
    if (!_searching && !_selecting && !NotificationManager.isShowing) {
      _bar.show();
    }
  }

  void _onAlert() {
    if (_wide || !_ready) return;
    if (NotificationManager.isShowing) {
      _bar.hide();
    } else {
      _showBarUnlessBusy();
    }
  }

  /// The bar makes way for the alert cards only once the map is dragged
  /// far enough that the user's own position is off screen.
  void _onCameraMove(MapProvider map, LatLng center, double zoom) {
    map.updateCameraPosition(center, zoom);
    if (_wide) return;
    if (_bar.isVisible && (_fingers == 0 || !_farFromUser(map, center, zoom))) {
      return;
    }
    _bar.hide();
    _barTimer?.cancel();
    _barTimer = Timer(const Duration(seconds: 2), _showBarUnlessBusy);
  }

  bool _farFromUser(MapProvider map, LatLng center, double zoom) {
    final user = map.currentPosition;
    if (user == null) return false;
    final metresPerPixel =
        metresPerPixelAtZoom0 *
        math.cos(center.latitude * math.pi / 180) /
        math.pow(2, zoom);
    final metres = custom.Zone.calculateDistance(
      LatLng(user.latitude, user.longitude),
      center,
    );
    return metres / metresPerPixel > MediaQuery.sizeOf(context).width / 2;
  }

  void _measureCards() => WidgetsBinding.instance.addPostFrameCallback((_) {
    final height = _cardsKey.currentContext?.size?.height ?? 0;
    if (mounted && height != _cardsHeight) {
      setState(() => _cardsHeight = height);
    }
  });

  void _setSearching(bool searching) {
    setState(() => _searching = searching);
    if (_wide) return;
    if (searching) {
      _bar.hide();
    } else {
      _showBarUnlessBusy();
    }
  }

  /// Marks the map while Settings → Developer replaces the GPS.
  Widget? _testLocationChip(bool dark) {
    if (context.watch<DevSettings>().testLocation == null) return null;
    final text = AppColors.glassText(dark);
    return Chip(
      backgroundColor: AppColors.glass(dark),
      side: BorderSide(color: AppColors.glassBorder(dark)),
      avatar: Icon(AppIcons.flask, size: AppSizes.iconSmall, color: text),
      label: Text('Test location', style: TextStyle(color: text)),
    );
  }

  Widget _map(SafeMap map) => Listener(
    key: _mapKey,
    onPointerDown: (_) => _fingers++,
    onPointerUp: (_) => _fingers--,
    onPointerCancel: (_) => _fingers--,
    child: map,
  );

  @override
  Widget build(BuildContext context) {
    final mapProvider = Provider.of<MapProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final auth = context.watch<AuthService>();
    final position = mapProvider.currentPosition;
    final unavailable =
        auth.canUseMap && position == null && !mapProvider.isLoading
        ? LocationUnavailable(
            problem: mapProvider.locationProblem ?? LocationProblem.noFix,
            backgroundColor: AppColors.background(settings.darkMode),
            onRetry: () => mapProvider.checkLocationPermissions(context),
            // _onSettingsChanged then checks access again.
            onTurnOnTracking: () => settings.setLocationTracking(true),
          )
        : null;
    // Phones make the map at the user's position. The website makes it at
    // once, under the landing page, and keeps it: one map load per visit.
    if (!kIsWeb && !_ready) {
      return unavailable ??
          Center(
            child: lottie.Lottie.asset(
              LoadingOverlay.mapLoading,
              width: 250,
              height: 250,
              fit: BoxFit.contain,
            ),
          );
    }

    // Swap providers only while visible: a Google map created behind
    // Settings can stay blank on iOS. didPopNext rebuilds on return.
    final wanted = settings.effectiveMapBackend;
    if (_backend == null || (_backend != wanted && !_covered)) {
      if (_backend != null) {
        _mapInitialized = false;
        mapProvider.clearMapController();
      }
      _backend = wanted;
    }
    final backend = _backend!;
    // Required by the OSM tile licence; Google shows its own.
    final attribution = backend == MapBackend.openStreetMap
        ? const OsmAttribution()
        : null;

    if (!_ready) {
      return Scaffold(
        backgroundColor: AppColors.mapBackground(settings.darkMode),
        body: Stack(
          fit: StackFit.expand,
          children: [
            _map(
              SafeMap(
                backend: backend,
                initialCenter: LandingScreen.centre(settings),
                initialZoom: SafeMap.areaZoom,
                markers: const [],
                circles: const [],
                darkMode: settings.darkMode,
                locked3d: settings.map3d,
                interactive: false,
                onMapReady: _onMapReady,
                onLongPress: (_) {},
              ),
            ),
            if (auth.known && !auth.canUseMap)
              LandingScreen(attribution: attribution, mapReady: _mapInitialized)
            else
              unavailable ??
                  const LoadingOverlay(animation: LoadingOverlay.mapLoading),
          ],
        ),
      );
    }

    _measureCards();

    // The panels apply the alert radius.
    final user = LatLng(position!.latitude, position.longitude);
    final userId = auth.currentUser?.uid;
    final filteredDangerZones = ZoneQueries.rankByDistance(
      ZoneQueries.visibleZones(
        mapProvider.zones,
        showAiPredictions: settings.showAiPredictions,
      ),
      user,
    );
    void selectZone(custom.Zone zone) =>
        mapProvider.centerOnZone(zone, zone.type);
    final wide = _wide;
    // The dim area around a sheet or dialog isn't kept from the website's
    // map, so the map takes no drags or scrolls while one is open.
    final covered = kIsWeb && !(ModalRoute.isCurrentOf(context) ?? true);
    final hazardsShown = settings.showHazards
        ? mapProvider.hazards
        : const <Hazard>[];
    void showHazard(Hazard hazard) {
      mapProvider.centerOnPoint(hazard.center);
      _showMarker(hazard.id, mapProvider, user, userId);
    }

    // The website's buttons are solid squares on the dark surface.
    List<Widget> controls({bool square = false}) => [
      PredictionsButton(
        predictionsShown: settings.showAiPredictions,
        onPressed: _showNearbyPredictions,
        dark: square || settings.darkMode,
        square: square,
      ),
      RecenterButton(
        onPressed: mapProvider.exploring == null
            ? mapProvider.centerOnUser
            : mapProvider.stopExploring,
        dark: square || settings.darkMode,
        square: square,
        invite: mapProvider.exploring != null,
      ),
    ];
    final sos = SosButton(userLocation: user, open: kIsWeb ? _sosOpen : null);
    // The website dims the map itself while the SOS choices are open.
    final sosScrim = ValueListenableBuilder(
      valueListenable: _sosOpen,
      builder: (context, open, _) => open
          ? Positioned.fill(
              child: PointerInterceptor(
                child: ModalBarrier(
                  color: AppColors.scrim,
                  onDismiss: () => _sosOpen.value = false,
                ),
              ),
            )
          : const SizedBox.shrink(),
    );
    final placesFrom = mapProvider.exploring?.center ?? user;
    final testChip = _testLocationChip(true);
    void endSelection([LatLng? picked]) {
      setState(() => _selecting = false);
      _showBarUnlessBusy();
      // After the rebuild, which locks the 3D view again.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        mapProvider.lookBack();
        if (picked != null) mapProvider.handleMapLongPress(picked, context);
      });
    }

    final flagZoom = FlagSelection.fitZoom(
      MediaQuery.sizeOf(context),
      user,
      MapProvider.flagReach,
    );
    void flag() {
      setState(() => _selecting = true);
      if (!wide) _bar.hide();
      // After the rebuild, which unlocks the 3D view's zoom.
      WidgetsBinding.instance.addPostFrameCallback(
        (_) => mapProvider.lookDown(user, flagZoom),
      );
    }

    Widget alerts({Key? key}) => AlertsCarousel(
      key: key,
      userLocation: user,
      dangerZones: filteredDangerZones,
      onZoneSelected: selectZone,
      userId: userId,
      hazards: hazardsShown,
      hazardsFrom: placesFrom,
      onHazardSelected: showHazard,
    );
    final below =
        MediaQuery.paddingOf(context).top +
        TopBar.contentHeight +
        AppSpacing.sm;

    final screen = PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setSearching(false);
      },
      child: Scaffold(
        backgroundColor: AppColors.mapBackground(settings.darkMode),
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            _map(
              SafeMap(
                backend: backend,
                initialCenter: user,
                interactive: !covered && !_selecting,
                markers: [
                  for (final marker in mapProvider.markers)
                    marker.withDetailsTap(),
                  ZoneMapItems.userMarker(user),
                ],
                onMarkerTap: (id) => _showMarker(id, mapProvider, user, userId),
                circles: mapProvider.circles,
                polygons: mapProvider.placeOutlines,
                polylines: mapProvider.routeLines,
                darkMode: settings.darkMode,
                locked3d: settings.map3d && !_selecting,
                onMapReady: _onMapReady,
                onLongPress: (point) {
                  HapticFeedback.mediumImpact();
                  mapProvider.handleMapLongPress(point, context);
                },
                onCameraMove: (center, zoom) =>
                    _onCameraMove(mapProvider, center, zoom),
              ),
            ),
            if (_showLottie)
              const LoadingOverlay(
                animation: LoadingOverlay.predictionsLoading,
                size: 200,
              ),
            if (_selecting)
              Positioned.fill(
                child: FlagSelection(
                  user: user,
                  zoom: flagZoom,
                  reach: MapProvider.flagReach,
                  onPicked: endSelection,
                  onCancel: endSelection,
                ),
              )
            else if (wide) ...[
              Positioned(
                top: AppSpacing.screenEdge,
                left: AppSpacing.screenEdge,
                width: AppSizes.wideCard,
                child: _searchBar(),
              ),
              Positioned(
                top: _cardTop,
                left: AppSpacing.screenEdge,
                width: AppSizes.wideCard,
                // Kept while searching, so the tab and the collapse stay.
                child: Visibility(
                  visible: !_searching,
                  maintainState: true,
                  child: ConstrainedBox(
                    // Clear of the map's logo and terms at the bottom.
                    constraints: BoxConstraints(
                      maxHeight:
                          MediaQuery.sizeOf(context).height -
                          _cardTop -
                          AppSpacing.xxl,
                    ),
                    child: PlacesCard(
                      key: _wideCardsKey,
                      banners: [
                        if (testChip != null)
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                            child: Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: testChip,
                            ),
                          ),
                        if (mapProvider.exploring != null)
                          Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSpacing.md,
                              AppSpacing.sm + AppSpacing.xs,
                              AppSpacing.md,
                              AppSpacing.sm,
                            ),
                            child: _exploreBar(mapProvider, settings),
                          ),
                        if (mapProvider.routeTarget != null)
                          RouteStrip(
                            text: _routeText(mapProvider),
                            onStop: mapProvider.clearRoute,
                          ),
                      ],
                      places: safePlacesInOrder(hazardsShown, placesFrom),
                      loadingPlaces: mapProvider.loadingHazards,
                      noPlaces: _noSafePlaces(mapProvider, settings),
                      placesFrom: placesFrom,
                      exploring: mapProvider.exploring != null,
                      walkingTo: mapProvider.routeTarget?.id,
                      onPlaceSelected: showHazard,
                      onWalk: (place) => _walkTo(mapProvider, place),
                      zones: filteredDangerZones,
                      userId: userId,
                      hazards: hazardsShown,
                      onZoneSelected: selectZone,
                      onReportHazard: (hazard) =>
                          showReportHazardDialog(context, hazard, userId!),
                      onHazardSelected: (hazard) =>
                          mapProvider.centerOnPoint(hazard.center),
                      onFlag: flag,
                    ),
                  ),
                ),
              ),
              // Messages land level with the search bar, beside the card and
              // as wide as it (see messageAnchor).
              Positioned(
                top: AppSpacing.screenEdge - AppSpacing.sm,
                left: AppSpacing.screenEdge + AppSizes.wideCard,
                width: AppSizes.wideCard + 2 * AppSpacing.screenEdge,
                child: SizedBox(key: messageAnchor),
              ),
              Positioned(
                top: AppSpacing.screenEdge,
                right: AppSpacing.screenEdge,
                child: Row(
                  spacing: AppSpacing.sm,
                  children: [
                    MapSurface(
                      radius: AppRadius.card,
                      child: IconButton(
                        tooltip: 'Profile',
                        constraints: const BoxConstraints.tightFor(
                          width: AppSizes.minTapTarget,
                          height: AppSizes.minTapTarget,
                        ),
                        icon: const ProfileAvatar(),
                        onPressed: () =>
                            nextScreen(context, const ProfilePage()),
                      ),
                    ),
                    MapButton(
                      icon: AppIcons.settings,
                      tooltip: 'Settings',
                      dark: true,
                      square: true,
                      onPressed: () =>
                          nextScreen(context, const SettingsPage()),
                    ),
                  ],
                ),
              ),
              if (attribution != null)
                Positioned(
                  right: 2 * AppSpacing.screenEdge + AppSizes.minTapTarget,
                  bottom: 0,
                  child: attribution,
                ),
              Positioned(
                right: AppSpacing.screenEdge,
                bottom: AppSpacing.xxl + AppSizes.minTapTarget + AppSpacing.md,
                child: Column(
                  spacing: AppSpacing.sm,
                  children: controls(square: true),
                ),
              ),
              sosScrim,
              Positioned(
                right: AppSpacing.screenEdge,
                bottom: AppSpacing.xxl,
                child: PointerInterceptor(child: sos),
              ),
            ] else ...[
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: TopBar(
                  onLogoTap: mapProvider.toggleZoom,
                  center: mapProvider.exploring == null
                      ? _testLocationChip(settings.darkMode)
                      : Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppSpacing.sm,
                          ),
                          child: PointerInterceptor(
                            intercepting: kIsWeb,
                            child: _exploreBar(
                              mapProvider,
                              settings,
                              hug: true,
                            ),
                          ),
                        ),
                ),
              ),
              Positioned(
                top: below,
                left: 0,
                right: 0,
                child: Padding(
                  key: messageAnchor,
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.md,
                  ),
                  child: ChipTheme(
                    data: ChipTheme.of(context).copyWith(
                      backgroundColor: AppColors.glass(settings.darkMode),
                      side: BorderSide(
                        color: AppColors.glassBorder(settings.darkMode),
                      ),
                      labelStyle: TextStyle(
                        color: AppColors.glassText(settings.darkMode),
                      ),
                      iconTheme: IconThemeData(
                        color: AppColors.glassText(settings.darkMode),
                      ),
                      deleteIconColor: AppColors.glassMuted(settings.darkMode),
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      spacing: AppSpacing.sm,
                      runSpacing: AppSpacing.sm,
                      children: [
                        for (final chip in [
                          if (mapProvider.exploring != null)
                            ?_testLocationChip(settings.darkMode),
                          if (mapProvider.routeTarget != null)
                            _routeChip(mapProvider),
                        ])
                          PointerInterceptor(intercepting: kIsWeb, child: chip),
                      ],
                    ),
                  ),
                ),
              ),
              BottomBarBodyPadding(
                // Builder: the bar's scope is below this widget.
                child: Builder(
                  builder: (context) => ValueListenableBuilder<double>(
                    valueListenable: BottomBarScope.of(context).barHeight,
                    builder: (context, bar, child) => AnimatedPadding(
                      duration: _swap,
                      curve: Curves.easeInOutCubic,
                      padding: EdgeInsets.only(
                        bottom: _barShown
                            ? 0
                            : math.max(
                                0.0,
                                MediaQuery.paddingOf(context).bottom +
                                    2 * AppSpacing.sm +
                                    _cardsHeight -
                                    bar +
                                    MapControls.dropBy,
                              ),
                      ),
                      child: child,
                    ),
                    child: MapControls(
                      attribution: attribution,
                      controls: controls(),
                      sos: PointerInterceptor(intercepting: kIsWeb, child: sos),
                    ),
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: MediaQuery.paddingOf(context).bottom + AppSpacing.sm,
                child: IgnorePointer(
                  ignoring: _barShown,
                  child: AnimatedSlide(
                    offset: _barShown ? const Offset(0, 1.5) : Offset.zero,
                    duration: _swap,
                    curve: Curves.easeInOutCubic,
                    child: AnimatedOpacity(
                      opacity: _barShown ? 0 : 1,
                      duration: _swap,
                      // Hidden cards would still block the map.
                      child: PointerInterceptor(
                        intercepting: kIsWeb && !_barShown,
                        child: alerts(key: _cardsKey),
                      ),
                    ),
                  ),
                ),
              ),
            ],
            if (_searching)
              Positioned(
                top: wide ? AppSpacing.screenEdge : 0,
                left: wide ? AppSpacing.screenEdge : 0,
                right: wide ? null : 0,
                width: wide ? AppSizes.wideCard : null,
                child: PointerInterceptor(
                  intercepting: kIsWeb,
                  child: PlaceSearchPanel(
                    near: user,
                    dark: wide || settings.darkMode,
                    dropdown: wide,
                    onClose: () => _setSearching(false),
                    onPicked: (place) {
                      _setSearching(false);
                      mapProvider.explore(place);
                    },
                  ),
                ),
              ),
          ],
        ),
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: settings.darkMode
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: AnimatedContainer(
        duration: AppMotion.long,
        decoration: BoxDecoration(
          border: Border.all(
            color: mapProvider.isInDangerZone
                ? AppColors.danger
                : Colors.transparent,
            width: mapProvider.isInDangerZone ? 8.0 : 0.0,
          ),
        ),
        child: Theme(
          data: AppTheme.chrome(Theme.of(context)),
          child: wide
              ? screen
              : Stack(
                  fit: StackFit.expand,
                  children: [
                    MapBottomBar(
                      controller: _bar,
                      onVisibilityChanged: (shown) =>
                          setState(() => _barShown = shown),
                      userLocation: user,
                      dangerZones: filteredDangerZones,
                      onZoneSelected: selectZone,
                      onSearch: () => _setSearching(true),
                      onFlag: flag,
                      onSafePlaces: () =>
                          _showSafePlaces(mapProvider, settings, user, userId),
                      onProfile: () => nextScreen(context, const ProfilePage()),
                      profileIcon: const ProfileAvatar(),
                      hazards: hazardsShown,
                      hazardsFrom: mapProvider.exploring?.center ?? user,
                      onHazardSelected: showHazard,
                      body: screen,
                    ),
                    // Over the bottom bar too, like the app's own scrim.
                    if (kIsWeb) sosScrim,
                  ],
                ),
        ),
      ),
    );
  }
}

/// The website's search field, led by the app's logo, which turns into a
/// magnifier while the pointer is over the field or it has focus.
class _SearchBar extends StatefulWidget {
  final VoidCallback onTap;

  const _SearchBar(this.onTap);

  @override
  State<_SearchBar> createState() => _SearchBarState();
}

class _SearchBarState extends State<_SearchBar> {
  bool _hovered = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final muted = AppColors.glassMuted(true);
    return Semantics(
      button: true,
      label: 'Search a place',
      excludeSemantics: true,
      child: InkWell(
        onTap: widget.onTap,
        onHover: (hovered) => setState(() => _hovered = hovered),
        onFocusChange: (focused) => setState(() => _focused = focused),
        child: Padding(
          padding: const EdgeInsets.all(AppSpacing.md - AppSpacing.xs),
          child: Row(
            spacing: AppSpacing.md - AppSpacing.xs,
            children: [
              AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : AppMotion.short,
                child: _hovered || _focused
                    ? Icon(
                        AppIcons.search,
                        key: const ValueKey('search'),
                        color: muted,
                      )
                    : Image.asset(
                        'assets/images/mark_dark.png',
                        key: const ValueKey('logo'),
                        width: AppSizes.icon,
                        height: AppSizes.icon,
                      ),
              ),
              Text(
                'Search a place',
                style: AppTextStyles.body.copyWith(color: muted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
