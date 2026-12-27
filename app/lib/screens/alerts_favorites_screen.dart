import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/savings_banner.dart';
import 'auth_screen.dart';

class AlertsFavoritesScreen extends StatelessWidget {
  const AlertsFavoritesScreen({super.key});

  Color _severityColor(String severity) {
    switch (severity) {
      case 'critical':
        return AppTheme.dangerRed;
      case 'warning':
        return AppTheme.warningAmber;
      default:
        return AppTheme.busBlue;
    }
  }

  IconData _severityIcon(String severity) {
    switch (severity) {
      case 'critical':
        return Icons.error;
      case 'warning':
        return Icons.warning_amber;
      default:
        return Icons.info;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return RefreshIndicator(
      onRefresh: state.refreshAllData,
      child: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          // Savings Banner
          SavingsBanner(user: state.user, language: state.language),
          const SizedBox(height: 16),

          // Favorites Section
          Row(
            children: [
              Expanded(
                child: Text(
                  state.tr('favorites'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              if (state.user == null)
                FilledButton.icon(
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AuthScreen()),
                    );
                  },
                  icon: const Icon(Icons.login, size: 18),
                  label: Text(state.tr('login')),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (state.user == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(state.tr('loginRequired')),
              ),
            )
          else if (state.user!.favorites.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(state.tr('noFavorites')),
              ),
            )
          else
            for (final FavoriteRoute fav in state.user!.favorites) ...[
              Card(
                child: ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AppTheme.accentTeal,
                    child: Icon(Icons.bookmark, color: Colors.white),
                  ),
                  title: Text(
                    fav.label,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  subtitle: Text(
                    '${fav.fromName} → ${fav.toName}'
                    '${fav.estimatedMinutes > 0 ? ' • ${fav.estimatedMinutes} min • ₹${fav.estimatedFare.round()}' : ''}',
                  ),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: state.tr('findRoutes'),
                        icon: const Icon(Icons.directions, color: AppTheme.primaryBlue),
                        onPressed: () => state.launchFavorite(fav),
                      ),
                      IconButton(
                        tooltip: state.tr('delete'),
                        icon: const Icon(Icons.delete_outline, color: AppTheme.dangerRed),
                        onPressed: () => state.deleteFavorite(fav.id),
                      ),
                    ],
                  ),
                  onTap: () => state.launchFavorite(fav),
                ),
              ),
              const SizedBox(height: 8),
            ],

          const SizedBox(height: 16),

          // Delay Alerts Section
          Text(
            state.tr('alerts'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 8),
          if (state.alerts.isEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Text(state.tr('noAlerts')),
              ),
            )
          else
            for (final TransitAlert alert in state.alerts) ...[
              Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: BorderSide(
                    color: _severityColor(alert.severity).withValues(alpha: 0.45),
                  ),
                ),
                child: ListTile(
                  contentPadding: const EdgeInsets.all(14),
                  leading: CircleAvatar(
                    backgroundColor: _severityColor(alert.severity),
                    child: Icon(_severityIcon(alert.severity), color: Colors.white),
                  ),
                  title: Text(
                    alert.title.inLang(state.language),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 4),
                      Text(alert.message.inLang(state.language)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        children: [
                          if (alert.routeCode.isNotEmpty)
                            Chip(
                              label: Text(alert.routeCode, style: const TextStyle(fontSize: 12)),
                              visualDensity: VisualDensity.compact,
                            ),
                          Chip(
                            label: Text(alert.mode.toUpperCase(), style: const TextStyle(fontSize: 12)),
                            visualDensity: VisualDensity.compact,
                          ),
                          if (alert.delayMinutes > 0)
                            Chip(
                              backgroundColor: Colors.orange.shade100,
                              label: Text(
                                '+${alert.delayMinutes} min ${state.tr('delay')}',
                                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600),
                              ),
                              visualDensity: VisualDensity.compact,
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 8),
            ],
        ],
      ),
    );
  }
}
