import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
import '../../l10n/strings.dart';

/// First screen on first launch: choose the app's language.
/// Urdu also switches announcements to Urdu, English to English; both can be
/// changed separately later (onboarding's voice step and Settings).
class LanguageScreen extends StatelessWidget {
  const LanguageScreen({super.key});

  Future<void> _choose(BuildContext context, String code) async {
    final controller = AppScope.of(context);
    // Both apply at once (before their database writes finish), so a slow
    // or stuck write can never keep this screen open.
    await Future.wait([
      controller.setSetting(SettingKeys.appLanguage, code),
      controller.setSetting(SettingKeys.language, code),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    // Shown before any choice, so every line is in both languages.
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 480),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(Icons.translate, size: 56, color: scheme.primary),
                  const SizedBox(height: 16),
                  Text('اپنی زبان منتخب کریں',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: theme.textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text('Choose your language',
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.titleMedium),
                  const SizedBox(height: 32),
                  _LanguageCard(
                    title: 'اردو',
                    subtitle: 'Urdu',
                    rtl: true,
                    onTap: () => _choose(context, 'ur'),
                  ),
                  const SizedBox(height: 12),
                  _LanguageCard(
                    title: 'English',
                    subtitle: 'انگریزی',
                    rtl: false,
                    onTap: () => _choose(context, 'en'),
                  ),
                  const SizedBox(height: 24),
                  Text(S.urdu.changeLanguageLater,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.rtl,
                      style: theme.textTheme.bodySmall),
                  Text(S.english.changeLanguageLater,
                      textAlign: TextAlign.center,
                      textDirection: TextDirection.ltr,
                      style: theme.textTheme.bodySmall),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageCard extends StatelessWidget {
  const _LanguageCard({
    required this.title,
    required this.subtitle,
    required this.rtl,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final bool rtl;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
          child: Directionality(
            textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: theme.textTheme.headlineSmall),
                      Text(subtitle, style: theme.textTheme.bodyMedium),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
