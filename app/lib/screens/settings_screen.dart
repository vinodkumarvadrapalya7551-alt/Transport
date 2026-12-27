import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'auth_screen.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _urlCtrl;

  @override
  void initState() {
    super.initState();
    _urlCtrl = TextEditingController(text: context.read<AppState>().apiBaseUrl);
  }

  @override
  void dispose() {
    _urlCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    return ListView(
      padding: const EdgeInsets.all(14),
      children: [
        // Account card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: state.user == null
                ? Row(
                    children: [
                      const CircleAvatar(
                        radius: 26,
                        backgroundColor: AppTheme.primaryBlue,
                        child: Icon(Icons.person, color: Colors.white, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(state.tr('login'),
                                style: Theme.of(context).textTheme.titleMedium),
                            Text(state.tr('loginRequired'),
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const AuthScreen()),
                          );
                        },
                        child: Text(state.tr('login')),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      CircleAvatar(
                        radius: 26,
                        backgroundColor: state.user!.isAdmin
                            ? AppTheme.metroPurple
                            : AppTheme.accentTeal,
                        child: Icon(
                          state.user!.isAdmin
                              ? Icons.admin_panel_settings
                              : Icons.person,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(state.user!.name,
                                style: Theme.of(context).textTheme.titleMedium),
                            Text('${state.user!.email} • ${state.user!.role.toUpperCase()}',
                                style: Theme.of(context).textTheme.bodySmall),
                          ],
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: state.logout,
                        icon: const Icon(Icons.logout, size: 18),
                        label: Text(state.tr('logout')),
                      ),
                    ],
                  ),
          ),
        ),
        const SizedBox(height: 14),

        // Language picker (English, Hindi, Kannada)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.language, color: AppTheme.primaryBlue),
                    const SizedBox(width: 8),
                    Text(state.tr('language'),
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 10,
                  children: [
                    _langButton(state, 'en', 'English'),
                    _langButton(state, 'hi', 'हिन्दी (Hindi)'),
                    _langButton(state, 'kn', 'ಕನ್ನಡ (Kannada)'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Large readable text accessibility toggle
        Card(
          child: SwitchListTile(
            secondary: const Icon(Icons.text_fields, color: AppTheme.primaryBlue),
            title: Text(state.tr('largeText')),
            subtitle: Text(state.tr('largeTextDesc')),
            value: state.largeText,
            onChanged: (v) => state.setLargeText(v),
          ),
        ),
        const SizedBox(height: 14),

        // Private vehicle comparison
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.eco, color: AppTheme.walkGreen),
                    const SizedBox(width: 8),
                    Text(state.tr('compareVehicle'),
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 10),
                SegmentedButton<String>(
                  segments: [
                    ButtonSegment(value: 'car_petrol', label: Text(state.tr('petrolCar'))),
                    ButtonSegment(value: 'car_diesel', label: Text(state.tr('dieselCar'))),
                    ButtonSegment(value: 'scooter', label: Text(state.tr('scooter'))),
                  ],
                  selected: {state.vehicleType},
                  onSelectionChanged: (set) => state.setVehicleType(set.first),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Backend API URL config (essential for running on real Android/iOS phones)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.cloud_outlined, color: AppTheme.primaryBlue),
                    const SizedBox(width: 8),
                    Text(state.tr('backendUrl'),
                        style: Theme.of(context).textTheme.titleMedium),
                  ],
                ),
                const SizedBox(height: 6),
                Text(state.tr('backendUrlHint'),
                    style: Theme.of(context).textTheme.bodySmall),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _urlCtrl,
                        decoration: const InputDecoration(
                          hintText: 'http://192.168.1.10:5000/api',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton(
                      onPressed: () async {
                        await state.setApiBaseUrl(_urlCtrl.text);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('Updated API URL: ${state.apiBaseUrl}')),
                          );
                        }
                      },
                      child: Text(state.tr('save')),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Sample Data Notice
        Card(
          color: const Color(0xFFFFF8E1),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(Icons.info_outline, color: AppTheme.warningAmber),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    '${state.tr('sampleDataBadge')}\n'
                    'Schedules, fares, facilities, and delay alerts use clearly labelled sample data for Bengaluru.',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: const Color(0xFF5D4037),
                        ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _langButton(AppState state, String code, String label) {
    final selected = state.language == code;
    return ChoiceChip(
      selected: selected,
      label: Text(label),
      selectedColor: AppTheme.primaryBlue,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.primaryBlue,
        fontWeight: FontWeight.w600,
      ),
      onSelected: (_) => state.setLanguage(code),
    );
  }
}
