import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'app/app_controller.dart';
import 'app/app_scope.dart';
import 'app/theme.dart';
import 'data/app_settings.dart';
import 'features/onboarding/language_screen.dart';
import 'features/onboarding/onboarding_screen.dart';
import 'features/shell/home_shell.dart';
import 'l10n/strings.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  // Draw a frame straight away. Startup work used to run before runApp, so
  // any failure there left the system launch screen (black in dark mode) up
  // for good.
  runApp(const StartupApp());
}

/// Shows a splash while [AppController] loads, then the app, or an error
/// with a Retry button if loading fails or takes too long.
class StartupApp extends StatefulWidget {
  const StartupApp({
    super.key,
    this.create = AppController.create,
    this.minSplash = const Duration(milliseconds: 1500),
  });

  final Future<AppController> Function() create;

  /// The splash stays at least this long, so it is seen rather than flashed.
  final Duration minSplash;

  @visibleForTesting
  static const timeout = Duration(seconds: 20);

  @override
  State<StartupApp> createState() => _StartupAppState();
}

class _StartupAppState extends State<StartupApp> {
  AppController? _controller;
  Object? _error;
  int _attempt = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final attempt = ++_attempt;
    setState(() => _error = null);
    try {
      final results = await Future.wait<Object?>(eagerError: true, [
        widget.create().timeout(StartupApp.timeout),
        if (attempt == 1 && widget.minSplash > Duration.zero)
          Future<void>.delayed(widget.minSplash),
      ]);
      final controller = results.first! as AppController;
      if (!mounted || attempt != _attempt) return;
      setState(() => _controller = controller);
    } catch (e) {
      if (!mounted || attempt != _attempt) return;
      setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller != null) return MoneyReaderApp(controller: controller);
    return MaterialApp(
      title: 'Voice Payment Alert',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      home: _error == null
          ? const _Splash()
          : _StartupError(error: _error!, onRetry: _load),
    );
  }
}

/// Brand colour behind the splash (same as the Android/iOS launch screens).
const Color splashBackground = Color(0xFF072E3E);

/// Full-screen splash picture (assets/branding/splash.jpg).
class _Splash extends StatelessWidget {
  const _Splash();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: splashBackground,
      body: Stack(
        fit: StackFit.expand,
        children: [
          Image.asset(
            'assets/branding/splash.jpg',
            fit: BoxFit.cover,
            semanticLabel: 'Voice Payment Alert',
            // Keeps the brand colour (no broken-image icon) if it can't load.
            errorBuilder: (_, _, _) => const SizedBox.shrink(),
          ),
          const Positioned(
            left: 0,
            right: 0,
            bottom: 48,
            child: Center(
              child: SizedBox.square(
                dimension: 24,
                child: CircularProgressIndicator(
                    strokeWidth: 2.5, color: Colors.white70),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _StartupError extends StatelessWidget {
  const _StartupError({required this.error, required this.onRetry});

  final Object error;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final timedOut = error is TimeoutException;
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.error_outline,
                  size: 48, color: Theme.of(context).colorScheme.error),
              const SizedBox(height: 16),
              Text("Voice Payment Alert couldn't start",
                  textAlign: TextAlign.center, style: text.titleLarge),
              const SizedBox(height: 8),
              Text(
                timedOut
                    ? 'Loading took too long. Background announcements keep working. Tap Retry.'
                    : 'Background announcements keep working. Tap Retry; if this keeps happening, '
                        'restart the phone and send the details below to the developer.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              SelectableText('$error',
                  textAlign: TextAlign.center, style: text.bodySmall),
              const SizedBox(height: 24),
              Center(
                child: FilledButton.icon(
                  onPressed: onRetry,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class MoneyReaderApp extends StatefulWidget {
  const MoneyReaderApp({super.key, required this.controller});

  final AppController controller;

  @override
  State<MoneyReaderApp> createState() => _MoneyReaderAppState();
}

class _MoneyReaderAppState extends State<MoneyReaderApp> {
  final _messenger = GlobalKey<ScaffoldMessengerState>();

  AppController get controller => widget.controller;

  @override
  void initState() {
    super.initState();
    controller.storageError.addListener(_showStorageError);
  }

  @override
  void didUpdateWidget(MoneyReaderApp old) {
    super.didUpdateWidget(old);
    if (!identical(old.controller, controller)) {
      old.controller.storageError.removeListener(_showStorageError);
      controller.storageError.addListener(_showStorageError);
    }
  }

  @override
  void dispose() {
    controller.storageError.removeListener(_showStorageError);
    super.dispose();
  }

  /// A setting could not be saved: say so, with the technical reason.
  void _showStorageError() {
    final error = controller.storageError.value;
    final messenger = _messenger.currentState;
    if (error == null || messenger == null) return;
    final s = S.forCode(controller.settings.value.appLanguage);
    messenger.showSnackBar(SnackBar(
      duration: const Duration(seconds: 10),
      content: Text('${s.couldNotSave}\n$error', maxLines: 6),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return AppScope(
      controller: controller,
      child: ValueListenableBuilder<AppSettings>(
        valueListenable: controller.settings,
        builder: (context, settings, _) => MaterialApp(
          scaffoldMessengerKey: _messenger,
          title: 'Voice Payment Alert',
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light(),
          darkTheme: AppTheme.dark(),
          themeMode: AppTheme.modeFrom(settings.themeMode),
          // Urdu switches every screen to Urdu, right to left, including
          // Flutter's own dialogs (time picker, etc.).
          locale: Locale(settings.appLanguage),
          supportedLocales: const [Locale('en'), Locale('ur')],
          localizationsDelegates: GlobalMaterialLocalizations.delegates,
          home: _home(settings),
        ),
      ),
    );
  }

  Widget _home(AppSettings settings) {
    // First launch: language first (existing users who already finished
    // onboarding are not asked again; it is in Settings).
    if (!settings.appLanguageChosen && !settings.onboardingDone) {
      return const LanguageScreen();
    }
    if (settings.onboardingDone || !controller.isAndroid) return const HomeShell();
    return const OnboardingScreen();
  }
}
