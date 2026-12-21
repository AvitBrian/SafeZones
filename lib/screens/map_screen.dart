import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_floating_bottom_bar/flutter_floating_bottom_bar.dart';
import 'package:flutter/services.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:lottie/lottie.dart' as lottie;
import 'package:provider/provider.dart';

import '../map/map_backend.dart';
import '../map/safe_map.dart';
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
import '../utils/snack_bar.dart';
import '../utils/time_of_day.dart';
import '../widgets/alert_carousel.dart';
import '../widgets/glass.dart';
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
import '../widgets/map_buttons.dart';
import '../widgets/profile_avatar.dart';
import '../utils/next_screen.dart';
import '../widgets/top_panel.dart';
import '../widgets/notification_manager.dart';
import '../widgets/warning_sync.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  /// The website on a computer screen floats its panels over a full map;
  /// phones and narrow windows keep the app's layout.
  static bool wideLayout(Size size, {bool web = kIsWeb}) =>
      web && size.width >= 960;

  /// Width of the cards down the left side of the wide layout.
  static const double wideCardWidth = 400;

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> with RouteAware {
  bool _showLottie = false;
  bool _mapInitialized = false;
  SettingsProvider? _settings;
  DevSettings? _dev;
  MapProvider? _mapProvider;
  bool? _tracking;
  int? _flagAge;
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
  bool _placesOpen = true;
  bool _flagHint = true;
  late final Timer _flagHintTimer;

  bool get _wide => MapScreen.wideLayout(MediaQuery.sizeOf(context));

  @override
  void initState() {
    super.initState();
    _initializeMap();
    NotificationManager.alertingZone.addListener(_onAlert);
    _flagHintTimer = Timer(
      const Duration(seconds: 8),
      () => setState(() => _flagHint = false),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Runs more than once; keep the reference so dispose needn't use context.
    final settings = Provider.of<SettingsProvider>(context, listen: false);
    if (!identical(settings, _settings)) {
      _settings?.removeListener(_onSettingsChanged);
      _settings = settings;
      _tracking = settings.locationTracking;
      _flagAge = settings.flagMaxAgeDays;
      settings.addListener(_onSettingsChanged);
    }
    _mapProvider = Provider.of<MapProvider>(context, listen: false);
    final dev = Provider.of<DevSettings>(context, listen: false);
    if (!identical(dev, _dev)) {
      _dev?.removeListener(_onTestLocationChanged);
      _dev = dev..addListener(_onTestLocationChanged);
    }
    final route = ModalRoute.of(context);
    if (route != null) routeObserver.subscribe(this, route);
  }

  @override
  void didPushNext() => _covered = true;

  @override
  void didPopNext() {
    // Rebuild so a map provider chosen in Settings takes effect.
    if (mounted) setState(() => _covered = false);
  }

  @override
  void dispose() {
    routeObserver.unsubscribe(this);
    _dev?.removeListener(_onTestLocationChanged);
    _settings?.removeListener(_onSettingsChanged);
    _mapProvider?.clearMapController();
    NotificationManager.alertingZone.removeListener(_onAlert);
    _barTimer?.cancel();
    _flagHintTimer.cancel();
    _bar.dispose();
    super.dispose();
  }

  void _onTestLocationChanged() {
    final settings = _settings;
    if (!mounted || settings == null) return;
    Provider.of<MapProvider>(
      context,
      listen: false,
    ).checkLocationPermissions(settings, context);
  }

  void _onSettingsChanged() {
    final settings = _settings;
    if (!mounted || settings == null) return;
    final mapProvider = Provider.of<MapProvider>(context, listen: false);
    if (_tracking != settings.locationTracking) {
      _tracking = settings.locationTracking;
      mapProvider.checkLocationPermissions(settings, context);
    }
    if (_flagAge != settings.flagMaxAgeDays) {
      _flagAge = settings.flagMaxAgeDays;
      mapProvider.applyFlagAge(settings);
      return;
    }
    mapProvider.updateMap(settings);
  }

  Future<void> _initializeMap() async {
    // Wait a frame so the providers are in place.
    await Future<void>.delayed(Duration.zero);

    if (!mounted) return;

    final mapProvider = Provider.of<MapProvider>(context, listen: false);
    final settings = Provider.of<SettingsProvider>(context, listen: false);

    mapProvider.checkLocationPermissions(settings, context);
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
      openSnackBar(context, 'Could not load predictions', AppColors.danger);
    } else if (!settings.showAiPredictions) {
      openSnackBar(
        context,
        'AI predictions are turned off in Settings',
        AppColors.warning,
      );
    } else if (!mapProvider.centerOnClosestPrediction(settings)) {
      final message = mapProvider.hasUnexpiredPredictions
          ? 'No predictions near you for ${timeOfDayHours(kigaliTime())}'
          : 'No AI predictions within '
                '${MapProvider.zoneLoadRadiusKm.round()} km of you yet';
      openSnackBar(context, message, AppColors.warning);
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
        AppColors.warning,
      );
    }
  }

  static String _length(double metres) => metres < 1000
      ? '${(metres / 10).round() * 10} m'
      : '${(metres / 1000).toStringAsFixed(1)} km';

  Widget _routeChip(MapProvider map) {
    const ink = AppColors.onRoute;
    final route = map.route;
    final to = map.routeTarget!.title;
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
                route == null
                    ? 'Finding a route to $to…'
                    : '${_length(route.metres)}, ${route.minutes} min walk to $to',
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
              icon: const Icon(AppIcons.close, size: 18, color: ink),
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
    final count = map.hazards.where((h) => !h.kind.isSafetyPlace).length;
    return '$name: $count possible hazard${count == 1 ? '' : 's'}';
  }

  Widget _exploreChip(MapProvider map, SettingsProvider settings) {
    final failed =
        settings.showHazards &&
        !map.loadingHazards &&
        map.hazardProblems.length == HazardPart.values.length;
    final fill = AppColors.snackBackground(
      failed ? AppColors.warning : AppColors.primary,
    );
    final ink = AppColors.onColor(fill);
    return InputChip(
      backgroundColor: fill,
      side: BorderSide.none,
      shape: const RoundedRectangleBorder(borderRadius: AppRadius.small),
      avatar: Icon(
        failed ? AppIcons.warningOutline : AppIcons.explore,
        size: AppSizes.iconSmall,
        color: ink,
      ),
      label: Text(
        _exploreLabel(map, settings),
        style: AppTextStyles.bodySmall.copyWith(color: ink),
      ),
      deleteIcon: Icon(AppIcons.close, size: 18, color: ink),
      deleteButtonTooltipMessage: 'Back to my location',
      onDeleted: map.stopExploring,
      onPressed: map.stopExploring,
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

  Widget _safePlacesCard(
    MapProvider map,
    SettingsProvider settings,
    LatLng user,
    String? userId,
  ) {
    final dark = settings.darkMode;
    final from = map.exploring?.center ?? user;
    final places = safePlacesInOrder(
      settings.showHazards ? map.hazards : const [],
      from,
    );
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.55,
      ),
      child: Glass(
        dark: dark,
        child: SafePlacesList(
          places: places,
          busy: map.loadingHazards && places.isEmpty,
          message: _noSafePlaces(map, settings),
          from: from,
          dark: dark,
          collapsed: !_placesOpen,
          labelledWalk: true,
          walkingTo: map.routeTarget?.id,
          action: IconButton(
            tooltip: _placesOpen ? 'Hide safe places' : 'Show safe places',
            color: AppColors.glassMuted(dark),
            icon: AnimatedRotation(
              turns: _placesOpen ? -0.25 : 0.25,
              duration: AppMotion.short,
              child: const Icon(AppIcons.chevronRight),
            ),
            onPressed: () => setState(() => _placesOpen = !_placesOpen),
          ),
          onSelected: (place) {
            map.centerOnPoint(place.center);
            _showMarker(place.id, map, user, userId);
          },
          onWalk: (place) => _walkTo(map, place),
        ),
      ),
    );
  }

  /// The logo and the search box together are as wide as the cards below.
  static const double _searchWidth =
      _wideCardWidth - AppSizes.minTapTarget - AppSpacing.sm;

  Widget _searchBox(bool dark) => SizedBox(
    width: _searchWidth,
    height: AppSizes.minTapTarget,
    child: Glass(
      dark: dark,
      radius: AppRadius.panel,
      child: Semantics(
        button: true,
        label: 'Search a place',
        excludeSemantics: true,
        child: InkWell(
          onTap: () => _setSearching(true),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
            child: Row(
              children: [
                Icon(AppIcons.search, color: AppColors.glassMuted(dark)),
                const SizedBox(width: AppSpacing.sm),
                Text(
                  'Search a place',
                  style: AppTextStyles.body.copyWith(
                    color: AppColors.glassMuted(dark),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _profileButton(bool dark) => Glass(
    dark: dark,
    oval: true,
    child: IconButton(
      tooltip: 'Profile',
      constraints: const BoxConstraints.tightFor(
        width: AppSizes.minTapTarget,
        height: AppSizes.minTapTarget,
      ),
      icon: const ProfileAvatar(),
      onPressed: () => nextScreen(context, const ProfilePage()),
    ),
  );

  void _showBarUnlessBusy() {
    if (_wide) return;
    if (!_searching && !NotificationManager.isShowing) _bar.show();
  }

  void _onAlert() {
    if (_wide) return;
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
        156543.03 *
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
  Widget? _testLocationChip(SettingsProvider settings) {
    if (context.watch<DevSettings>().testLocation == null) return null;
    final text = AppColors.glassText(settings.darkMode);
    return Chip(
      backgroundColor: AppColors.glass(settings.darkMode),
      side: BorderSide(color: AppColors.glassBorder(settings.darkMode)),
      avatar: Icon(AppIcons.flask, size: AppSizes.iconSmall, color: text),
      label: Text('Test location', style: TextStyle(color: text)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final mapProvider = Provider.of<MapProvider>(context);
    final settings = Provider.of<SettingsProvider>(context);
    final position = mapProvider.currentPosition;
    if (position == null && !mapProvider.isLoading) {
      return LocationUnavailable(
        problem: mapProvider.locationProblem ?? LocationProblem.noFix,
        backgroundColor: AppColors.background(settings.darkMode),
        onRetry: () => mapProvider.checkLocationPermissions(settings, context),
        // _onSettingsChanged then checks access again.
        onTurnOnTracking: () => settings.setLocationTracking(true),
      );
    }
    if (!mapProvider.firebaseDataLoaded || position == null) {
      return Center(
        child: lottie.Lottie.asset(
          LoadingOverlay.mapLoading,
          width: 250,
          height: 250,
          fit: BoxFit.contain,
        ),
      );
    }

    SystemChrome.setSystemUIOverlayStyle(
      settings.darkMode
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
    );
    syncWarningBanner(context, mapProvider);
    _measureCards();

    // The panels apply the alert radius.
    final user = LatLng(position.latitude, position.longitude);
    final userId = context.watch<AuthService>().currentUser?.uid;
    final filteredDangerZones = ZoneQueries.rankByDistance(
      ZoneQueries.visibleZones(
        mapProvider.zones,
        showAiPredictions: settings.showAiPredictions,
      ),
      user,
    );
    // Swap providers only while visible: a Google map created behind
    // Settings can stay blank on iOS. didPopNext rebuilds on return.
    final wanted = settings.effectiveMapBackend;
    if (_backend == null || (_backend != wanted && !_covered)) {
      if (_backend != null) {
        // Loading overlay until the new map is ready.
        _mapInitialized = false;
        mapProvider.clearMapController();
      }
      _backend = wanted;
    }
    final backend = _backend!;
    void selectZone(custom.Zone zone) =>
        mapProvider.centerOnZone(zone, zone.type);
    final wide = _wide;
    final hazardsShown = settings.showHazards
        ? mapProvider.hazards
        : const <Hazard>[];
    void showHazard(Hazard hazard) {
      mapProvider.centerOnPoint(hazard.center);
      _showMarker(hazard.id, mapProvider, user, userId);
    }

    // Required by the OSM tile licence; Google shows its own.
    final attribution = backend == MapBackend.openStreetMap
        ? const OsmAttribution()
        : null;
    final controls = <Widget>[
      PredictionsButton(
        predictionsShown: settings.showAiPredictions,
        onPressed: _showNearbyPredictions,
        dark: settings.darkMode,
      ),
      RecenterButton(
        onPressed: mapProvider.exploring == null
            ? mapProvider.centerOnUser
            : mapProvider.stopExploring,
        dark: settings.darkMode,
      ),
    ];
    final sos = SosButton(userLocation: position);
    Widget alerts({Key? key, double inset = AppSpacing.screenEdge}) =>
        AlertsCarousel(
          key: key,
          inset: inset,
          userLocation: position,
          dangerZones: filteredDangerZones,
          onZoneSelected: selectZone,
          userId: userId,
          hazards: hazardsShown,
          hazardsFrom: mapProvider.exploring?.center ?? user,
          onHazardSelected: showHazard,
        );
    final below = MediaQuery.paddingOf(context).top + TopBar.contentHeight + 8;

    final screen = PopScope(
      canPop: !_searching,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _setSearching(false);
      },
      child: Scaffold(
        backgroundColor: AppColors.chrome,
        resizeToAvoidBottomInset: false,
        body: Stack(
          children: [
            Listener(
              onPointerDown: (_) => _fingers++,
              onPointerUp: (_) => _fingers--,
              onPointerCancel: (_) => _fingers--,
              child: SafeMap(
                backend: backend,
                initialCenter: user,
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
                locked3d: settings.map3d,
                onMapReady: (controller) {
                  mapProvider.setMapController(controller);
                  setState(() => _mapInitialized = true);
                },
                onLongPress: (point) {
                  HapticFeedback.mediumImpact();
                  mapProvider.handleMapLongPress(point, context);
                },
                onCameraMove: (center, zoom) =>
                    _onCameraMove(mapProvider, center, zoom),
              ),
            ),
            if (!_mapInitialized)
              const LoadingOverlay(animation: LoadingOverlay.mapLoading),
            if (_showLottie)
              const LoadingOverlay(
                animation: LoadingOverlay.predictionsLoading,
                size: 200,
              ),
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              child: TopBar(
                busy: mapProvider.isLoading || mapProvider.loadingHazards,
                onLogoTap: mapProvider.toggleZoom,
                center: _testLocationChip(settings),
                leading: wide ? _searchBox(settings.darkMode) : null,
                trailing: wide ? _profileButton(settings.darkMode) : null,
              ),
            ),
            Positioned(
              top: below,
              left: wide ? _wideCardWidth + 2 * AppSpacing.screenEdge : 0,
              right: 0,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md),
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
                      if (mapProvider.exploring != null)
                        _exploreChip(mapProvider, settings),
                      if (mapProvider.routeTarget != null)
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxWidth: wide ? 520 : double.infinity,
                          ),
                          child: _routeChip(mapProvider),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            if (wide) ...[
              if (!_searching)
                Positioned(
                  top: below,
                  left: AppSpacing.screenEdge,
                  width: _wideCardWidth,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: AppSpacing.md,
                    children: [
                      _safePlacesCard(mapProvider, settings, user, userId),
                      SizedBox(key: _wideCardsKey, child: alerts(inset: 0)),
                    ],
                  ),
                ),
              if (attribution != null)
                Positioned(
                  right: 2 * AppSpacing.screenEdge + AppSizes.mapButton,
                  bottom: 0,
                  child: attribution,
                ),
              Positioned(
                right: AppSpacing.screenEdge,
                bottom: AppSpacing.screenEdge,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  spacing: AppSpacing.sm,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: AppSpacing.sm,
                      children: [
                        IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _flagHint ? 1 : 0,
                            duration: AppMotion.long,
                            child: const _Hint('Click + to flag where you are'),
                          ),
                        ),
                        MapButton(
                          icon: AppIcons.add,
                          tooltip: 'Flag where you are',
                          dark: settings.darkMode,
                          onPressed: () =>
                              mapProvider.handleMapLongPress(user, context),
                        ),
                      ],
                    ),
                    ...controls,
                    sos,
                  ],
                ),
              ),
            ] else ...[
              BottomBarBodyPadding(
                // Builder: the bar's scope is below this widget.
                child: Builder(
                  builder: (context) => ValueListenableBuilder<double>(
                    valueListenable: BottomBarScope.of(context).barHeight,
                    builder: (context, bar, child) => AnimatedPadding(
                      duration: _swap,
                      curve: Curves.easeInOutCubic,
                      // Just clear of the cards that take the bar's place.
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
                      controls: controls,
                      sos: sos,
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
                      child: alerts(key: _cardsKey),
                    ),
                  ),
                ),
              ),
            ],
            if (_searching)
              Positioned(
                top: wide
                    ? MediaQuery.paddingOf(context).top + AppSpacing.sm
                    : 0,
                left: wide
                    ? AppSpacing.screenEdge +
                          AppSizes.minTapTarget +
                          AppSpacing.sm
                    : 0,
                right: wide ? null : 0,
                width: wide ? _searchWidth : null,
                child: PlaceSearchPanel(
                  near: user,
                  dark: settings.darkMode,
                  dropdown: wide,
                  onClose: () => _setSearching(false),
                  onPicked: (place) {
                    _setSearching(false);
                    mapProvider.explore(place);
                  },
                ),
              ),
          ],
        ),
      ),
    );

    return AnimatedContainer(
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
            : MapBottomBar(
                controller: _bar,
                onVisibilityChanged: (shown) =>
                    setState(() => _barShown = shown),
                userLocation: position,
                dangerZones: filteredDangerZones,
                onZoneSelected: selectZone,
                onSearch: () => _setSearching(true),
                onFlag: () => mapProvider.handleMapLongPress(user, context),
                onSafePlaces: () =>
                    _showSafePlaces(mapProvider, settings, user, userId),
                onProfile: () => nextScreen(context, const ProfilePage()),
                profileIcon: const ProfileAvatar(),
                hazards: hazardsShown,
                hazardsFrom: mapProvider.exploring?.center ?? user,
                onHazardSelected: showHazard,
                body: screen,
              ),
      ),
    );
  }

  static const double _wideCardWidth = MapScreen.wideCardWidth;
}

class _Hint extends StatelessWidget {
  final String text;

  const _Hint(this.text);

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      color: AppColors.chromeRaised,
      borderRadius: AppRadius.small,
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.sm,
      ),
      child: Text(
        text,
        style: AppTextStyles.bodySmall.copyWith(color: AppColors.onPrimary),
      ),
    ),
  );
}
