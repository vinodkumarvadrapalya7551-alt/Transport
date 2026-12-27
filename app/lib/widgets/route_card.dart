import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';
import '../theme/app_theme.dart';

class RouteCard extends StatefulWidget {
  final JourneyOption option;
  final String language;
  final bool selected;
  final VoidCallback onShowOnMap;
  final VoidCallback onSaveFavorite;
  final VoidCallback onLogTrip;

  const RouteCard({
    super.key,
    required this.option,
    required this.language,
    required this.selected,
    required this.onShowOnMap,
    required this.onSaveFavorite,
    required this.onLogTrip,
  });

  @override
  State<RouteCard> createState() => _RouteCardState();
}

class _RouteCardState extends State<RouteCard> {
  bool _expanded = false;

  String _tr(String key) => AppStrings.t(widget.language, key);

  Color _modeColor(String mode) {
    switch (mode) {
      case 'metro':
        return AppTheme.metroPurple;
      case 'walk':
        return AppTheme.walkGreen;
      default:
        return AppTheme.busBlue;
    }
  }

  IconData _modeIcon(String mode) {
    switch (mode) {
      case 'metro':
        return Icons.subway;
      case 'walk':
        return Icons.directions_walk;
      default:
        return Icons.directions_bus;
    }
  }

  String _categoryLabel(String cat) {
    switch (cat) {
      case 'metro':
        return _tr('metro');
      case 'walk':
        return _tr('walking');
      case 'combined':
        return _tr('combined');
      default:
        return _tr('bus');
    }
  }

  @override
  Widget build(BuildContext context) {
    final opt = widget.option;
    final transferText = opt.transfers == 0
        ? _tr('direct')
        : '${opt.transfers} ${opt.transfers == 1 ? _tr('transfer') : _tr('transfers')}';

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: widget.selected ? AppTheme.primaryBlue : const Color(0xFFD9E2EC),
          width: widget.selected ? 2.2 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () {
          setState(() => _expanded = !_expanded);
          widget.onShowOnMap();
        },
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header row: Category badge + Recommended + Duration
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: opt.category == 'combined'
                          ? AppTheme.accentTeal.withValues(alpha: 0.14)
                          : _modeColor(opt.category).withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _categoryLabel(opt.category),
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        color: opt.category == 'combined'
                            ? AppTheme.accentTeal
                            : _modeColor(opt.category),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (opt.recommended)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade100,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.star, size: 14, color: Colors.amber.shade900),
                          const SizedBox(width: 3),
                          Text(
                            _tr('recommended'),
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: Colors.amber.shade900,
                            ),
                          ),
                        ],
                      ),
                    ),
                  const Spacer(),
                  Text(
                    '${opt.durationMinutes} ${_tr('minutes')}',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          color: AppTheme.primaryBlue,
                          fontWeight: FontWeight.bold,
                        ),
                  ),
                ],
              ),
              const SizedBox(height: 10),

              // Visual leg chain (icons + codes)
              Wrap(
                spacing: 6,
                runSpacing: 6,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  for (int i = 0; i < opt.legs.length; i++) ...[
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                      decoration: BoxDecoration(
                        color: AppTheme.parseHex(opt.legs[i].colorHex,
                            fallback: _modeColor(opt.legs[i].mode)),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(_modeIcon(opt.legs[i].mode),
                              size: 15, color: Colors.white),
                          const SizedBox(width: 4),
                          Text(
                            opt.legs[i].routeCode == 'WALK'
                                ? _tr('walking')
                                : opt.legs[i].routeCode,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (i < opt.legs.length - 1)
                      const Icon(Icons.arrow_forward, size: 16, color: Colors.grey),
                  ],
                ],
              ),
              const SizedBox(height: 10),

              // Key metrics row: Fare, Distance, Transfers
              Wrap(
                spacing: 14,
                runSpacing: 6,
                children: [
                  _metric(Icons.currency_rupee, '₹${opt.fareInr.round()}'),
                  _metric(Icons.straighten, '${opt.distanceKm.toStringAsFixed(1)} km'),
                  _metric(Icons.sync_alt, transferText),
                ],
              ),
              const SizedBox(height: 10),

              // Savings highlight pill
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.savings, size: 16, color: AppTheme.walkGreen),
                        const SizedBox(width: 4),
                        Text(
                          '${_tr('savedMoney')}: ₹${opt.savings.moneySavedInr.round()}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.eco, size: 16, color: AppTheme.walkGreen),
                        const SizedBox(width: 4),
                        Text(
                          '${_tr('savedCo2')}: ${opt.savings.co2SavedKg.toStringAsFixed(2)} kg',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF1B5E20),
                          ),
                        ),
                      ],
                    ),
                    Text(
                      '(${_tr('vsPrivate')} ${opt.savings.vehicleLabel}: ₹${opt.savings.privateVehicleCostInr.round()})',
                      style: TextStyle(fontSize: 12, color: Colors.green.shade900),
                    ),
                  ],
                ),
              ),

              if (_expanded) ...[
                const Divider(height: 20),
                Text(
                  _tr('stepDetails'),
                  style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                ),
                const SizedBox(height: 8),
                for (final leg in opt.legs)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 15,
                          backgroundColor: AppTheme.parseHex(leg.colorHex,
                              fallback: _modeColor(leg.mode)),
                          child: Icon(_modeIcon(leg.mode), size: 16, color: Colors.white),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${leg.routeName.inLang(widget.language)} (${leg.routeCode})',
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${leg.fromStop.name.inLang(widget.language)} → ${leg.toStop.name.inLang(widget.language)}',
                              ),
                              Text(
                                '${leg.durationMinutes} ${_tr('minutes')} • ${leg.distanceKm} km'
                                '${leg.fareInr > 0 ? ' • ₹${leg.fareInr.round()}' : ''}'
                                '${leg.nextDepartureMinutes > 0 ? ' • Next in ~${leg.nextDepartureMinutes} min' : ''}',
                                style: Theme.of(context).textTheme.bodySmall,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
              ],

              const SizedBox(height: 10),
              // Action buttons
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.onShowOnMap,
                    icon: const Icon(Icons.map, size: 18),
                    label: Text(_tr('showOnMap')),
                  ),
                  OutlinedButton.icon(
                    onPressed: widget.onSaveFavorite,
                    icon: const Icon(Icons.bookmark_add_outlined, size: 18),
                    label: Text(_tr('saveFavorite')),
                  ),
                  FilledButton.tonalIcon(
                    onPressed: widget.onLogTrip,
                    icon: const Icon(Icons.check_circle_outline, size: 18),
                    label: Text(_tr('logTrip')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _metric(IconData icon, String value) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 17, color: AppTheme.primaryBlue),
        const SizedBox(width: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
      ],
    );
  }
}
