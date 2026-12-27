import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/transit_map.dart';
import '../widgets/voice_search_field.dart';

class ExploreMapScreen extends StatefulWidget {
  const ExploreMapScreen({super.key});

  @override
  State<ExploreMapScreen> createState() => _ExploreMapScreenState();
}

class _ExploreMapScreenState extends State<ExploreMapScreen> {
  bool _showFacilities = true;
  bool _showNetworkLines = true;
  bool _continueWithoutGps = false;

  List<TransitStop> _nearbyTransitStops(AppState state) {
    final distance = Distance();
    final nearby = [...state.stops]
      ..sort((a, b) => distance
          .as(LengthUnit.Kilometer, state.userLocation, a.point)
          .compareTo(distance.as(LengthUnit.Kilometer, state.userLocation, b.point)));
    return nearby
        .where((stop) => distance.as(LengthUnit.Kilometer, state.userLocation, stop.point) <= 5)
        .take(3)
        .toList();
  }

  List<TransitRoute> _routesServingStop(AppState state, TransitStop stop) {
    return state.routes.where((route) => route.mode == 'bus' && route.stops.any((entry) =>
        entry.stop.id == stop.id || entry.stop.code == stop.code)).toList();
  }

  void _showStopSheet(BuildContext context, AppState state, TransitStop stop) {
    final isMetro = stop.type == 'metro';
    final isHub = stop.type == 'interchange';

    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: isHub
                        ? AppTheme.primaryBlue
                        : (isMetro ? AppTheme.metroPurple : AppTheme.busBlue),
                    child: Icon(
                      isHub
                          ? Icons.hub
                          : (isMetro ? Icons.subway : Icons.directions_bus),
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          stop.name.inLang(state.language),
                          style: Theme.of(ctx).textTheme.titleMedium,
                        ),
                        Text(
                          '${stop.area} • ${stop.code} • ${stop.type.toUpperCase()}',
                          style: Theme.of(ctx).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (stop.wheelchairAccessible)
                Row(
                  children: [
                    const Icon(Icons.accessible, color: AppTheme.walkGreen, size: 18),
                    const SizedBox(width: 6),
                    Text(state.tr('wheelchair')),
                  ],
                ),
              if (stop.amenities.isNotEmpty) ...[
                const SizedBox(height: 10),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: stop.amenities
                      .map((a) => Chip(label: Text(a, style: const TextStyle(fontSize: 12))))
                      .toList(),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      state.setFromStop(stop);
                      state.setNavIndex(1);
                    },
                    icon: const Icon(Icons.trip_origin),
                    label: Text(state.tr('startPoint')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      state.setToStop(stop);
                      state.setNavIndex(1);
                    },
                    icon: const Icon(Icons.flag),
                    label: Text(state.tr('destination')),
                  ),
                  TextButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      state.setManualLocation(stop);
                    },
                    icon: const Icon(Icons.my_location),
                    label: const Text('Set as location'),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  void _showMapPointSheet(BuildContext context, AppState state, LatLng pt) {
    final label = '${pt.latitude.toStringAsFixed(4)}, ${pt.longitude.toStringAsFixed(4)}';
    final pinStop = TransitStop(
      id: 'world_pin_${pt.latitude}_${pt.longitude}',
      code: 'PIN',
      name: LocalizedName(en: 'Pin ($label)'),
      type: 'world',
      area: 'Selected Map Point',
      lat: pt.latitude,
      lng: pt.longitude,
      source: 'world',
    );
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Selected Map Location', style: Theme.of(ctx).textTheme.titleMedium),
            Text(label, style: Theme.of(ctx).textTheme.bodySmall),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                ElevatedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    state.setFromStop(pinStop);
                    state.setNavIndex(1);
                  },
                  icon: const Icon(Icons.trip_origin),
                  label: Text(state.tr('startPoint')),
                ),
                OutlinedButton.icon(
                  onPressed: () {
                    Navigator.pop(ctx);
                    state.setToStop(pinStop);
                    state.setNavIndex(1);
                  },
                  icon: const Icon(Icons.flag),
                  label: Text(state.tr('destination')),
                ),
                OutlinedButton.icon(
                  onPressed: () async {
                    final uri = Uri.parse(
                      'https://www.google.com/maps/search/?api=1&query=${pt.latitude},${pt.longitude}',
                    );
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Google Maps'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _showFacilitySheet(BuildContext context, AppState state, TransportFacility f) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(f.name.inLang(state.language),
                  style: Theme.of(ctx).textTheme.titleMedium),
              const SizedBox(height: 4),
              Text(f.address, style: Theme.of(ctx).textTheme.bodySmall),
              const SizedBox(height: 10),
              if (f.distanceKm != null)
                Text(
                  '${f.distanceKm!.toStringAsFixed(2)} km • ${f.walkingMinutes ?? 0} min walk • ${f.direction ?? ''}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w600, color: AppTheme.primaryBlue),
                ),
              const SizedBox(height: 6),
              Text('Hours: ${f.openHours}   •   ${f.capacity}'),
              if (f.notes.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(f.notes, style: Theme.of(ctx).textTheme.bodySmall),
              ],
              const SizedBox(height: 16),
              Wrap(
                spacing: 10,
                runSpacing: 10,
                children: [
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      state.showDirectionsToFacility(f);
                    },
                    icon: const Icon(Icons.directions_walk),
                    label: Text(state.tr('directions')),
                  ),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final uri = Uri.parse(
                        'https://www.openstreetmap.org/directions?engine=fossgis_osrm_foot&route=${state.userLocation.latitude}%2C${state.userLocation.longitude}%3B${f.lat}%2C${f.lng}',
                      );
                      await launchUrl(uri, mode: LaunchMode.externalApplication);
                    },
                    icon: const Icon(Icons.open_in_new),
                    label: Text(state.tr('openInMaps')),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return Stack(
      children: [
        // Full-screen interactive OpenStreetMap
        Positioned.fill(
          child: TransitMap(
            key: const ValueKey('explore_map'),
            center: state.userLocation,
            userLocation: state.userLocation,
            showUserLocation: state.hasGpsLocation,
            userHeading: state.headingDegrees,
            followUserLocation: state.navigationActive,
            stops: state.stops,
            facilities: state.facilities,
            backgroundRoutes: _showNetworkLines ? state.routes : const [],
            highlightedRoute: state.highlightedLine,
            selectedJourney: state.selectedJourney,
            directionsTarget: state.directionsTarget,
            language: state.language,
            showFacilities: _showFacilities,
            onStopTap: (stop) => _showStopSheet(context, state, stop),
            onFacilityTap: (f) => _showFacilitySheet(context, state, f),
            onMapTap: (pt) => _showMapPointSheet(context, state, pt),
          ),
        ),
        if (!state.hasMapLocation && !_continueWithoutGps)
          Positioned.fill(
            child: ColoredBox(
              color: Colors.white.withValues(alpha: 0.94),
              child: Center(
                child: Card(
                  margin: const EdgeInsets.all(24),
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          state.locating ? Icons.gps_fixed : Icons.location_disabled,
                          color: AppTheme.primaryBlue,
                          size: 32,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          state.locating
                              ? state.tr('locating')
                              : (state.locationNotice ?? state.tr('locationAccessNeeded')),
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: state.locating ? null : state.locateWithGps,
                          icon: const Icon(Icons.my_location),
                          label: Text(state.tr('findMyLocation')),
                        ),
                        TextButton(
                          onPressed: () => setState(() => _continueWithoutGps = true),
                          child: const Text('Continue without GPS'),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

        // Top floating search + toggles
        Positioned(
          top: 12,
          left: 12,
          right: 12,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Material(
                elevation: 4,
                borderRadius: BorderRadius.circular(16),
                child: Padding(
                  padding: const EdgeInsets.all(8),
                  child: VoiceSearchField(
                    label: state.tr('appName'),
                    hint: state.tr('searchStopHint'),
                    language: state.language,
                    stops: state.stops,
                    onSelected: (stop) {
                      state.setManualLocation(stop);
                      _showStopSheet(context, state, stop);
                    },
                  ),
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    FilterChip(
                      selected: _showNetworkLines,
                      avatar: const Icon(Icons.alt_route, size: 17),
                      label: Text(state.tr('navLines')),
                      backgroundColor: Colors.white,
                      onSelected: (v) => setState(() => _showNetworkLines = v),
                    ),
                    const SizedBox(width: 8),
                    FilterChip(
                      selected: _showFacilities,
                      avatar: const Icon(Icons.local_parking, size: 17),
                      label: Text(state.tr('navNearby')),
                      backgroundColor: Colors.white,
                      onSelected: (v) => setState(() => _showFacilities = v),
                    ),
                    const SizedBox(width: 8),
                    ActionChip(
                      backgroundColor: Colors.white,
                      avatar: const Icon(Icons.warning_amber, size: 17, color: AppTheme.warningAmber),
                      label: Text('${state.alerts.length} ${state.tr('navAlerts')}'),
                      onPressed: () => state.setNavIndex(4),
                    ),
                  ],
                ),
              ),
              if (!state.hasGpsLocation) ...[
                const SizedBox(height: 6),
                Material(
                  color: Colors.white,
                  elevation: 3,
                  borderRadius: BorderRadius.circular(12),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.location_disabled, color: AppTheme.warningAmber, size: 18),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            state.locationNotice ?? state.tr('locationAccessNeeded'),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
              if (state.highlightedLine != null ||
                  state.selectedJourney != null ||
                  state.directionsTarget != null) ...[
                const SizedBox(height: 8),
                Material(
                  color: AppTheme.primaryBlue,
                  borderRadius: BorderRadius.circular(12),
                  elevation: 3,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    child: Row(
                      children: [
                        const Icon(Icons.navigation, color: Colors.white, size: 18),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            state.directionsTarget != null
                                ? '${state.tr('directions')}: ${state.directionsTarget!.name.inLang(state.language)}'
                                    '${state.directionsTarget!.distanceKm != null ? ' (${state.directionsTarget!.distanceKm!.toStringAsFixed(2)} km)' : ''}'
                                : state.highlightedLine != null
                                    ? '${state.highlightedLine!.code} — ${state.highlightedLine!.name.inLang(state.language)}'
                                    : '${state.selectedJourney!.durationMinutes} ${state.tr('minutes')} • ₹${state.selectedJourney!.fareInr.round()}',
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        TextButton(
                          onPressed: state.navigationActive
                              ? state.stopNavigation
                              : state.startNavigation,
                          child: Text(
                            state.navigationActive
                                ? state.tr('stopNavigation')
                                : state.tr('startNavigation'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        TextButton(
                          onPressed: state.clearMapOverlays,
                          child: Text(
                            state.tr('clearRoute'),
                            style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),

        // Bottom GPS & Quick Plan buttons
        if (state.hasGpsLocation && state.stops.isNotEmpty)
          Positioned(
            left: 12,
            right: 72,
            bottom: 76,
            child: _NearbyTransitCard(
              state: state,
              stops: _nearbyTransitStops(state).take(3).toList(),
              routesForStop: (stop) => _routesServingStop(state, stop),
              onStopTap: (stop) => _showStopSheet(context, state, stop),
              onRouteTap: state.showLineOnMap,
            ),
          ),
        Positioned(
          left: 12,
          right: 68,
          bottom: 16,
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppTheme.primaryBlue,
                    elevation: 4,
                  ),
                  onPressed: state.locating
                      ? null
                      : () async {
                          final ok = await state.locateWithGps();
                          if (!mounted) return;
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(state.locationNotice ??
                                  (ok ? 'Location updated' : state.tr('locationFailed'))),
                            ),
                          );
                        },
                  icon: state.locating
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.my_location),
                  label: Text(state.tr('findMyLocation')),
                ),
              ),
              const SizedBox(width: 10),
              ElevatedButton.icon(
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppTheme.accentTeal,
                  elevation: 4,
                ),
                onPressed: () => state.setNavIndex(1),
                icon: const Icon(Icons.directions),
                label: Text(state.tr('navPlan')),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _NearbyTransitCard extends StatelessWidget {
  final AppState state;
  final List<TransitStop> stops;
  final List<TransitRoute> Function(TransitStop) routesForStop;
  final ValueChanged<TransitStop> onStopTap;
  final ValueChanged<TransitRoute> onRouteTap;

  const _NearbyTransitCard({
    required this.state,
    required this.stops,
    required this.routesForStop,
    required this.onStopTap,
    required this.onRouteTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      elevation: 5,
      color: Colors.white,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.my_location, color: AppTheme.primaryBlue, size: 17),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'Near your live location',
                    style: Theme.of(context).textTheme.labelLarge,
                  ),
                ),
                Text('within 5 km', style: Theme.of(context).textTheme.labelSmall),
              ],
            ),
            const SizedBox(height: 5),
            if (stops.isEmpty)
              const Padding(
                padding: EdgeInsets.only(top: 5),
                child: Text('No mapped transit stops within 5 km.', style: TextStyle(fontSize: 12)),
              ),
            ...stops.map((stop) {
              final km = Distance().as(LengthUnit.Kilometer, state.userLocation, stop.point);
              final buses = routesForStop(stop);
              return Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: () => onStopTap(stop),
                        child: Text(
                          '${stop.name.inLang(state.language)} · ${km.toStringAsFixed(1)} km',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                    if (buses.isEmpty)
                      const Text('No bus listed', style: TextStyle(fontSize: 11, color: Colors.black54))
                    else
                      Wrap(
                        spacing: 3,
                        children: buses.take(3).map((route) => InkWell(
                          onTap: () => onRouteTap(route),
                          child: Chip(
                            visualDensity: VisualDensity.compact,
                            labelPadding: const EdgeInsets.symmetric(horizontal: 2),
                            padding: EdgeInsets.zero,
                            label: Text(route.code, style: const TextStyle(fontSize: 10)),
                          ),
                        )).toList(),
                      ),
                  ],
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
