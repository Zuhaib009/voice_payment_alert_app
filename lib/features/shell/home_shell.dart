import 'package:material_ui/material_ui.dart';

import '../../ads/ad_banner.dart';
import '../../app/app_scope.dart';
import '../apps/apps_screen.dart';
import '../history/history_screen.dart';
import '../home/home_screen.dart';
import '../settings/settings_screen.dart';
import '../../l10n/strings.dart';

/// Bottom navigation: Home, History, Applications (Android only), Settings.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  void initState() {
    super.initState();
    // Ads (and Google's consent form, where required) start once the home
    // screen is up: never during onboarding, never delaying startup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) AppScope.of(context).ads.start();
    });
  }

  @override
  Widget build(BuildContext context) {
    final android = AppScope.of(context).isAndroid;
    final s = S.of(context);
    final pages = <(Widget, NavigationDestination)>[
      (
        HomeScreen(onOpenHistory: () => setState(() => _index = 1)),
        NavigationDestination(
            icon: const Icon(Icons.home_outlined),
            selectedIcon: const Icon(Icons.home),
            label: s.navHome),
      ),
      (
        const HistoryScreen(),
        NavigationDestination(
            icon: const Icon(Icons.receipt_long_outlined),
            selectedIcon: const Icon(Icons.receipt_long),
            label: s.navHistory),
      ),
      if (android)
        (
          const AppsScreen(),
          NavigationDestination(
              icon: const Icon(Icons.apps_outlined),
              selectedIcon: const Icon(Icons.apps),
              label: s.navApps),
        ),
      (
        const SettingsScreen(),
        NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings),
            label: s.navSettings),
      ),
    ];
    final index = _index.clamp(0, pages.length - 1);
    return Scaffold(
      body: IndexedStack(index: index, children: [for (final p in pages) p.$1]),
      bottomNavigationBar: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Kept in the tree on every tab so the loaded banner isn't
          // reloaded; just hidden on Settings.
          Visibility(
            visible: index != pages.length - 1,
            maintainState: true,
            child: const AdBanner(),
          ),
          NavigationBar(
            selectedIndex: index,
            onDestinationSelected: (i) => setState(() => _index = i),
            destinations: [for (final p in pages) p.$2],
          ),
        ],
      ),
    );
  }
}
