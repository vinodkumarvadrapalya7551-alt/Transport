import 'package:latlong2/latlong.dart';
import '../l10n/app_strings.dart';

class TransitStop {
  final String id;
  final String code;
  final LocalizedName name;
  final String type; // bus | metro | interchange
  final String area;
  final double lat;
  final double lng;
  final List<String> amenities;
  final bool wheelchairAccessible;
  final double? distanceKm;
  final int? walkingMinutes;
  final String? direction;
  final String source; // transit | world
  final String displayName;

  const TransitStop({
    required this.id,
    required this.code,
    required this.name,
    required this.type,
    required this.area,
    required this.lat,
    required this.lng,
    this.amenities = const [],
    this.wheelchairAccessible = true,
    this.distanceKm,
    this.walkingMinutes,
    this.direction,
    this.source = 'transit',
    this.displayName = '',
  });

  LatLng get point => LatLng(lat, lng);

  factory TransitStop.fromJson(Map<String, dynamic> json) {
    return TransitStop(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      name: LocalizedName.fromJson(json['name']),
      type: (json['type'] ?? 'bus').toString(),
      area: (json['area'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 12.9716,
      lng: (json['lng'] as num?)?.toDouble() ?? 77.5946,
      amenities: (json['amenities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      wheelchairAccessible: json['wheelchairAccessible'] == true,
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      walkingMinutes: (json['walkingMinutes'] as num?)?.toInt(),
      direction: json['direction']?.toString(),
      source: (json['source'] ?? 'transit').toString(),
      displayName: (json['displayName'] ?? '').toString(),
    );
  }
}

class RouteStopEntry {
  final int order;
  final double cumulativeDistanceKm;
  final int cumulativeMinutes;
  final TransitStop stop;

  const RouteStopEntry({
    required this.order,
    required this.cumulativeDistanceKm,
    required this.cumulativeMinutes,
    required this.stop,
  });

  factory RouteStopEntry.fromJson(Map<String, dynamic> json) {
    return RouteStopEntry(
      order: (json['order'] as num?)?.toInt() ?? 0,
      cumulativeDistanceKm:
          (json['cumulativeDistanceKm'] as num?)?.toDouble() ?? 0,
      cumulativeMinutes: (json['cumulativeMinutes'] as num?)?.toInt() ?? 0,
      stop: TransitStop.fromJson(
          (json['stop'] as Map<String, dynamic>?) ?? const {}),
    );
  }
}

class RouteSchedule {
  final String firstDeparture;
  final String lastDeparture;
  final int frequencyMinutes;
  final int peakFrequencyMinutes;
  final List<String> sampleDepartures;
  final String daysOfOperation;

  const RouteSchedule({
    required this.firstDeparture,
    required this.lastDeparture,
    required this.frequencyMinutes,
    required this.peakFrequencyMinutes,
    required this.sampleDepartures,
    required this.daysOfOperation,
  });

  factory RouteSchedule.fromJson(Map<String, dynamic>? json) {
    if (json == null) {
      return const RouteSchedule(
        firstDeparture: '05:30',
        lastDeparture: '23:00',
        frequencyMinutes: 10,
        peakFrequencyMinutes: 6,
        sampleDepartures: [],
        daysOfOperation: 'Daily',
      );
    }
    return RouteSchedule(
      firstDeparture: (json['firstDeparture'] ?? '05:30').toString(),
      lastDeparture: (json['lastDeparture'] ?? '23:00').toString(),
      frequencyMinutes: (json['frequencyMinutes'] as num?)?.toInt() ?? 10,
      peakFrequencyMinutes:
          (json['peakFrequencyMinutes'] as num?)?.toInt() ?? 6,
      sampleDepartures: (json['sampleDepartures'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      daysOfOperation: (json['daysOfOperation'] ?? 'Daily').toString(),
    );
  }
}

class RouteFare {
  final double baseFare;
  final double perKmRate;
  final double maxFare;

  const RouteFare({
    required this.baseFare,
    required this.perKmRate,
    required this.maxFare,
  });

  factory RouteFare.fromJson(Map<String, dynamic>? json) {
    return RouteFare(
      baseFare: (json?['baseFare'] as num?)?.toDouble() ?? 10,
      perKmRate: (json?['perKmRate'] as num?)?.toDouble() ?? 2,
      maxFare: (json?['maxFare'] as num?)?.toDouble() ?? 60,
    );
  }
}

class TransitRoute {
  final String id;
  final String code;
  final LocalizedName name;
  final String mode; // bus | metro
  final String operatorName;
  final String colorHex;
  final String description;
  final RouteSchedule schedule;
  final RouteFare fare;
  final bool active;
  final List<RouteStopEntry> stops;

  const TransitRoute({
    required this.id,
    required this.code,
    required this.name,
    required this.mode,
    required this.operatorName,
    required this.colorHex,
    required this.description,
    required this.schedule,
    required this.fare,
    required this.active,
    required this.stops,
  });

  factory TransitRoute.fromJson(Map<String, dynamic> json) {
    return TransitRoute(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      name: LocalizedName.fromJson(json['name']),
      mode: (json['mode'] ?? 'bus').toString(),
      operatorName: (json['operator'] ?? '').toString(),
      colorHex: (json['colorHex'] ?? '#1565C0').toString(),
      description: (json['description'] ?? '').toString(),
      schedule: RouteSchedule.fromJson(json['schedule'] as Map<String, dynamic>?),
      fare: RouteFare.fromJson(json['fare'] as Map<String, dynamic>?),
      active: json['active'] != false,
      stops: (json['stops'] as List<dynamic>?)
              ?.map((e) => RouteStopEntry.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
    );
  }
}

class JourneyLeg {
  final String mode; // bus | metro | walk
  final String routeCode;
  final LocalizedName routeName;
  final String operatorName;
  final String colorHex;
  final TransitStop fromStop;
  final TransitStop toStop;
  final int stopCount;
  final double distanceKm;
  final int durationMinutes;
  final double fareInr;
  final int nextDepartureMinutes;
  final List<LatLng> polyline;

  const JourneyLeg({
    required this.mode,
    required this.routeCode,
    required this.routeName,
    required this.operatorName,
    required this.colorHex,
    required this.fromStop,
    required this.toStop,
    required this.stopCount,
    required this.distanceKm,
    required this.durationMinutes,
    required this.fareInr,
    required this.nextDepartureMinutes,
    required this.polyline,
  });

  factory JourneyLeg.fromJson(Map<String, dynamic> json) {
    final pts = (json['polyline'] as List<dynamic>?)
            ?.map((p) => LatLng(
                  (p['lat'] as num).toDouble(),
                  (p['lng'] as num).toDouble(),
                ))
            .toList() ??
        const [];
    return JourneyLeg(
      mode: (json['mode'] ?? 'bus').toString(),
      routeCode: (json['routeCode'] ?? '').toString(),
      routeName: LocalizedName.fromJson(json['routeName']),
      operatorName: (json['operator'] ?? '').toString(),
      colorHex: (json['colorHex'] ?? '#1565C0').toString(),
      fromStop: TransitStop.fromJson(
          (json['fromStop'] as Map<String, dynamic>?) ?? const {}),
      toStop: TransitStop.fromJson(
          (json['toStop'] as Map<String, dynamic>?) ?? const {}),
      stopCount: (json['stopCount'] as num?)?.toInt() ?? 2,
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      fareInr: (json['fareInr'] as num?)?.toDouble() ?? 0,
      nextDepartureMinutes: (json['nextDepartureMinutes'] as num?)?.toInt() ?? 0,
      polyline: pts,
    );
  }
}

class SavingsInfo {
  final String vehicleType;
  final String vehicleLabel;
  final double privateVehicleCostInr;
  final double transitFareInr;
  final double moneySavedInr;
  final double privateCo2Kg;
  final double transitCo2Kg;
  final double co2SavedKg;

  const SavingsInfo({
    required this.vehicleType,
    required this.vehicleLabel,
    required this.privateVehicleCostInr,
    required this.transitFareInr,
    required this.moneySavedInr,
    required this.privateCo2Kg,
    required this.transitCo2Kg,
    required this.co2SavedKg,
  });

  factory SavingsInfo.fromJson(Map<String, dynamic>? json) {
    return SavingsInfo(
      vehicleType: (json?['vehicleType'] ?? 'car_petrol').toString(),
      vehicleLabel: (json?['vehicleLabel'] ?? 'Petrol Car').toString(),
      privateVehicleCostInr:
          (json?['privateVehicleCostInr'] as num?)?.toDouble() ?? 0,
      transitFareInr: (json?['transitFareInr'] as num?)?.toDouble() ?? 0,
      moneySavedInr: (json?['moneySavedInr'] as num?)?.toDouble() ?? 0,
      privateCo2Kg: (json?['privateCo2Kg'] as num?)?.toDouble() ?? 0,
      transitCo2Kg: (json?['transitCo2Kg'] as num?)?.toDouble() ?? 0,
      co2SavedKg: (json?['co2SavedKg'] as num?)?.toDouble() ?? 0,
    );
  }
}

class JourneyOption {
  final String id;
  final String category; // bus | metro | walk | combined
  final int durationMinutes;
  final double distanceKm;
  final double fareInr;
  final int transfers;
  final List<String> modes;
  final List<JourneyLeg> legs;
  final SavingsInfo savings;
  final bool recommended;

  const JourneyOption({
    required this.id,
    required this.category,
    required this.durationMinutes,
    required this.distanceKm,
    required this.fareInr,
    required this.transfers,
    required this.modes,
    required this.legs,
    required this.savings,
    required this.recommended,
  });

  factory JourneyOption.fromJson(Map<String, dynamic> json) {
    return JourneyOption(
      id: (json['id'] ?? '').toString(),
      category: (json['category'] ?? 'bus').toString(),
      durationMinutes: (json['durationMinutes'] as num?)?.toInt() ?? 0,
      distanceKm: (json['distanceKm'] as num?)?.toDouble() ?? 0,
      fareInr: (json['fareInr'] as num?)?.toDouble() ?? 0,
      transfers: (json['transfers'] as num?)?.toInt() ?? 0,
      modes: (json['modes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      legs: (json['legs'] as List<dynamic>?)
              ?.map((e) => JourneyLeg.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      savings: SavingsInfo.fromJson(json['savings'] as Map<String, dynamic>?),
      recommended: json['recommended'] == true,
    );
  }
}

class TransportFacility {
  final String id;
  final LocalizedName name;
  final String type; // bus_stop | metro_station | auto_stand | taxi_stand | parking
  final String address;
  final double lat;
  final double lng;
  final String openHours;
  final String capacity;
  final String notes;
  final String stopCode;
  final double? distanceKm;
  final int? walkingMinutes;
  final String? direction;

  const TransportFacility({
    required this.id,
    required this.name,
    required this.type,
    required this.address,
    required this.lat,
    required this.lng,
    required this.openHours,
    required this.capacity,
    required this.notes,
    required this.stopCode,
    this.distanceKm,
    this.walkingMinutes,
    this.direction,
  });

  LatLng get point => LatLng(lat, lng);

  factory TransportFacility.fromJson(Map<String, dynamic> json) {
    return TransportFacility(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: LocalizedName.fromJson(json['name']),
      type: (json['type'] ?? 'bus_stop').toString(),
      address: (json['address'] ?? '').toString(),
      lat: (json['lat'] as num?)?.toDouble() ?? 12.9716,
      lng: (json['lng'] as num?)?.toDouble() ?? 77.5946,
      openHours: (json['openHours'] ?? '24/7').toString(),
      capacity: (json['capacity'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
      stopCode: (json['stopCode'] ?? '').toString(),
      distanceKm: (json['distanceKm'] as num?)?.toDouble(),
      walkingMinutes: (json['walkingMinutes'] as num?)?.toInt(),
      direction: json['direction']?.toString(),
      source: (json['source'] ?? 'transit').toString(),
      displayName: (json['displayName'] ?? '').toString(),
    );
  }
}

class TransitAlert {
  final String id;
  final LocalizedName title;
  final LocalizedName message;
  final String severity; // info | warning | critical
  final String mode; // all | bus | metro
  final String routeCode;
  final int delayMinutes;
  final bool active;

  const TransitAlert({
    required this.id,
    required this.title,
    required this.message,
    required this.severity,
    required this.mode,
    required this.routeCode,
    required this.delayMinutes,
    required this.active,
  });

  factory TransitAlert.fromJson(Map<String, dynamic> json) {
    return TransitAlert(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      title: LocalizedName.fromJson(json['title']),
      message: LocalizedName.fromJson(json['message']),
      severity: (json['severity'] ?? 'warning').toString(),
      mode: (json['mode'] ?? 'all').toString(),
      routeCode: (json['routeCode'] ?? '').toString(),
      delayMinutes: (json['delayMinutes'] as num?)?.toInt() ?? 0,
      active: json['active'] != false,
    );
  }
}

class FavoriteRoute {
  final String id;
  final String label;
  final String fromStopId;
  final String toStopId;
  final String fromName;
  final String toName;
  final String preferredMode;
  final double estimatedFare;
  final int estimatedMinutes;

  const FavoriteRoute({
    required this.id,
    required this.label,
    required this.fromStopId,
    required this.toStopId,
    required this.fromName,
    required this.toName,
    required this.preferredMode,
    required this.estimatedFare,
    required this.estimatedMinutes,
  });

  factory FavoriteRoute.fromJson(Map<String, dynamic> json) {
    return FavoriteRoute(
      id: (json['_id'] ?? json['id'] ?? '').toString(),
      label: (json['label'] ?? '').toString(),
      fromStopId: (json['fromStopId'] ?? '').toString(),
      toStopId: (json['toStopId'] ?? '').toString(),
      fromName: (json['fromName'] ?? '').toString(),
      toName: (json['toName'] ?? '').toString(),
      preferredMode: (json['preferredMode'] ?? 'all').toString(),
      estimatedFare: (json['estimatedFare'] as num?)?.toDouble() ?? 0,
      estimatedMinutes: (json['estimatedMinutes'] as num?)?.toInt() ?? 0,
    );
  }
}

class AppUser {
  final String id;
  final String name;
  final String email;
  final String role; // user | admin
  final String language;
  final bool largeText;
  final List<FavoriteRoute> favorites;
  final int totalTripsLogged;
  final double totalDistanceKm;
  final double totalMoneySavedInr;
  final double totalCo2SavedKg;

  const AppUser({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.language,
    required this.largeText,
    required this.favorites,
    required this.totalTripsLogged,
    required this.totalDistanceKm,
    required this.totalMoneySavedInr,
    required this.totalCo2SavedKg,
  });

  bool get isAdmin => role == 'admin';

  factory AppUser.fromJson(Map<String, dynamic> json) {
    return AppUser(
      id: (json['id'] ?? json['_id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      role: (json['role'] ?? 'user').toString(),
      language: (json['language'] ?? 'en').toString(),
      largeText: json['largeText'] == true,
      favorites: (json['favorites'] as List<dynamic>?)
              ?.map((e) => FavoriteRoute.fromJson(e as Map<String, dynamic>))
              .toList() ??
          const [],
      totalTripsLogged: (json['totalTripsLogged'] as num?)?.toInt() ?? 0,
      totalDistanceKm: (json['totalDistanceKm'] as num?)?.toDouble() ?? 0,
      totalMoneySavedInr: (json['totalMoneySavedInr'] as num?)?.toDouble() ?? 0,
      totalCo2SavedKg: (json['totalCo2SavedKg'] as num?)?.toDouble() ?? 0,
    );
  }
}
