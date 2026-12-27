import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/models.dart';

class ApiException implements Exception {
  final String message;
  final int? statusCode;

  ApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

class ApiService {
  String baseUrl;
  String? token;

  ApiService({required this.baseUrl, this.token});

  String _cleanUrl(String path) {
    final trimmed = baseUrl.endsWith('/')
        ? baseUrl.substring(0, baseUrl.length - 1)
        : baseUrl;
    return '$trimmed$path';
  }

  Map<String, String> _headers() {
    final map = <String, String>{'Content-Type': 'application/json'};
    if (token != null && token!.isNotEmpty) {
      map['Authorization'] = 'Bearer $token';
    }
    return map;
  }

  dynamic _handle(http.Response resp) {
    Map<String, dynamic> data = {};
    if (resp.body.isNotEmpty) {
      try {
        data = jsonDecode(resp.body) as Map<String, dynamic>;
      } catch (_) {
        data = {'error': 'Unexpected server response (${resp.statusCode})'};
      }
    }
    if (resp.statusCode >= 200 && resp.statusCode < 300) {
      return data;
    }
    throw ApiException(
      (data['error'] ?? 'Request failed (${resp.statusCode})').toString(),
      statusCode: resp.statusCode,
    );
  }

  Future<Map<String, dynamic>> get(String path) async {
    final resp = await http
        .get(Uri.parse(_cleanUrl(path)), headers: _headers())
        .timeout(const Duration(seconds: 15));
    return _handle(resp) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> post(String path, Map<String, dynamic> body) async {
    final resp = await http
        .post(
          Uri.parse(_cleanUrl(path)),
          headers: _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _handle(resp) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> put(String path, Map<String, dynamic> body) async {
    final resp = await http
        .put(
          Uri.parse(_cleanUrl(path)),
          headers: _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _handle(resp) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> patch(String path, Map<String, dynamic> body) async {
    final resp = await http
        .patch(
          Uri.parse(_cleanUrl(path)),
          headers: _headers(),
          body: jsonEncode(body),
        )
        .timeout(const Duration(seconds: 15));
    return _handle(resp) as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> delete(String path) async {
    final resp = await http
        .delete(Uri.parse(_cleanUrl(path)), headers: _headers())
        .timeout(const Duration(seconds: 15));
    return _handle(resp) as Map<String, dynamic>;
  }

  // ---- Public API helpers ----
  Future<List<TransitStop>> fetchStops({String? query, double? lat, double? lng}) async {
    final params = <String, String>{};
    if (query != null && query.trim().isNotEmpty) params['q'] = query.trim();
    if (lat != null && lng != null) {
      params['lat'] = lat.toString();
      params['lng'] = lng.toString();
    }
    final qs = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final data = await get('/stops$qs');
    return (data['stops'] as List<dynamic>)
        .map((e) => TransitStop.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TransitRoute>> fetchRoutes({String? mode, bool includeInactive = false}) async {
    final params = <String, String>{};
    if (mode != null && mode != 'all') params['mode'] = mode;
    if (includeInactive) params['includeInactive'] = 'true';
    final qs = params.isEmpty ? '' : '?${Uri(queryParameters: params).query}';
    final data = await get('/routes$qs');
    return (data['routes'] as List<dynamic>)
        .map((e) => TransitRoute.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TransportFacility>> fetchNearbyFacilities({
    required double lat,
    required double lng,
    String type = 'all',
  }) async {
    final qs = Uri(queryParameters: {
      'lat': lat.toString(),
      'lng': lng.toString(),
      'type': type,
      'radiusKm': '40',
    }).query;
    final data = await get('/facilities/nearby?$qs');
    return (data['facilities'] as List<dynamic>)
        .map((e) => TransportFacility.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TransitAlert>> fetchAlerts({String mode = 'all', bool includeInactive = false}) async {
    final params = <String, String>{'mode': mode};
    if (includeInactive) params['includeInactive'] = 'true';
    final qs = Uri(queryParameters: params).query;
    final data = await get('/alerts?$qs');
    return (data['alerts'] as List<dynamic>)
        .map((e) => TransitAlert.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<TransitStop>> searchLocations({
    required String query,
    String scope = 'all',
    String lang = 'en',
  }) async {
    final qs = Uri(queryParameters: {
      'q': query.trim(),
      'scope': scope,
      'lang': lang,
    }).query;
    final data = await get('/geocode?$qs');
    return (data['results'] as List<dynamic>)
        .map((e) => TransitStop.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<JourneyOption>> planJourney({
    String? fromStopId,
    String? toStopId,
    double? fromLat,
    double? fromLng,
    String? fromName,
    double? toLat,
    double? toLng,
    String? toName,
    String sort = 'fastest',
    String vehicleType = 'car_petrol',
  }) async {
    final data = await post('/journey/plan', {
      if (fromStopId != null) 'fromStopId': fromStopId,
      if (toStopId != null) 'toStopId': toStopId,
      if (fromLat != null && fromLng != null) 'fromLat': fromLat,
      if (fromLat != null && fromLng != null) 'fromLng': fromLng,
      if (fromName != null) 'fromName': fromName,
      if (toLat != null && toLng != null) 'toLat': toLat,
      if (toLat != null && toLng != null) 'toLng': toLng,
      if (toName != null) 'toName': toName,
      'sort': sort,
      'vehicleType': vehicleType,
    });
    return (data['options'] as List<dynamic>)
        .map((e) => JourneyOption.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<(String, AppUser)> login(String email, String password) async {
    final data = await post('/auth/login', {'email': email, 'password': password});
    return (
      data['token'].toString(),
      AppUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<(String, AppUser)> register(String name, String email, String password, String lang, bool largeText) async {
    final data = await post('/auth/register', {
      'name': name,
      'email': email,
      'password': password,
      'language': lang,
      'largeText': largeText,
    });
    return (
      data['token'].toString(),
      AppUser.fromJson(data['user'] as Map<String, dynamic>),
    );
  }

  Future<AppUser> fetchMe() async {
    final data = await get('/auth/me');
    return AppUser.fromJson(data['user'] as Map<String, dynamic>);
  }

  Future<List<FavoriteRoute>> addFavorite({
    required String label,
    required String fromStopId,
    required String toStopId,
    required String fromName,
    required String toName,
    required String preferredMode,
    required double estimatedFare,
    required int estimatedMinutes,
  }) async {
    final data = await post('/favorites', {
      'label': label,
      'fromStopId': fromStopId,
      'toStopId': toStopId,
      'fromName': fromName,
      'toName': toName,
      'preferredMode': preferredMode,
      'estimatedFare': estimatedFare,
      'estimatedMinutes': estimatedMinutes,
    });
    return (data['favorites'] as List<dynamic>)
        .map((e) => FavoriteRoute.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<List<FavoriteRoute>> removeFavorite(String favId) async {
    final data = await delete('/favorites/$favId');
    return (data['favorites'] as List<dynamic>)
        .map((e) => FavoriteRoute.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, dynamic>> logTrip(Map<String, dynamic> payload) async {
    final data = await post('/favorites/log-trip', payload);
    return data['summary'] as Map<String, dynamic>;
  }

  // ---- Admin API helpers ----
  Future<Map<String, dynamic>> fetchAdminOverview() => get('/admin/overview');
  Future<Map<String, dynamic>> createStop(Map<String, dynamic> body) => post('/admin/stops', body);
  Future<Map<String, dynamic>> updateStop(String id, Map<String, dynamic> body) => put('/admin/stops/$id', body);
  Future<Map<String, dynamic>> deleteStop(String id) => delete('/admin/stops/$id');

  Future<Map<String, dynamic>> createRoute(Map<String, dynamic> body) => post('/admin/routes', body);
  Future<Map<String, dynamic>> updateRoute(String id, Map<String, dynamic> body) => put('/admin/routes/$id', body);
  Future<Map<String, dynamic>> deleteRoute(String id) => delete('/admin/routes/$id');

  Future<Map<String, dynamic>> createAlert(Map<String, dynamic> body) => post('/admin/alerts', body);
  Future<Map<String, dynamic>> updateAlert(String id, Map<String, dynamic> body) => put('/admin/alerts/$id', body);
  Future<Map<String, dynamic>> deleteAlert(String id) => delete('/admin/alerts/$id');

  Future<Map<String, dynamic>> createFacility(Map<String, dynamic> body) => post('/admin/facilities', body);
  Future<Map<String, dynamic>> updateFacility(String id, Map<String, dynamic> body) => put('/admin/facilities/$id', body);
  Future<Map<String, dynamic>> deleteFacility(String id) => delete('/admin/facilities/$id');
}
