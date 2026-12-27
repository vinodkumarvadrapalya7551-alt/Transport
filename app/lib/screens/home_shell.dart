import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'admin_screen.dart';
import 'alerts_favorites_screen.dart';
import 'auth_screen.dart';
import 'explore_map_screen.dart';
import 'journey_planner_screen.dart';
import 'nearby_screen.dart';
import 'routes_screen.dart';
import 'settings_screen.dart';

class HomeShell extends StatelessWidget {
  const HomeShell({super.key});

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final width = MediaQuery.of(context).size.width;
    final bool isWide = width >= 900;

    if (state.loadingInit) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const CircularProgressIndicator(),
              const SizedBox(height: 16),
              Text(state.tr('appName'), style: Theme.of(context).textTheme.titleLarge),
              Text(state.tr('appSubtitle'), style: Theme.of(context).textTheme.bodySmall),
            ],
          ),
        ),
      );
    }

    // Screen list matching nav indices:
    // 0=Explore, 1=Routes Planner, 2=Lines, 3=Nearby, 4=Alerts/Favorites, 5=Settings, 6=Admin (Web only)
    final pages = <Widget>[
      const ExploreMapScreen(),
      JourneyPlannerScreen(isWideWeb: isWide),
      const RoutesScreen(),
      const NearbyScreen(),
      const AlertsFavoritesScreen(),
      const SettingsScreen(),
      if (kIsWeb) const AdminScreen(),
    ];

    final currentIndex = state.selectedNavIndex.clamp(0, pages.length - 1);

    final navItems = <(IconData, String)>[
      (Icons.map_outlined, state.tr('navMap')),
      (Icons.directions, state.tr('navPlan')),
      (Icons.alt_route, state.tr('navLines')),
      (Icons.near_me_outlined, state.tr('navNearby')),
      (Icons.notifications_outlined, state.tr('navAlerts')),
      (Icons.settings_outlined, state.tr('navSettings')),
      if (kIsWeb) (Icons.admin_panel_settings_outlined, state.tr('navAdmin')),
    ];

    if (isWide) {
      // WEB LAYOUT: Side menu + route results beside the map
      return Scaffold(
        appBar: AppBar(
          title: Row(
            children: [
              const Icon(Icons.directions_transit),
              const SizedBox(width: 10),
              Text(state.tr('appName')),
              const SizedBox(width: 12),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                decoration: BoxDecoration(
                  color: Colors.white24,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  state.hasGpsLocation
                      ? state.tr('liveLocationActive')
                      : state.tr('locationAccessNeeded'),
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ],
          ),
          actions: [
            if (state.errorMessage != null)
              IconButton(
                tooltip: state.tr('retry'),
                onPressed: state.refreshAllData,
                icon: const Icon(Icons.sync_problem, color: Colors.amberAccent),
              ),
            IconButton(
              tooltip: state.tr('largeText'),
              onPressed: () => state.setLargeText(!state.largeText),
              icon: Icon(
                Icons.text_fields,
                color: state.largeText ? Colors.amberAccent : Colors.white,
              ),
            ),
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: Colors.white),
              onPressed: () {
                if (state.user == null) {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const AuthScreen()),
                  );
                } else {
                  state.setNavIndex(5);
                }
              },
              icon: Icon(state.user == null ? Icons.login : Icons.account_circle),
              label: Text(state.user?.name ?? state.tr('login')),
            ),
            const SizedBox(width: 12),
          ],
        ),
        body: Row(
          children: [
            Container(
              width: 220,
              color: Colors.white,
              child: Column(
                children: [
                  const SizedBox(height: 12),
                  Expanded(
                    child: ListView.builder(
                      itemCount: navItems.length,
                      itemBuilder: (ctx, i) {
                        final selected = i == currentIndex;
                        return Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
                          child: ListTile(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                            selected: selected,
                            selectedTileColor: AppTheme.primaryBlue.withValues(alpha: 0.12),
                            selectedColor: AppTheme.primaryBlue,
                            leading: Icon(navItems[i].$1),
                            title: Text(
                              navItems[i].$2,
                              style: TextStyle(
                                fontWeight: selected ? FontWeight.bold : FontWeight.w500,
                              ),
                            ),
                            onTap: () => state.setNavIndex(i),
                          ),
                        );
                      },
                    ),
                  ),
                  const Divider(height: 1),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _miniLangChip(state, 'en', 'EN'),
                        _miniLangChip(state, 'hi', 'हि'),
                        _miniLangChip(state, 'kn', 'ಕ'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  if (state.errorMessage != null) _offlineBanner(state),
                  Expanded(child: pages[currentIndex]),
                ],
              ),
            ),
          ],
        ),
      );
    }

    // MOBILE LAYOUT: Bottom navigation, full-screen map, and large buttons
    final mobileNavIndex = currentIndex < 5 ? currentIndex : 0;

    return Scaffold(
      appBar: currentIndex == 0
          ? null // Full-screen map on Explore tab
          : AppBar(
              title: Text(navItems[currentIndex].$2),
              actions: [
                IconButton(
                  tooltip: state.tr('largeText'),
                  onPressed: () => state.setLargeText(!state.largeText),
                  icon: Icon(
                    Icons.text_fields,
                    color: state.largeText ? Colors.amberAccent : Colors.white,
                  ),
                ),
                IconButton(
                  tooltip: state.tr('navSettings'),
                  onPressed: () => state.setNavIndex(5),
                  icon: const Icon(Icons.settings),
                ),
              ],
            ),
      body: SafeArea(
        child: Column(
          children: [
            if (state.errorMessage != null) _offlineBanner(state),
            Expanded(child: pages[currentIndex]),
          ],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: mobileNavIndex,
        onDestinationSelected: (idx) => state.setNavIndex(idx),
        height: state.largeText ? 76 : 68,
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.map_outlined),
            selectedIcon: const Icon(Icons.map),
            label: state.tr('navMap'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.directions_outlined),
            selectedIcon: const Icon(Icons.directions),
            label: state.tr('navPlan'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.alt_route),
            selectedIcon: const Icon(Icons.alt_route),
            label: state.tr('navLines'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.near_me_outlined),
            selectedIcon: const Icon(Icons.near_me),
            label: state.tr('navNearby'),
          ),
          NavigationDestination(
            icon: const Icon(Icons.notifications_outlined),
            selectedIcon: const Icon(Icons.notifications),
            label: state.tr('navAlerts'),
          ),
        ],
      ),
    );
  }

  Widget _offlineBanner(AppState state) {
    return Material(
      color: AppTheme.dangerRed,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          children: [
            const Icon(Icons.cloud_off, color: Colors.white, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                state.tr('noInternet'),
                style: const TextStyle(color: Colors.white, fontSize: 12.5),
              ),
            ),
            TextButton(
              onPressed: state.refreshAllData,
              child: Text(
                state.tr('retry'),
                style: const TextStyle(color: Colors.amberAccent, fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _miniLangChip(AppState state, String code, String label) {
    final selected = state.language == code;
    return ChoiceChip(
      selected: selected,
      visualDensity: VisualDensity.compact,
      label: Text(label),
      selectedColor: AppTheme.primaryBlue,
      labelStyle: TextStyle(
        color: selected ? Colors.white : AppTheme.primaryBlue,
        fontWeight: FontWeight.bold,
        fontSize: 12,
      ),
      onSelected: (_) => state.setLanguage(code),
    );
  }
}
