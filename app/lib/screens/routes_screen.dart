import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class RoutesScreen extends StatefulWidget {
  const RoutesScreen({super.key});

  @override
  State<RoutesScreen> createState() => _RoutesScreenState();
}

class _RoutesScreenState extends State<RoutesScreen> {
  String _modeFilter = 'all';

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final filtered = state.routes.where((r) {
      if (_modeFilter == 'all') return true;
      return r.mode == _modeFilter;
    }).toList();

    return RefreshIndicator(
      onRefresh: state.refreshAllData,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _chip('all', state.tr('allModes'), Icons.directions_transit),
                const SizedBox(width: 8),
                _chip('metro', state.tr('metro'), Icons.subway),
                const SizedBox(width: 8),
                _chip('bus', state.tr('bus'), Icons.directions_bus),
              ],
            ),
          ),
          const SizedBox(height: 12),
          for (final TransitRoute r in filtered) ...[
            _buildRouteCard(context, state, r),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }

  Widget _chip(String value, String label, IconData icon) {
    final selected = _modeFilter == value;
    return ChoiceChip(
      selected: selected,
      avatar: Icon(icon, size: 17, color: selected ? Colors.white : AppTheme.primaryBlue),
      label: Text(label),
      selectedColor: AppTheme.primaryBlue,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.primaryBlue,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => setState(() => _modeFilter = value),
    );
  }

  Widget _buildRouteCard(BuildContext context, AppState state, TransitRoute r) {
    final lineColor = AppTheme.parseHex(r.colorHex);
    return Card(
      child: ExpansionTile(
        leading: CircleAvatar(
          backgroundColor: lineColor,
          child: Icon(
            r.mode == 'metro' ? Icons.subway : Icons.directions_bus,
            color: Colors.white,
          ),
        ),
        title: Text(
          '${r.code} — ${r.name.inLang(state.language)}',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          '${r.operatorName} • ${r.stops.length} ${state.tr('stops')} • '
          '${r.schedule.firstDeparture}–${r.schedule.lastDeparture}',
        ),
        childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
        children: [
          if (r.description.isNotEmpty) ...[
            Align(
              alignment: Alignment.centerLeft,
              child: Text(r.description, style: Theme.of(context).textTheme.bodySmall),
            ),
            const SizedBox(height: 10),
          ],
          // Schedule & Fare Summary Box
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppTheme.surfaceTint,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  state.tr('schedules'),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                Text(
                  '${state.tr('firstTrain')}: ${r.schedule.firstDeparture}  •  '
                  '${state.tr('lastTrain')}: ${r.schedule.lastDeparture}  •  '
                  '${state.tr('frequency')} ${r.schedule.frequencyMinutes} min '
                  '(${state.tr('peakFreq')}: ${r.schedule.peakFrequencyMinutes} min)',
                ),
                if (r.schedule.sampleDepartures.isNotEmpty) ...[
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: r.schedule.sampleDepartures
                        .map(
                          (t) => Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: Colors.blueGrey.shade100),
                            ),
                            child: Text(t, style: const TextStyle(fontSize: 12)),
                          ),
                        )
                        .toList(),
                  ),
                ],
                const Divider(height: 18),
                Text(
                  '${state.tr('fareRule')}: '
                  '${state.tr('baseFare')} ₹${r.fare.baseFare.round()}  •  '
                  '${state.tr('perKm')} ₹${r.fare.perKmRate}  •  '
                  '${state.tr('maxFare')} ₹${r.fare.maxFare.round()}',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Ordered stop list
          Align(
            alignment: Alignment.centerLeft,
            child: Text(
              state.tr('stops'),
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
          const SizedBox(height: 6),
          for (final entry in r.stops)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(color: lineColor, shape: BoxShape.circle),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(entry.stop.name.inLang(state.language)),
                  ),
                  Text(
                    '${entry.cumulativeMinutes} min • ${entry.cumulativeDistanceKm} km',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              style: ElevatedButton.styleFrom(backgroundColor: lineColor),
              onPressed: () => state.showLineOnMap(r),
              icon: const Icon(Icons.map),
              label: Text(state.tr('viewLine')),
            ),
          ),
        ],
      ),
    );
  }
}
