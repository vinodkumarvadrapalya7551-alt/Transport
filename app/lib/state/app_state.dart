import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import '../config/api_config.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../services/api_service.dart';
import '../services/location_service.dart';
import '../services/storage_service.dart';

class AppState extends ChangeNotifier {
  final StorageService _storage = StorageService();
  final LocationService _location = LocationService();
  late final ApiService api;

  String language = 'en';
  bool largeText = false;
  String vehicleType = 'car_petrol';
  String apiBaseUrl = ApiConfig.defaultBaseUrl;

  AppUser? user;
  bool loadingInit = true;
  String? errorMessage;

  // Map / Navigation state
  int selectedNavIndex = 0; // 0=Map, 1=Plan, 2=Lines, 3=Nearby, 4=Alerts, 5=Settings, 6=Admin
  LatLng userLocation = const LatLng(ApiConfig.defaultLat, ApiConfig.defaultLng);
  bool hasGpsLocation = false;
  bool hasManualLocation = false;
  bool get hasMapLocation => hasGpsLocation || hasManualLocation;
  bool locating = false;
  String? locationNotice;
  double? headingDegrees;
  bool navigationActive = false;
  StreamSubscription<Position>? _positionSubscription;
  bool _refreshingLocationData = false;
  bool _disposed = false;

  // Data
  List<TransitStop> stops = [];
  List<TransitRoute> routes = [];
  List<TransportFacility> facilities = [];
  List<TransitAlert> alerts = [];

  // Map overlays
  TransitRoute? highlightedLine;
  JourneyOption? selectedJourney;
  TransportFacility? directionsTarget;

  // Journey planner state
  TransitStop? fromStop;
  TransitStop? toStop;
  bool useGpsAsStart = false;
  String sortBy = 'fastest'; // fastest | cheapest | fewest_transfers
  String searchScope = 'all'; // all (world + local) | local
  bool planning = false;
  List<JourneyOption> journeyOptions = [];

  // Nearby filter
  String nearbyFilter = 'all';

  AppState() {
    api = ApiService(baseUrl: apiBaseUrl);
  }

  String tr(String key) => AppStrings.t(language, key);

  Future<void> initialize() async {
    loadingInit = true;
    errorMessage = null;
    notifyListeners();

    language = await _storage.getLanguage();
    largeText = await _storage.getLargeText();
    vehicleType = await _storage.getVehicleType();
    final savedUrl = await _storage.getApiUrl();
    if (savedUrl != null && savedUrl.isNotEmpty) {
      apiBaseUrl = savedUrl;
      api.baseUrl = savedUrl;
    }

    final savedToken = await _storage.getToken();
    if (savedToken != null && savedToken.isNotEmpty) {
      api.token = savedToken;
      try {
        user = await api.fetchMe();
      } catch (_) {
        await _storage.setToken(null);
        api.token = null;
      }
    }

    // Ask for GPS before loading location-sensitive stops and facilities so
    // the first map view is centered on the device instead of Bengaluru's demo center.
    locationNotice = tr('locating');
    final initialLocation = await _location.getCurrentLocation();
    if (initialLocation.success && initialLocation.position != null) {
      userLocation = initialLocation.position!;
      hasGpsLocation = true;
      hasManualLocation = false;
      headingDegrees = initialLocation.headingDegrees;
      locationNotice =
          'GPS: ${userLocation.latitude.toStringAsFixed(4)}, ${userLocation.longitude.toStringAsFixed(4)}';
    } else {
      locationNotice = initialLocation.error ?? tr('locationFailed');
    }

    await refreshAllData();
    if (hasGpsLocation) _startLocationTracking();
    loadingInit = false;
    notifyListeners();
  }

  Future<void> refreshAllData() async {
    errorMessage = null;
    try {
      final results = await Future.wait([
        api.fetchStops(lat: userLocation.latitude, lng: userLocation.longitude),
        api.fetchRoutes(),
        api.fetchNearbyFacilities(
          lat: userLocation.latitude,
          lng: userLocation.longitude,
          type: nearbyFilter,
        ),
        api.fetchAlerts(),
      ]);
      stops = results[0] as List<TransitStop>;
      routes = results[1] as List<TransitRoute>;
      facilities = results[2] as List<TransportFacility>;
      alerts = results[3] as List<TransitAlert>;

      // Pre-select sensible defaults on first load for instant demo
      if (fromStop == null && stops.isNotEmpty) {
        fromStop = stops.firstWhere(
          (s) => s.code == 'MAJ',
          orElse: () => stops.first,
        );
      }
      if (toStop == null && stops.length > 1) {
        toStop = stops.firstWhere(
          (s) => s.code == 'WFD',
          orElse: () => stops.last,
        );
      }
    } catch (e) {
      errorMessage = '${tr('noInternet')}\n(${e.toString()})';
    }
    notifyListeners();
  }

  Future<void> refreshFacilities() async {
    try {
      facilities = await api.fetchNearbyFacilities(
        lat: userLocation.latitude,
        lng: userLocation.longitude,
        type: nearbyFilter,
      );
      notifyListeners();
    } catch (e) {
      errorMessage = e.toString();
      notifyListeners();
    }
  }

  Future<void> setNearbyFilter(String type) async {
    nearbyFilter = type;
    notifyListeners();
    await refreshFacilities();
  }

  Future<bool> locateWithGps() async {
    locating = true;
    locationNotice = tr('locating');
    notifyListeners();

    final res = await _location.getCurrentLocation();
    locating = false;
    if (res.success && res.position != null) {
      userLocation = res.position!;
      hasGpsLocation = true;
      hasManualLocation = false;
      headingDegrees = res.headingDegrees;
      locationNotice =
          'GPS: ${userLocation.latitude.toStringAsFixed(4)}, ${userLocation.longitude.toStringAsFixed(4)}';
      await refreshAllData();
      _startLocationTracking();
      return true;
    } else {
      locationNotice = res.error ?? tr('locationFailed');
      notifyListeners();
      return false;
    }
  }

  void _startLocationTracking() {
    _positionSubscription?.cancel();
    _positionSubscription = _location.positionStream.listen(
      (position) {
        final previous = userLocation;
        userLocation = LatLng(position.latitude, position.longitude);
        hasGpsLocation = true;
        hasManualLocation = false;
        if (position.heading.isFinite && position.heading >= 0) {
          headingDegrees = position.heading;
        }
        locationNotice =
            'GPS: ${userLocation.latitude.toStringAsFixed(5)}, ${userLocation.longitude.toStringAsFixed(5)}';
        if (!_disposed) notifyListeners();
        final movedMeters = Distance().as(LengthUnit.Meter, previous, userLocation);
        if (movedMeters >= 300) _refreshLocationData();
      },
      onError: (Object error) {
        locationNotice = 'Live location paused: $error';
        if (!_disposed) notifyListeners();
      },
    );
  }

  Future<void> _refreshLocationData() async {
    if (_refreshingLocationData || _disposed) return;
    _refreshingLocationData = true;
    final location = userLocation;
    try {
      final results = await Future.wait([
        api.fetchStops(lat: location.latitude, lng: location.longitude),
        api.fetchNearbyFacilities(
          lat: location.latitude,
          lng: location.longitude,
          type: nearbyFilter,
        ),
      ]);
      if (_disposed) return;
      stops = results[0] as List<TransitStop>;
      facilities = results[1] as List<TransportFacility>;
      notifyListeners();
    } catch (_) {
      // Keep the last nearby results visible while the network is unavailable.
    } finally {
      _refreshingLocationData = false;
    }
  }

  Future<void> startNavigation() async {
    if (!hasGpsLocation && !await locateWithGps()) return;
    navigationActive = true;
    selectedNavIndex = 0;
    notifyListeners();
  }

  void stopNavigation() {
    navigationActive = false;
    notifyListeners();
  }

  void setManualLocation(TransitStop stop) {
    _positionSubscription?.cancel();
    _positionSubscription = null;
    userLocation = stop.point;
    hasGpsLocation = false;
    hasManualLocation = true;
    headingDegrees = null;
    navigationActive = false;
    locationNotice = stop.name.inLang(language);
    notifyListeners();
    refreshFacilities();
  }

  void setNavIndex(int index) {
    selectedNavIndex = index;
    notifyListeners();
  }

  void showLineOnMap(TransitRoute route) {
    navigationActive = false;
    highlightedLine = route;
    selectedJourney = null;
    directionsTarget = null;
    selectedNavIndex = 0;
    notifyListeners();
  }

  void showDirectionsToFacility(TransportFacility facility) {
    navigationActive = false;
    directionsTarget = facility;
    highlightedLine = null;
    selectedJourney = null;
    selectedNavIndex = 0;
    notifyListeners();
  }

  void clearMapOverlays() {
    navigationActive = false;
    highlightedLine = null;
    selectedJourney = null;
    directionsTarget = null;
    notifyListeners();
  }

  void selectJourneyOnMap(JourneyOption option) {
    navigationActive = false;
    selectedJourney = option;
    highlightedLine = null;
    directionsTarget = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _positionSubscription?.cancel();
    super.dispose();
  }

  void setFromStop(TransitStop? stop) {
    fromStop = stop;
    useGpsAsStart = false;
    notifyListeners();
  }

  void setToStop(TransitStop? stop) {
    toStop = stop;
    notifyListeners();
  }

  void setUseGpsAsStart(bool value) {
    useGpsAsStart = value;
    notifyListeners();
  }

  void swapStops() {
    final tmp = fromStop;
    fromStop = toStop;
    toStop = tmp;
    useGpsAsStart = false;
    notifyListeners();
  }

  Future<void> setSortBy(String newSort) async {
    sortBy = newSort;
    notifyListeners();
    if ((fromStop != null || useGpsAsStart) && toStop != null) {
      await runJourneyPlanner();
    }
  }

  Future<void> setVehicleType(String newVehicle) async {
    vehicleType = newVehicle;
    await _storage.setVehicleType(newVehicle);
    notifyListeners();
    if (journeyOptions.isNotEmpty) {
      await runJourneyPlanner();
    }
  }

  void setSearchScope(String scope) {
    searchScope = scope;
    notifyListeners();
  }

  Future<List<TransitStop>> searchLocations(String query) async {
    try {
      return await api.searchLocations(
        query: query,
        scope: searchScope,
        lang: language,
      );
    } catch (_) {
      final q = query.toLowerCase();
      return stops
          .where((s) =>
              s.name.en.toLowerCase().contains(q) ||
              s.name.hi.toLowerCase().contains(q) ||
              s.name.kn.toLowerCase().contains(q) ||
              s.area.toLowerCase().contains(q))
          .toList();
    }
  }

  Future<void> runJourneyPlanner() async {
    if ((!useGpsAsStart && fromStop == null) || toStop == null) return;
    planning = true;
    errorMessage = null;
    notifyListeners();
    try {
      final fromIsWorld = useGpsAsStart || fromStop?.source == 'world';
      final toIsWorld = toStop?.source == 'world';
      journeyOptions = await api.planJourney(
        fromStopId: fromIsWorld ? null : fromStop?.id,
        toStopId: toIsWorld ? null : toStop?.id,
        fromLat: useGpsAsStart ? userLocation.latitude : fromStop?.lat,
        fromLng: useGpsAsStart ? userLocation.longitude : fromStop?.lng,
        fromName: useGpsAsStart ? 'My GPS Location' : fromStop?.name.en,
        toLat: toStop?.lat,
        toLng: toStop?.lng,
        toName: toStop?.name.en,
        sort: sortBy,
        vehicleType: vehicleType,
      );
      if (journeyOptions.isNotEmpty) {
        selectedJourney = journeyOptions.first;
      }
    } catch (e) {
      errorMessage = e.toString();
      journeyOptions = [];
    }
    planning = false;
    notifyListeners();
  }

  Future<void> launchFavorite(FavoriteRoute fav) async {
    final matchFrom = stops.where((s) => s.id == fav.fromStopId).toList();
    final matchTo = stops.where((s) => s.id == fav.toStopId).toList();
    if (matchFrom.isNotEmpty) fromStop = matchFrom.first;
    if (matchTo.isNotEmpty) toStop = matchTo.first;
    useGpsAsStart = false;
    selectedNavIndex = 1;
    notifyListeners();
    await runJourneyPlanner();
  }

  Future<void> setLanguage(String code) async {
    language = code;
    await _storage.setLanguage(code);
    notifyListeners();
    if (user != null) {
      try {
        await api.patch('/auth/preferences', {'language': code});
      } catch (_) {}
    }
  }

  Future<void> setLargeText(bool value) async {
    largeText = value;
    await _storage.setLargeText(value);
    notifyListeners();
    if (user != null) {
      try {
        await api.patch('/auth/preferences', {'largeText': value});
      } catch (_) {}
    }
  }

  Future<void> setApiBaseUrl(String newUrl) async {
    final cleaned = newUrl.trim();
    if (cleaned.isEmpty) return;
    apiBaseUrl = cleaned;
    api.baseUrl = cleaned;
    await _storage.setApiUrl(cleaned);
    notifyListeners();
    await refreshAllData();
  }

  // ---- Auth ----
  Future<void> login(String email, String password) async {
    final (tok, loggedUser) = await api.login(email, password);
    api.token = tok;
    user = loggedUser;
    language = loggedUser.language;
    largeText = loggedUser.largeText;
    await _storage.setToken(tok);
    await _storage.setLanguage(language);
    await _storage.setLargeText(largeText);
    notifyListeners();
  }

  Future<void> register(String name, String email, String password) async {
    final (tok, loggedUser) =
        await api.register(name, email, password, language, largeText);
    api.token = tok;
    user = loggedUser;
    await _storage.setToken(tok);
    notifyListeners();
  }

  Future<void> logout() async {
    api.token = null;
    user = null;
    await _storage.setToken(null);
    if (kIsWeb && selectedNavIndex == 6) {
      selectedNavIndex = 0;
    }
    notifyListeners();
  }

  Future<void> saveJourneyAsFavorite(JourneyOption option) async {
    if (user == null || fromStop == null || toStop == null) {
      throw ApiException(tr('loginRequired'));
    }
    final favs = await api.addFavorite(
      label: '${fromStop!.name.en} → ${toStop!.name.en}',
      fromStopId: fromStop!.id,
      toStopId: toStop!.id,
      fromName: fromStop!.name.en,
      toName: toStop!.name.en,
      preferredMode: option.category == 'walk' ? 'all' : option.category,
      estimatedFare: option.fareInr,
      estimatedMinutes: option.durationMinutes,
    );
    user = AppUser(
      id: user!.id,
      name: user!.name,
      email: user!.email,
      role: user!.role,
      language: user!.language,
      largeText: user!.largeText,
      favorites: favs,
      totalTripsLogged: user!.totalTripsLogged,
      totalDistanceKm: user!.totalDistanceKm,
      totalMoneySavedInr: user!.totalMoneySavedInr,
      totalCo2SavedKg: user!.totalCo2SavedKg,
    );
    notifyListeners();
  }

  Future<void> deleteFavorite(String favId) async {
    if (user == null) return;
    final favs = await api.removeFavorite(favId);
    user = AppUser(
      id: user!.id,
      name: user!.name,
      email: user!.email,
      role: user!.role,
      language: user!.language,
      largeText: user!.largeText,
      favorites: favs,
      totalTripsLogged: user!.totalTripsLogged,
      totalDistanceKm: user!.totalDistanceKm,
      totalMoneySavedInr: user!.totalMoneySavedInr,
      totalCo2SavedKg: user!.totalCo2SavedKg,
    );
    notifyListeners();
  }

  Future<void> logTakenTrip(JourneyOption option) async {
    if (user == null) {
      throw ApiException(tr('loginRequired'));
    }
    final summary = await api.logTrip({
      'fromName': option.legs.first.fromStop.name.en,
      'toName': option.legs.last.toStop.name.en,
      'modeSummary': option.modes.join(' + ').toUpperCase(),
      'distanceKm': option.distanceKm,
      'transitFareInr': option.fareInr,
      'privateVehicleCostInr': option.savings.privateVehicleCostInr,
      'moneySavedInr': option.savings.moneySavedInr,
      'co2SavedKg': option.savings.co2SavedKg,
      'vehicleType': vehicleType,
    });
    user = AppUser(
      id: user!.id,
      name: user!.name,
      email: user!.email,
      role: user!.role,
      language: user!.language,
      largeText: user!.largeText,
      favorites: user!.favorites,
      totalTripsLogged: (summary['totalTripsLogged'] as num).toInt(),
      totalDistanceKm: (summary['totalDistanceKm'] as num).toDouble(),
      totalMoneySavedInr: (summary['totalMoneySavedInr'] as num).toDouble(),
      totalCo2SavedKg: (summary['totalCo2SavedKg'] as num).toDouble(),
    );
    notifyListeners();
  }
}
