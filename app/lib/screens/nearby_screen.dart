import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class NearbyScreen extends StatelessWidget {
  const NearbyScreen({super.key});

  Color _typeColor(String type) {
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

  IconData _typeIcon(String type) {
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

  String _typeLabel(AppState state, String type) {
    switch (type) {
      case 'metro_station':
        return state.tr('metroStation');
      case 'auto_stand':
        return state.tr('autoStand');
      case 'taxi_stand':
        return state.tr('taxiStand');
      case 'parking':
        return state.tr('parking');
      default:
        return state.tr('busStop');
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    final filters = [
      ('all', state.tr('allModes'), Icons.near_me),
      ('bus_stop', state.tr('busStop'), Icons.directions_bus),
      ('metro_station', state.tr('metroStation'), Icons.subway),
      ('auto_stand', state.tr('autoStand'), Icons.electric_rickshaw),
      ('taxi_stand', state.tr('taxiStand'), Icons.local_taxi),
      ('parking', state.tr('parking'), Icons.local_parking),
    ];

    return RefreshIndicator(
      onRefresh: state.refreshFacilities,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  state.tr('nearbyFacilities'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              FilledButton.tonalIcon(
                onPressed: state.locating ? null : state.locateWithGps,
                icon: const Icon(Icons.my_location, size: 18),
                label: const Text('GPS'),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            'Reference: ${state.userLocation.latitude.toStringAsFixed(4)}, '
            '${state.userLocation.longitude.toStringAsFixed(4)} '
            '(${state.hasGpsLocation ? 'Live GPS' : 'Bengaluru Center / Manual'})',
            style: Theme.of(context).textTheme.bodySmall,
          ),
          const SizedBox(height: 12),

          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: filters.map((f) {
                final selected = state.nearbyFilter == f.$1;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                    selected: selected,
                    avatar: Icon(f.$3,
                        size: 16,
                        color: selected ? Colors.white : AppTheme.primaryBlue),
                    label: Text(f.$2),
                    selectedColor: AppTheme.primaryBlue,
                    labelStyle: TextStyle(
                      color: selected ? Colors.white : AppTheme.primaryBlue,
                      fontWeight: FontWeight.w600,
                    ),
                    onSelected: (_) => state.setNearbyFilter(f.$1),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),

          for (final TransportFacility fac in state.facilities) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: _typeColor(fac.type),
                          child: Icon(_typeIcon(fac.type), color: Colors.white),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                fac.name.inLang(state.language),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${_typeLabel(state, fac.type)} • ${fac.address}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                        if (fac.distanceKm != null)
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: AppTheme.surfaceTint,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '${fac.distanceKm!.toStringAsFixed(2)} km',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppTheme.primaryBlue,
                                  ),
                                ),
                                Text(
                                  '${fac.walkingMinutes ?? 0} min ${fac.direction ?? ''}',
                                  style: const TextStyle(fontSize: 11),
                                ),
                              ],
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Hours: ${fac.openHours}${fac.capacity.isNotEmpty ? ' • ${fac.capacity}' : ''}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                    if (fac.notes.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(fac.notes, style: Theme.of(context).textTheme.bodySmall),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ElevatedButton.icon(
                          onPressed: () => state.showDirectionsToFacility(fac),
                          icon: const Icon(Icons.directions_walk, size: 18),
                          label: Text(state.tr('directions')),
                        ),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final uri = Uri.parse(
                              'https://www.openstreetmap.org/directions?engine=fossgis_osrm_foot&route=${state.userLocation.latitude}%2C${state.userLocation.longitude}%3B${fac.lat}%2C${fac.lng}',
                            );
                            await launchUrl(uri, mode: LaunchMode.externalApplication);
                          },
                          icon: const Icon(Icons.open_in_new, size: 18),
                          label: Text(state.tr('openInMaps')),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}
