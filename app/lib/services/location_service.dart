import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LocationResult {
  final LatLng? position;
  final String? error;
  final double? headingDegrees;

  const LocationResult({this.position, this.error, this.headingDegrees});

  bool get success => position != null;
}

class LocationService {
  Stream<Position> get positionStream => Geolocator.getPositionStream(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.bestForNavigation,
          distanceFilter: 5,
        ),
      );

  Future<LocationResult> getCurrentLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        return const LocationResult(
          error: 'Location services are turned off. Please enable GPS or search manually.',
        );
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationResult(
            error: 'Location permission denied. Please search manually.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationResult(
          error: 'Location permission permanently denied. Use manual search or enable it in settings.',
        );
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );
      return LocationResult(
        position: LatLng(pos.latitude, pos.longitude),
        headingDegrees: pos.heading.isFinite && pos.heading >= 0 ? pos.heading : null,
      );
    } catch (e) {
      return LocationResult(
        error: 'Could not read GPS location ($e). Use manual search instead.',
      );
    }
  }
}
