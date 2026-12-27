import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/route_card.dart';
import '../widgets/transit_map.dart';
import '../widgets/voice_search_field.dart';

class JourneyPlannerScreen extends StatelessWidget {
  final bool isWideWeb;

  const JourneyPlannerScreen({super.key, required this.isWideWeb});

  void _showSnack(BuildContext context, String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? AppTheme.dangerRed : null,
      ),
    );
  }

  Widget _buildPlannerPanel(BuildContext context, AppState state) {
    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Search scope: World + Local vs Local Stops Only
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      selected: state.searchScope == 'all',
                      label: const Text('World + Local'),
                      avatar: const Icon(Icons.public, size: 16),
                      onSelected: (_) => state.setSearchScope('all'),
                    ),
                    ChoiceChip(
                      selected: state.searchScope == 'local',
                      label: const Text('Local Stops Only'),
                      avatar: const Icon(Icons.directions_transit, size: 16),
                      onSelected: (_) => state.setSearchScope('local'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Start location
                VoiceSearchField(
                  label: state.tr('startPoint'),
                  hint: state.searchScope == 'all'
                      ? 'Search any city, address, airport or stop...'
                      : state.tr('searchStopHint'),
                  language: state.language,
                  stops: state.stops,
                  selectedStop: state.useGpsAsStart ? null : state.fromStop,
                  prefixIcon: Icons.trip_origin,
                  onSearchLocations: state.searchLocations,
                  onSelected: (stop) => state.setFromStop(stop),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () async {
                        final ok = await state.locateWithGps();
                        if (ok) {
                          state.setUseGpsAsStart(true);
                        } else if (context.mounted) {
                          _showSnack(
                            context,
                            state.locationNotice ?? state.tr('locationFailed'),
                            isError: true,
                          );
                        }
                      },
                      icon: const Icon(Icons.my_location, size: 18),
                      label: Text(
                        state.useGpsAsStart
                            ? '✓ ${state.tr('useCurrentLocation')}'
                            : state.tr('useCurrentLocation'),
                      ),
                    ),
                    const Spacer(),
                    IconButton.outlined(
                      tooltip: state.tr('swap'),
                      onPressed: state.swapStops,
                      icon: const Icon(Icons.swap_vert),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Destination
                VoiceSearchField(
                  label: state.tr('destination'),
                  hint: state.searchScope == 'all'
                      ? 'Search Tokyo, London, Mumbai, MG Road...'
                      : state.tr('searchStopHint'),
                  language: state.language,
                  stops: state.stops,
                  selectedStop: state.toStop,
                  prefixIcon: Icons.location_on,
                  onSearchLocations: state.searchLocations,
                  onSelected: (stop) => state.setToStop(stop),
                ),
                const SizedBox(height: 12),

                // Private vehicle comparison picker for CO2/Money savings
                Row(
                  children: [
                    const Icon(Icons.eco, size: 18, color: AppTheme.walkGreen),
                    const SizedBox(width: 6),
                    Text(
                      '${state.tr('compareVehicle')}:',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: state.vehicleType,
                        isDense: true,
                        decoration: const InputDecoration(
                          contentPadding:
                              EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: 'car_petrol',
                            child: Text(state.tr('petrolCar')),
                          ),
                          DropdownMenuItem(
                            value: 'car_diesel',
                            child: Text(state.tr('dieselCar')),
                          ),
                          DropdownMenuItem(
                            value: 'scooter',
                            child: Text(state.tr('scooter')),
                          ),
                        ],
                        onChanged: (val) {
                          if (val != null) state.setVehicleType(val);
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                ElevatedButton.icon(
                  onPressed: state.planning
                      ? null
                      : () async {
                          await state.runJourneyPlanner();
                        },
                  icon: state.planning
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Icon(Icons.directions),
                  label: Text(state.tr('findRoutes')),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Sort controls: Fastest / Cheapest / Fewest Transfers
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              _sortChip(state, 'fastest', state.tr('sortFastest'), Icons.bolt),
              const SizedBox(width: 8),
              _sortChip(state, 'cheapest', state.tr('sortCheapest'), Icons.currency_rupee),
              const SizedBox(width: 8),
              _sortChip(
                state,
                'fewest_transfers',
                state.tr('sortFewestTransfers'),
                Icons.sync_alt,
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),

        if (state.errorMessage != null)
          Card(
            color: Colors.red.shade50,
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                state.errorMessage!,
                style: const TextStyle(color: AppTheme.dangerRed),
              ),
            ),
          ),

        if (state.journeyOptions.isEmpty && !state.planning)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 32, horizontal: 16),
            child: Center(
              child: Column(
                children: [
                  const Icon(Icons.alt_route, size: 52, color: Colors.blueGrey),
                  const SizedBox(height: 8),
                  Text(
                    'Select start and destination, then tap "${state.tr('findRoutes')}".',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                ],
              ),
            ),
          ),

        for (final JourneyOption opt in state.journeyOptions) ...[
          RouteCard(
            option: opt,
            language: state.language,
            selected: state.selectedJourney?.id == opt.id,
            onShowOnMap: () {
              state.selectJourneyOnMap(opt);
              if (!isWideWeb) {
                state.setNavIndex(0);
              }
            },
            onSaveFavorite: () async {
              try {
                await state.saveJourneyAsFavorite(opt);
                if (context.mounted) {
                  _showSnack(context, state.tr('savedToFavorites'));
                }
              } catch (e) {
                if (context.mounted) {
                  _showSnack(context, e.toString(), isError: true);
                }
              }
            },
            onLogTrip: () async {
              try {
                await state.logTakenTrip(opt);
                if (context.mounted) {
                  _showSnack(context, state.tr('tripLogged'));
                }
              } catch (e) {
                if (context.mounted) {
                  _showSnack(context, e.toString(), isError: true);
                }
              }
            },
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }

  Widget _sortChip(AppState state, String value, String label, IconData icon) {
    final selected = state.sortBy == value;
    return ChoiceChip(
      selected: selected,
      avatar: Icon(icon, size: 17, color: selected ? Colors.white : AppTheme.primaryBlue),
      label: Text(label),
      selectedColor: AppTheme.primaryBlue,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.primaryBlue,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => state.setSortBy(value),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // Web layout: Route results beside the interactive map
    if (isWideWeb) {
      return Row(
        children: [
          SizedBox(
            width: 440,
            child: _buildPlannerPanel(context, state),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: TransitMap(
              key: const ValueKey('planner_map_web'),
              center: state.userLocation,
              userLocation: state.userLocation,
              stops: state.stops,
              backgroundRoutes: state.routes,
              selectedJourney: state.selectedJourney,
              language: state.language,
            ),
          ),
        ],
      );
    }

    // Mobile layout: full-width planner & large cards
    return _buildPlannerPanel(context, state);
  }
}
