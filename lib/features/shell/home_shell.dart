import 'package:material_ui/material_ui.dart';

import '../../ads/ad_banner.dart';
import '../../app/app_controller.dart';
import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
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
  AppController? _controller;

  @override
  void initState() {
    super.initState();
    // Ads (and Google's consent form, where required) start once the home
    // screen is up: never during onboarding, never delaying startup.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final controller = AppScope.of(context);
      controller.ads.start();
      controller.checkOpenHistory();
      _askForNotificationsOnce(controller);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppScope.of(context);
    if (!identical(controller, _controller)) {
      _controller?.openHistory.removeListener(_showHistory);
      _controller = controller..openHistory.addListener(_showHistory);
    }
  }

  @override
  void dispose() {
    _controller?.openHistory.removeListener(_showHistory);
    super.dispose();
  }

  /// A tapped daily summary opens the History tab (which shows that day).
  void _showHistory() {
    if (mounted && _controller?.openHistory.value != null) setState(() => _index = 1);
  }

  /// Android 13+: the daily summary needs notification permission. Ask once,
  /// when the main screen first opens; later only from Settings.
  Future<void> _askForNotificationsOnce(AppController controller) async {
    final settings = controller.settings.value;
    if (!controller.isAndroid ||
        !settings.dailySummaryEnabled ||
        settings.notificationPromptDone ||
        controller.status.value.notificationsEnabled ||
        controller.status.value.sdkInt < 33) {
      return;
    }
    await controller.setSetting(SettingKeys.notificationPromptDone, true);
    await controller.requestNotifications();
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
