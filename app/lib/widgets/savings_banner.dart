import 'package:flutter/material.dart';
import '../l10n/app_strings.dart';
import '../models/models.dart';

class SavingsBanner extends StatelessWidget {
  final AppUser? user;
  final String language;

  const SavingsBanner({super.key, this.user, required this.language});

  @override
  Widget build(BuildContext context) {
    String tr(String k) => AppStrings.t(language, k);

    final trips = user?.totalTripsLogged ?? 0;
    final money = user?.totalMoneySavedInr.round() ?? 0;
    final co2 = (user?.totalCo2SavedKg ?? 0).toStringAsFixed(1);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF1B5E20), Color(0xFF00897B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.eco, color: Colors.white, size: 22),
              const SizedBox(width: 8),
              Text(
                tr('ecoSavings'),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(child: _statBox(tr('savedMoney'), '₹$money', Icons.savings)),
              const SizedBox(width: 10),
              Expanded(child: _statBox(tr('savedCo2'), '$co2 kg', Icons.cloud_done)),
              const SizedBox(width: 10),
              Expanded(child: _statBox(tr('totalTrips'), '$trips', Icons.directions_transit)),
            ],
          ),
          if (user == null) ...[
            const SizedBox(height: 10),
            Text(
              tr('loginRequired'),
              style: const TextStyle(color: Colors.white70, fontSize: 12.5),
            ),
          ],
        ],
      ),
    );
  }

  Widget _statBox(String label, String value, IconData icon) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 20),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.bold,
              fontSize: 17,
            ),
          ),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 11.5),
          ),
        ],
      ),
    );
  }
}
