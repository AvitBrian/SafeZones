import 'dart:async';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show compute;
import 'package:flutter_compass/flutter_compass.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:provider/provider.dart';
import 'package:safezones/models/zone_model.dart';
import 'package:safezones/providers/settings_provider.dart';
import 'package:safezones/services/auth_service.dart';
import 'package:safezones/services/firestore_service.dart';
import '../map/map_items.dart';
import '../map/safe_map.dart';
import '../map/safe_map_controller.dart';
import '../map/zone_map_items.dart';
import '../models/hazard.dart';
import '../models/place.dart';
import '../models/zone_clustering.dart';
import '../models/zone_queries.dart';
import '../services/google_places_source.dart';
import '../services/hazard_source.dart';
import '../services/location_service.dart';
import '../services/route_service.dart';
import '../services/weather_service.dart';
import '../utils/snack_bar.dart';
import '../utils/time_of_day.dart';
import '../widgets/flag_dialogs.dart';
import '../widgets/notification_manager.dart';

part 'map_provider_camera.dart';
part 'map_provider_explore.dart';
part 'map_provider_flagging.dart';
part 'map_provider_hazards.dart';
part 'map_provider_location.dart';
part 'map_provider_route.dart';
part 'map_provider_zones.dart';

/// Zones around the user, their map items and alerts; the rest is in the
/// part files, as extensions.
class MapProvider with ChangeNotifier {
  final GooglePlacesSource _places = GooglePlacesSource();
  final Map<String, Zone> _flaggedZones = {};
  final FirestoreService _firestoreService = FirestoreService();
  final WeatherService _weatherService = WeatherService();
  late final HazardSource _hazardSource =
      HazardSource(safePlaces: _places.safePlaces);

  List<Hazard> _hazards = [];
  LatLng? _hazardsAt;
  bool _loadingHazards = false;
  Set<HazardPart> _hazardProblems = {};
  Place? _explore;
  final RouteService _routes = RouteService();
  Hazard? _routeTo;
  WalkingRoute? _route;
  LatLng? _routeFrom;
  StreamSubscription<CompassEvent>? _compass;
  double? _heading;

  SafeMapController? _mapController;
  LatLng? _cameraCenter;
  double? _cameraZoom;
  List<SafeMapCircle> _circles = [];
  List<SafeMapMarker> _markers = [];
  List<Zone> _zones = [];
  final Set<String> _notifiedZones = {};
  Position? _currentPosition;
  StreamSubscription<Position>? _positionSubscription;
  String _notifiedZoneId = "";
  bool _isLoading = true;
  bool _checkingLocation = false;
  LocationProblem? _locationProblem;
  int _hiddenOldFlags = 0;
  bool _isWarningActive = false;
  bool _isInDangerZone = false;
  bool _firebaseDataLoaded = false;
  bool _isLoadingZones = false;
  LatLng? _lastZoneLoadPosition;
  SettingsProvider? _settings;

  static const double zoneLoadRadiusKm = 5;
  static const double zoneRefreshDistanceMeters = 1000;
  static const double arrivedWithin = 30;
  static const double rerouteAfter = 40;
  static const double walkZoom = 18;

  /// Degrees the phone must turn before the map turns with it.
  static const double turnBy = 15;

  bool get firebaseDataLoaded => _firebaseDataLoaded;

  List<SafeMapCircle> get circles => _circles;

  List<SafeMapMarker> get markers => _markers;

  List<Hazard> get hazards => _hazards;

  Set<HazardPart> get hazardProblems => _hazardProblems;

  bool get loadingHazards => _loadingHazards;

  /// The searched place, or null at the user's location.
  Place? get exploring => _explore;

  /// The safe place being walked to, if any.
  Hazard? get routeTarget => _routeTo;

  WalkingRoute? get route => _route;

  List<SafeMapPolyline> get routeLines =>
      _route == null ? const [] : [ZoneMapItems.routeLine(_route!)];

  List<SafeMapPolygon> get placeOutlines =>
      _explore == null ? const [] : ZoneMapItems.placeOutlines(_explore!);

  List<Zone> get zones => _zones;

  Map<String, Zone> get flaggedZones => _flaggedZones;

  Position? get currentPosition => _currentPosition;

  LatLng? get currentCameraCenter => _cameraCenter;

  double? get currentCameraZoom => _cameraZoom;

  String get notifiedZoneId => _notifiedZoneId;

  bool get isLoading => _isLoading;

  /// Loaded flags older than the "show flags from" setting.
  int get hiddenOldFlags => _hiddenOldFlags;

  LocationProblem? get locationProblem => _locationProblem;

  bool get isWarningActive => _isWarningActive;

  bool get isInDangerZone => _isInDangerZone;

  bool get notifiedZoneIsPrediction =>
      _flaggedZones[_notifiedZoneId]?.isAiPrediction ?? false;

  /// Defaults only if the map is used before [checkLocationPermissions].
  SettingsProvider get _activeSettings => _settings ??= SettingsProvider();

  List<String> dangerTypes = [
    'Theft',
    'Assault',
    'Accident',
    'Natural Hazard',
    'Other'
  ];

  /// Lets the part files notify listeners.
  void _notify() => notifyListeners();

  void snoozeAlert() {
    _isWarningActive = false;
    _notifiedZones.clear();
    _notifiedZoneId = "";
    notifyListeners();
  }
}
