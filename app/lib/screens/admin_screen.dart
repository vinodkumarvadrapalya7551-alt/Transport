import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'auth_screen.dart';

class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key});

  @override
  State<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends State<AdminScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabs;
  Map<String, dynamic>? _overview;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _tabs = TabController(length: 4, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _loadOverview());
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  Future<void> _loadOverview() async {
    final state = context.read<AppState>();
    if (state.user?.isAdmin != true) return;
    setState(() => _loading = true);
    try {
      final data = await state.api.fetchAdminOverview();
      if (mounted) setState(() => _overview = data);
    } catch (_) {}
    if (mounted) setState(() => _loading = false);
  }

  Future<void> _reloadAll(AppState state) async {
    await state.refreshAllData();
    await _loadOverview();
  }

  void _snack(String msg, {bool err = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: err ? AppTheme.dangerRed : null),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();

    // Strictly Web-Only Admin Panel
    if (!kIsWeb) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.desktop_windows,
                      size: 54, color: AppTheme.primaryBlue),
                  const SizedBox(height: 12),
                  Text(state.tr('adminWebOnlyTitle'),
                      style: Theme.of(context).textTheme.titleLarge,
                      textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  Text(state.tr('adminWebOnlyDesc'),
                      textAlign: TextAlign.center),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // Require Admin role login
    if (state.user == null || !state.user!.isAdmin) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.admin_panel_settings,
                      size: 58, color: AppTheme.metroPurple),
                  const SizedBox(height: 12),
                  Text(state.tr('adminWebOnlyTitle'),
                      style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 8),
                  Text(
                    state.tr('adminLoginPrompt'),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    state.tr('demoAdmin'),
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const AuthScreen()),
                      ).then((_) => _loadOverview());
                    },
                    icon: const Icon(Icons.login),
                    label: Text(state.tr('login')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Column(
      children: [
        // Overview strip
        Container(
          color: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Text(state.tr('adminOverview'),
                      style: Theme.of(context).textTheme.titleLarge),
                  const Spacer(),
                  if (_loading)
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  const SizedBox(width: 8),
                  IconButton.outlined(
                    tooltip: 'Refresh',
                    onPressed: () => _reloadAll(state),
                    icon: const Icon(Icons.refresh),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 12,
                runSpacing: 12,
                children: [
                  _kpi('Stops', '${_overview?['stops'] ?? state.stops.length}', Icons.place, AppTheme.busBlue),
                  _kpi('Routes', '${_overview?['routes'] ?? state.routes.length}', Icons.alt_route, AppTheme.metroPurple),
                  _kpi('Active Alerts', '${_overview?['activeAlerts'] ?? state.alerts.length}', Icons.warning_amber, AppTheme.warningAmber),
                  _kpi('Facilities', '${_overview?['facilities'] ?? state.facilities.length}', Icons.local_parking, AppTheme.accentTeal),
                  _kpi('Users', '${_overview?['users'] ?? '-'}', Icons.people, AppTheme.primaryBlue),
                ],
              ),
            ],
          ),
        ),
        Material(
          color: AppTheme.primaryBlue,
          child: TabBar(
            controller: _tabs,
            labelColor: Colors.white,
            unselectedLabelColor: Colors.white70,
            indicatorColor: Colors.amberAccent,
            tabs: [
              Tab(icon: const Icon(Icons.place), text: state.tr('manageStops')),
              Tab(icon: const Icon(Icons.alt_route), text: state.tr('manageRoutes')),
              Tab(icon: const Icon(Icons.warning_amber), text: state.tr('manageAlerts')),
              Tab(icon: const Icon(Icons.local_parking), text: state.tr('manageFacilities')),
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabs,
            children: [
              _buildStopsTab(state),
              _buildRoutesTab(state),
              _buildAlertsTab(state),
              _buildFacilitiesTab(state),
            ],
          ),
        ),
      ],
    );
  }

  Widget _kpi(String label, String value, IconData icon, Color color) {
    return Container(
      width: 155,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, color: color, size: 28),
          const SizedBox(width: 10),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(value,
                  style: TextStyle(
                      fontSize: 20, fontWeight: FontWeight.bold, color: color)),
              Text(label, style: const TextStyle(fontSize: 12)),
            ],
          ),
        ],
      ),
    );
  }

  // ---------------- STOPS CRUD ----------------
  Widget _buildStopsTab(AppState state) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_stop',
        onPressed: () => _openStopDialog(state),
        icon: const Icon(Icons.add),
        label: Text('${state.tr('add')} Stop'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: state.stops.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final s = state.stops[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: s.type == 'metro'
                    ? AppTheme.metroPurple
                    : (s.type == 'interchange' ? AppTheme.primaryBlue : AppTheme.busBlue),
                child: Text(
                  s.code.length > 3 ? s.code.substring(0, 3) : s.code,
                  style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                ),
              ),
              title: Text('${s.name.en} (${s.code})',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${s.area} • ${s.type} • ${s.lat.toStringAsFixed(4)}, ${s.lng.toStringAsFixed(4)}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: AppTheme.primaryBlue),
                    onPressed: () => _openStopDialog(state, existing: s),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: AppTheme.dangerRed),
                    onPressed: () async {
                      try {
                        await state.api.deleteStop(s.id);
                        await _reloadAll(state);
                        _snack('Stop deleted');
                      } catch (e) {
                        _snack(e.toString(), err: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openStopDialog(AppState state, {TransitStop? existing}) async {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final enCtrl = TextEditingController(text: existing?.name.en ?? '');
    final hiCtrl = TextEditingController(text: existing?.name.hi ?? '');
    final knCtrl = TextEditingController(text: existing?.name.kn ?? '');
    final areaCtrl = TextEditingController(text: existing?.area ?? '');
    final latCtrl = TextEditingController(text: existing?.lat.toString() ?? '12.9716');
    final lngCtrl = TextEditingController(text: existing?.lng.toString() ?? '77.5946');
    String type = existing?.type ?? 'bus';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Stop' : 'Edit Stop'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Stop Code (e.g. HAL)')),
                  const SizedBox(height: 8),
                  TextField(controller: enCtrl, decoration: const InputDecoration(labelText: 'Name (English)')),
                  const SizedBox(height: 8),
                  TextField(controller: hiCtrl, decoration: const InputDecoration(labelText: 'Name (Hindi)')),
                  const SizedBox(height: 8),
                  TextField(controller: knCtrl, decoration: const InputDecoration(labelText: 'Name (Kannada)')),
                  const SizedBox(height: 8),
                  TextField(controller: areaCtrl, decoration: const InputDecoration(labelText: 'Area')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'bus', child: Text('Bus')),
                      DropdownMenuItem(value: 'metro', child: Text('Metro')),
                      DropdownMenuItem(value: 'interchange', child: Text('Interchange')),
                    ],
                    onChanged: (v) => setS(() => type = v ?? 'bus'),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: latCtrl, decoration: const InputDecoration(labelText: 'Latitude'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: lngCtrl, decoration: const InputDecoration(labelText: 'Longitude'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(state.tr('cancel'))),
            ElevatedButton(
              onPressed: () async {
                final payload = {
                  'code': codeCtrl.text.trim(),
                  'name': {'en': enCtrl.text.trim(), 'hi': hiCtrl.text.trim(), 'kn': knCtrl.text.trim()},
                  'type': type,
                  'area': areaCtrl.text.trim(),
                  'lat': double.tryParse(latCtrl.text.trim()) ?? 12.9716,
                  'lng': double.tryParse(lngCtrl.text.trim()) ?? 77.5946,
                };
                try {
                  if (existing == null) {
                    await state.api.createStop(payload);
                  } else {
                    await state.api.updateStop(existing.id, payload);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _reloadAll(state);
                  _snack(existing == null ? 'Stop added' : 'Stop updated');
                } catch (e) {
                  _snack(e.toString(), err: true);
                }
              },
              child: Text(state.tr('save')),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- ROUTES, SCHEDULES & FARES CRUD ----------------
  Widget _buildRoutesTab(AppState state) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_route',
        onPressed: () => _openRouteDialog(state),
        icon: const Icon(Icons.add),
        label: Text('${state.tr('add')} Route'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: state.routes.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final r = state.routes[i];
          return Card(
            child: ListTile(
              leading: CircleAvatar(
                backgroundColor: AppTheme.parseHex(r.colorHex),
                child: Icon(
                  r.mode == 'metro' ? Icons.subway : Icons.directions_bus,
                  color: Colors.white,
                ),
              ),
              title: Text('${r.code} — ${r.name.en}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                'Schedule: ${r.schedule.firstDeparture}–${r.schedule.lastDeparture} (every ${r.schedule.frequencyMinutes}m)  •  '
                'Fare: ₹${r.fare.baseFare.round()} + ₹${r.fare.perKmRate}/km (max ₹${r.fare.maxFare.round()})',
              ),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: AppTheme.primaryBlue),
                    onPressed: () => _openRouteDialog(state, existing: r),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: AppTheme.dangerRed),
                    onPressed: () async {
                      try {
                        await state.api.deleteRoute(r.id);
                        await _reloadAll(state);
                        _snack('Route deleted');
                      } catch (e) {
                        _snack(e.toString(), err: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openRouteDialog(AppState state, {TransitRoute? existing}) async {
    final codeCtrl = TextEditingController(text: existing?.code ?? '');
    final enCtrl = TextEditingController(text: existing?.name.en ?? '');
    final opCtrl = TextEditingController(text: existing?.operatorName ?? 'BMTC');
    final colorCtrl = TextEditingController(text: existing?.colorHex ?? '#1565C0');
    final firstCtrl = TextEditingController(text: existing?.schedule.firstDeparture ?? '05:30');
    final lastCtrl = TextEditingController(text: existing?.schedule.lastDeparture ?? '23:00');
    final freqCtrl = TextEditingController(text: '${existing?.schedule.frequencyMinutes ?? 10}');
    final peakCtrl = TextEditingController(text: '${existing?.schedule.peakFrequencyMinutes ?? 6}');
    final baseFareCtrl = TextEditingController(text: '${existing?.fare.baseFare ?? 10}');
    final perKmCtrl = TextEditingController(text: '${existing?.fare.perKmRate ?? 2}');
    final maxFareCtrl = TextEditingController(text: '${existing?.fare.maxFare ?? 60}');
    String mode = existing?.mode ?? 'bus';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Route' : 'Edit Route, Schedule & Fare'),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    children: [
                      Expanded(child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Code (e.g. B-401)'))),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: mode,
                          decoration: const InputDecoration(labelText: 'Mode'),
                          items: const [
                            DropdownMenuItem(value: 'bus', child: Text('Bus')),
                            DropdownMenuItem(value: 'metro', child: Text('Metro')),
                          ],
                          onChanged: (v) => setS(() => mode = v ?? 'bus'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: enCtrl, decoration: const InputDecoration(labelText: 'Route Name (English)')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: opCtrl, decoration: const InputDecoration(labelText: 'Operator'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: colorCtrl, decoration: const InputDecoration(labelText: 'Color Hex'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Align(alignment: Alignment.centerLeft, child: Text('Schedule', style: TextStyle(fontWeight: FontWeight.bold))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: firstCtrl, decoration: const InputDecoration(labelText: 'First (HH:MM)'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: lastCtrl, decoration: const InputDecoration(labelText: 'Last (HH:MM)'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: freqCtrl, decoration: const InputDecoration(labelText: 'Freq (min)'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: peakCtrl, decoration: const InputDecoration(labelText: 'Peak (min)'))),
                    ],
                  ),
                  const SizedBox(height: 12),
                  const Align(alignment: Alignment.centerLeft, child: Text('Fare Rule (INR)', style: TextStyle(fontWeight: FontWeight.bold))),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: baseFareCtrl, decoration: const InputDecoration(labelText: 'Base ₹'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: perKmCtrl, decoration: const InputDecoration(labelText: 'Per km ₹'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: maxFareCtrl, decoration: const InputDecoration(labelText: 'Max ₹'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(state.tr('cancel'))),
            ElevatedButton(
              onPressed: () async {
                final payload = {
                  'code': codeCtrl.text.trim(),
                  'name': {'en': enCtrl.text.trim()},
                  'mode': mode,
                  'operator': opCtrl.text.trim(),
                  'colorHex': colorCtrl.text.trim(),
                  'schedule': {
                    'firstDeparture': firstCtrl.text.trim(),
                    'lastDeparture': lastCtrl.text.trim(),
                    'frequencyMinutes': int.tryParse(freqCtrl.text.trim()) ?? 10,
                    'peakFrequencyMinutes': int.tryParse(peakCtrl.text.trim()) ?? 6,
                  },
                  'fare': {
                    'baseFare': double.tryParse(baseFareCtrl.text.trim()) ?? 10,
                    'perKmRate': double.tryParse(perKmCtrl.text.trim()) ?? 2,
                    'maxFare': double.tryParse(maxFareCtrl.text.trim()) ?? 60,
                  },
                };
                try {
                  if (existing == null) {
                    await state.api.createRoute(payload);
                  } else {
                    await state.api.updateRoute(existing.id, payload);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _reloadAll(state);
                  _snack(existing == null ? 'Route created' : 'Route updated');
                } catch (e) {
                  _snack(e.toString(), err: true);
                }
              },
              child: Text(state.tr('save')),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- ALERTS CRUD ----------------
  Widget _buildAlertsTab(AppState state) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_alert',
        onPressed: () => _openAlertDialog(state),
        icon: const Icon(Icons.add_alert),
        label: Text('${state.tr('add')} Alert'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: state.alerts.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final a = state.alerts[i];
          return Card(
            child: ListTile(
              leading: Icon(
                Icons.warning_amber,
                color: a.severity == 'critical' ? AppTheme.dangerRed : AppTheme.warningAmber,
              ),
              title: Text(a.title.en, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${a.routeCode} • ${a.mode} • +${a.delayMinutes}m\n${a.message.en}'),
              isThreeLine: true,
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: AppTheme.primaryBlue),
                    onPressed: () => _openAlertDialog(state, existing: a),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: AppTheme.dangerRed),
                    onPressed: () async {
                      try {
                        await state.api.deleteAlert(a.id);
                        await _reloadAll(state);
                        _snack('Alert deleted');
                      } catch (e) {
                        _snack(e.toString(), err: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openAlertDialog(AppState state, {TransitAlert? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title.en ?? '');
    final msgCtrl = TextEditingController(text: existing?.message.en ?? '');
    final codeCtrl = TextEditingController(text: existing?.routeCode ?? '');
    final delayCtrl = TextEditingController(text: '${existing?.delayMinutes ?? 10}');
    String severity = existing?.severity ?? 'warning';
    String mode = existing?.mode ?? 'bus';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Publish Delay Alert' : 'Edit Alert'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: titleCtrl, decoration: const InputDecoration(labelText: 'Title')),
                  const SizedBox(height: 8),
                  TextField(controller: msgCtrl, maxLines: 2, decoration: const InputDecoration(labelText: 'Message')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: severity,
                          decoration: const InputDecoration(labelText: 'Severity'),
                          items: const [
                            DropdownMenuItem(value: 'info', child: Text('Info')),
                            DropdownMenuItem(value: 'warning', child: Text('Warning')),
                            DropdownMenuItem(value: 'critical', child: Text('Critical')),
                          ],
                          onChanged: (v) => setS(() => severity = v ?? 'warning'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          value: mode,
                          decoration: const InputDecoration(labelText: 'Mode'),
                          items: const [
                            DropdownMenuItem(value: 'all', child: Text('All')),
                            DropdownMenuItem(value: 'bus', child: Text('Bus')),
                            DropdownMenuItem(value: 'metro', child: Text('Metro')),
                          ],
                          onChanged: (v) => setS(() => mode = v ?? 'all'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: codeCtrl, decoration: const InputDecoration(labelText: 'Route Code'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: delayCtrl, decoration: const InputDecoration(labelText: 'Delay (min)'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(state.tr('cancel'))),
            ElevatedButton(
              onPressed: () async {
                final payload = {
                  'title': {'en': titleCtrl.text.trim()},
                  'message': {'en': msgCtrl.text.trim()},
                  'severity': severity,
                  'mode': mode,
                  'routeCode': codeCtrl.text.trim(),
                  'delayMinutes': int.tryParse(delayCtrl.text.trim()) ?? 0,
                  'active': true,
                };
                try {
                  if (existing == null) {
                    await state.api.createAlert(payload);
                  } else {
                    await state.api.updateAlert(existing.id, payload);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _reloadAll(state);
                  _snack(existing == null ? 'Alert published' : 'Alert updated');
                } catch (e) {
                  _snack(e.toString(), err: true);
                }
              },
              child: Text(state.tr('save')),
            ),
          ],
        ),
      ),
    );
  }

  // ---------------- FACILITIES CRUD ----------------
  Widget _buildFacilitiesTab(AppState state) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_fac',
        onPressed: () => _openFacilityDialog(state),
        icon: const Icon(Icons.add),
        label: Text('${state.tr('add')} Facility'),
      ),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: state.facilities.length,
        separatorBuilder: (_, __) => const SizedBox(height: 8),
        itemBuilder: (ctx, i) {
          final f = state.facilities[i];
          return Card(
            child: ListTile(
              title: Text(f.name.en, style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text('${f.type} • ${f.address} • ${f.openHours}'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: const Icon(Icons.edit, color: AppTheme.primaryBlue),
                    onPressed: () => _openFacilityDialog(state, existing: f),
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete, color: AppTheme.dangerRed),
                    onPressed: () async {
                      try {
                        await state.api.deleteFacility(f.id);
                        await _reloadAll(state);
                        _snack('Facility deleted');
                      } catch (e) {
                        _snack(e.toString(), err: true);
                      }
                    },
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Future<void> _openFacilityDialog(AppState state, {TransportFacility? existing}) async {
    final nameCtrl = TextEditingController(text: existing?.name.en ?? '');
    final addrCtrl = TextEditingController(text: existing?.address ?? '');
    final hoursCtrl = TextEditingController(text: existing?.openHours ?? '24/7');
    final capCtrl = TextEditingController(text: existing?.capacity ?? '');
    final latCtrl = TextEditingController(text: '${existing?.lat ?? 12.9716}');
    final lngCtrl = TextEditingController(text: '${existing?.lng ?? 77.5946}');
    String type = existing?.type ?? 'auto_stand';

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setS) => AlertDialog(
          title: Text(existing == null ? 'Add Facility' : 'Edit Facility'),
          content: SizedBox(
            width: 440,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: nameCtrl, decoration: const InputDecoration(labelText: 'Name')),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: type,
                    decoration: const InputDecoration(labelText: 'Type'),
                    items: const [
                      DropdownMenuItem(value: 'bus_stop', child: Text('Bus Stop')),
                      DropdownMenuItem(value: 'metro_station', child: Text('Metro Station')),
                      DropdownMenuItem(value: 'auto_stand', child: Text('Auto Stand')),
                      DropdownMenuItem(value: 'taxi_stand', child: Text('Taxi Stand')),
                      DropdownMenuItem(value: 'parking', child: Text('Parking')),
                    ],
                    onChanged: (v) => setS(() => type = v ?? 'auto_stand'),
                  ),
                  const SizedBox(height: 8),
                  TextField(controller: addrCtrl, decoration: const InputDecoration(labelText: 'Address')),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: hoursCtrl, decoration: const InputDecoration(labelText: 'Open Hours'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: capCtrl, decoration: const InputDecoration(labelText: 'Capacity'))),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: TextField(controller: latCtrl, decoration: const InputDecoration(labelText: 'Latitude'))),
                      const SizedBox(width: 8),
                      Expanded(child: TextField(controller: lngCtrl, decoration: const InputDecoration(labelText: 'Longitude'))),
                    ],
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(state.tr('cancel'))),
            ElevatedButton(
              onPressed: () async {
                final payload = {
                  'name': {'en': nameCtrl.text.trim()},
                  'type': type,
                  'address': addrCtrl.text.trim(),
                  'openHours': hoursCtrl.text.trim(),
                  'capacity': capCtrl.text.trim(),
                  'lat': double.tryParse(latCtrl.text.trim()) ?? 12.9716,
                  'lng': double.tryParse(lngCtrl.text.trim()) ?? 77.5946,
                };
                try {
                  if (existing == null) {
                    await state.api.createFacility(payload);
                  } else {
                    await state.api.updateFacility(existing.id, payload);
                  }
                  if (ctx.mounted) Navigator.pop(ctx);
                  await _reloadAll(state);
                  _snack(existing == null ? 'Facility added' : 'Facility updated');
                } catch (e) {
                  _snack(e.toString(), err: true);
                }
              },
              child: Text(state.tr('save')),
            ),
          ],
        ),
      ),
    );
  }
}
