import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import '../config/api_config.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class TransitMap extends StatefulWidget {
  final LatLng center;
  final LatLng? userLocation;
  final List<TransitStop> stops;
  final List<TransportFacility> facilities;
  final List<TransitRoute> backgroundRoutes;
  final TransitRoute? highlightedRoute;
  final JourneyOption? selectedJourney;
  final TransportFacility? directionsTarget;
  final String language;
  final bool showFacilities;
  final bool showUserLocation;
  final double? userHeading;
  final bool followUserLocation;
  final void Function(TransitStop stop)? onStopTap;
  final void Function(TransportFacility facility)? onFacilityTap;
  final void Function(LatLng point)? onMapTap;

  const TransitMap({
    super.key,
    required this.center,
    this.userLocation,
    this.stops = const [],
    this.facilities = const [],
    this.backgroundRoutes = const [],
    this.highlightedRoute,
    this.selectedJourney,
    this.directionsTarget,
    this.language = 'en',
    this.showFacilities = false,
    this.showUserLocation = false,
    this.userHeading,
    this.followUserLocation = false,
    this.onStopTap,
    this.onFacilityTap,
    this.onMapTap,
  });

  @override
  State<TransitMap> createState() => _TransitMapState();
}

class _TransitMapState extends State<TransitMap> {
  final MapController _mapController = MapController();
  String _mapStyle = 'osm'; // osm | light | satellite | terrain

  String get _tileUrl {
    switch (_mapStyle) {
      case 'light':
        return 'https://a.basemaps.cartocdn.com/light_all/{z}/{x}/{y}.png';
      case 'satellite':
        return 'https://server.arcgisonline.com/ArcGIS/rest/services/World_Imagery/MapServer/tile/{z}/{y}/{x}';
      case 'terrain':
        return 'https://a.tile.opentopomap.org/{z}/{x}/{y}.png';
      default:
        return ApiConfig.osmTileUrl;
    }
  }

  @override
  void didUpdateWidget(covariant TransitMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.followUserLocation && widget.userLocation != null &&
        (!oldWidget.followUserLocation || widget.userLocation != oldWidget.userLocation)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          _mapController.move(widget.userLocation!, 16.0);
        } catch (_) {}
      });
    } else if (widget.directionsTarget != null &&
        widget.directionsTarget?.id != oldWidget.directionsTarget?.id) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _fitPoints([
          if (widget.userLocation != null) widget.userLocation!,
          widget.directionsTarget!.point,
        ]);
      });
    } else if (widget.selectedJourney != null &&
        widget.selectedJourney != oldWidget.selectedJourney) {
      final pts = <LatLng>[];
      for (final leg in widget.selectedJourney!.legs) {
        pts.addAll(leg.polyline);
      }
      if (pts.length >= 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _fitPoints(pts));
      }
    } else if (widget.highlightedRoute != null &&
        widget.highlightedRoute?.id != oldWidget.highlightedRoute?.id) {
      final pts = widget.highlightedRoute!.stops.map((s) => s.stop.point).toList();
      if (pts.length >= 2) {
        WidgetsBinding.instance.addPostFrameCallback((_) => _fitPoints(pts));
      }
    } else if (widget.center != oldWidget.center &&
        widget.selectedJourney == null &&
        widget.highlightedRoute == null &&
        widget.directionsTarget == null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        try {
          _mapController.move(widget.center, 13.5);
        } catch (_) {}
      });
    }
  }

  void _fitPoints(List<LatLng> pts) {
    if (pts.length < 2) return;
    try {
      final bounds = LatLngBounds.fromPoints(pts);
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: const EdgeInsets.all(56),
          maxZoom: 15.5,
        ),
      );
    } catch (_) {}
  }

  Color _facilityColor(String type) {
    switch (type) {
      case 'metro_station':
        return AppTheme.metroPurple;
      case 'auto_stand':
        return AppTheme.warningAmber;
      case 'taxi_stand':
        return const Color(0xFF00838F);
      case 'parking':
        return const Color(0xFF455A64);
      default:
        return AppTheme.busBlue;
    }
  }

  IconData _facilityIcon(String type) {
    switch (type) {
      case 'metro_station':
        return Icons.subway;
      case 'auto_stand':
        return Icons.electric_rickshaw;
      case 'taxi_stand':
        return Icons.local_taxi;
      case 'parking':
        return Icons.local_parking;
      default:
        return Icons.directions_bus;
    }
  }

  @override
  Widget build(BuildContext context) {
    final polylines = <Polyline>[];

    final hasActiveOverlay = widget.highlightedRoute != null ||
        widget.selectedJourney != null ||
        widget.directionsTarget != null;

    // 1. Background metro/bus network lines (faded when a specific route is selected)
    for (final route in widget.backgroundRoutes) {
      if (route.stops.length < 2) continue;
      final pts = route.stops.map((s) => s.stop.point).toList();
      final isMetro = route.mode == 'metro';
      polylines.add(
        Polyline(
          points: pts,
          color: AppTheme.parseHex(route.colorHex)
              .withValues(alpha: hasActiveOverlay ? 0.2 : (isMetro ? 0.78 : 0.45)),
          strokeWidth: isMetro ? 4.5 : 3.0,
        ),
      );
    }

    // 2. Highlighted transit line from Lines screen
    if (widget.highlightedRoute != null && widget.highlightedRoute!.stops.length >= 2) {
      polylines.add(
        Polyline(
          points: widget.highlightedRoute!.stops.map((s) => s.stop.point).toList(),
          color: AppTheme.parseHex(widget.highlightedRoute!.colorHex),
          strokeWidth: 6.0,
        ),
      );
    }

    // 3. Selected multimodal journey legs
    if (widget.selectedJourney != null) {
      for (final leg in widget.selectedJourney!.legs) {
        if (leg.polyline.length < 2) continue;
        final isWalk = leg.mode == 'walk';
        polylines.add(
          Polyline(
            points: leg.polyline,
            color: isWalk
                ? AppTheme.walkGreen
                : AppTheme.parseHex(leg.colorHex),
            strokeWidth: isWalk ? 4.5 : 6.0,
            pattern: isWalk
                ? const StrokePattern.dotted(spacingFactor: 1.8)
                : const StrokePattern.solid(),
          ),
        );
      }
    }

    // 4. Walking direction line to nearby facility
    if (widget.directionsTarget != null && widget.userLocation != null) {
      polylines.add(
        Polyline(
          points: [widget.userLocation!, widget.directionsTarget!.point],
          color: AppTheme.accentTeal,
          strokeWidth: 5.0,
          pattern: const StrokePattern.dotted(spacingFactor: 1.8),
        ),
      );
    }

    final markers = <Marker>[];

    // Stop markers
    for (final stop in widget.stops) {
      final isMetro = stop.type == 'metro';
      final isHub = stop.type == 'interchange';
      final markerSize = isHub ? 22.0 : (isMetro ? 19.0 : 15.0);

      markers.add(
        Marker(
          point: stop.point,
          width: markerSize + 6,
          height: markerSize + 6,
          child: GestureDetector(
            onTap: () => widget.onStopTap?.call(stop),
            child: Tooltip(
              message: stop.name.inLang(widget.language),
              child: Container(
                decoration: BoxDecoration(
                  color: isHub
                      ? AppTheme.primaryBlue
                      : (isMetro ? AppTheme.metroPurple : AppTheme.busBlue),
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                  boxShadow: const [
                    BoxShadow(color: Colors.black26, blurRadius: 3, offset: Offset(0, 1)),
                  ],
                ),
                child: Icon(
                  isHub
                      ? Icons.hub
                      : (isMetro ? Icons.subway : Icons.directions_bus),
                  size: markerSize * 0.56,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Facility markers
    if (widget.showFacilities || widget.directionsTarget != null) {
      final list = widget.showFacilities
          ? widget.facilities
          : [if (widget.directionsTarget != null) widget.directionsTarget!];
      for (final f in list) {
        final isTarget = widget.directionsTarget?.id == f.id;
        markers.add(
          Marker(
            point: f.point,
            width: isTarget ? 42 : 30,
            height: isTarget ? 42 : 30,
            child: GestureDetector(
              onTap: () => widget.onFacilityTap?.call(f),
              child: Tooltip(
                message: f.name.inLang(widget.language),
                child: Container(
                  decoration: BoxDecoration(
                    color: _facilityColor(f.type),
                    shape: BoxShape.circle,
                    border: Border.all(
                      color: isTarget ? Colors.yellowAccent : Colors.white,
                      width: isTarget ? 3 : 2,
                    ),
                    boxShadow: const [
                      BoxShadow(color: Colors.black38, blurRadius: 4),
                    ],
                  ),
                  child: Icon(
                    _facilityIcon(f.type),
                    size: isTarget ? 22 : 16,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        );
      }
    }

    // Start & Destination pins for active journey
    if (widget.selectedJourney != null && widget.selectedJourney!.legs.isNotEmpty) {
      final startPt = widget.selectedJourney!.legs.first.fromStop.point;
      final endPt = widget.selectedJourney!.legs.last.toStop.point;
      markers.add(
        Marker(
          point: startPt,
          width: 34,
          height: 34,
          child: const Icon(Icons.trip_origin, color: Colors.green, size: 30),
        ),
      );
      markers.add(
        Marker(
          point: endPt,
          width: 38,
          height: 38,
          child: const Icon(Icons.location_on, color: Colors.redAccent, size: 36),
        ),
      );
    }

    // User location pin
    if (widget.showUserLocation && widget.userLocation != null) {
      markers.add(
        Marker(
          point: widget.userLocation!,
          width: 28,
          height: 28,
          child: Container(
            decoration: BoxDecoration(
              color: Colors.blueAccent.withValues(alpha: 0.25),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: Colors.blueAccent,
                  shape: BoxShape.circle,
                  border: Border.all(color: Colors.white, width: 2.5),
                ),
              ),
            ),
          ),
        ),
      );
    }

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: widget.center,
            initialZoom: 12.2,
            minZoom: 2.0,
            maxZoom: 18,
            onTap: (_, latLng) => widget.onMapTap?.call(latLng),
          ),
          children: [
            TileLayer(
              urlTemplate: _tileUrl,
              userAgentPackageName: 'com.localtransit.app',
            ),
            PolylineLayer(polylines: polylines),
            MarkerLayer(markers: markers),
            RichAttributionWidget(
              attributions: [
                TextSourceAttribution(
                  _mapStyle == 'satellite'
                      ? 'Esri World Imagery'
                      : 'OpenStreetMap contributors',
                ),
              ],
            ),
          ],
        ),
        Positioned(
          right: 12,
          top: 12,
          child: PopupMenuButton<String>(
            tooltip: 'Map style',
            onSelected: (v) => setState(() => _mapStyle = v),
            itemBuilder: (_) => const [
              PopupMenuItem(value: 'osm', child: Text('Standard (OSM)')),
              PopupMenuItem(value: 'light', child: Text('Clean Light')),
              PopupMenuItem(value: 'satellite', child: Text('Satellite')),
              PopupMenuItem(value: 'terrain', child: Text('Terrain')),
            ],
            child: Material(
              elevation: 4,
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              child: const Padding(
                padding: EdgeInsets.all(10),
                child: Icon(Icons.layers, color: AppTheme.primaryBlue),
              ),
            ),
          ),
        ),
        if (widget.showUserLocation)
          Positioned(
            right: 12,
            top: 62,
            child: _HeadingCompass(headingDegrees: widget.userHeading),
          ),
        Positioned(
          right: 12,
          bottom: 36,
          child: Column(
            children: [
              FloatingActionButton.small(
                heroTag: 'zoom_in_${widget.key ?? hashCode}',
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.primaryBlue,
                onPressed: () {
                  final cam = _mapController.camera;
                  _mapController.move(cam.center, (cam.zoom + 1).clamp(2.0, 18.0));
                },
                child: const Icon(Icons.add),
              ),
              const SizedBox(height: 6),
              FloatingActionButton.small(
                heroTag: 'zoom_out_${widget.key ?? hashCode}',
                backgroundColor: Colors.white,
                foregroundColor: AppTheme.primaryBlue,
                onPressed: () {
                  final cam = _mapController.camera;
                  _mapController.move(cam.center, (cam.zoom - 1).clamp(2.0, 18.0));
                },
                child: const Icon(Icons.remove),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeadingCompass extends StatelessWidget {
  final double? headingDegrees;

  const _HeadingCompass({required this.headingDegrees});

  @override
  Widget build(BuildContext context) {
    const directions = ['N', 'NE', 'E', 'SE', 'S', 'SW', 'W', 'NW'];
    final heading = headingDegrees;
    final cardinal = heading == null
        ? 'N'
        : directions[(((heading % 360) + 360 + 22.5) / 45).floor() % directions.length];

    return Material(
      elevation: 4,
      color: Colors.white,
      borderRadius: BorderRadius.circular(13),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('N', style: TextStyle(color: Colors.red, fontSize: 10, fontWeight: FontWeight.bold)),
            Transform.rotate(
              angle: (heading ?? 0) * math.pi / 180,
              child: const Icon(Icons.navigation, color: AppTheme.primaryBlue, size: 23),
            ),
            Text(
              heading == null ? 'GPS' : '$cardinal ${heading.round()}°',
              style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}
