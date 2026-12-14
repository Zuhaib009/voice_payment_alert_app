import 'package:material_ui/material_ui.dart';

import '../../l10n/privacy_policy_content.dart';
import '../../l10n/strings.dart';

Future<void> openPrivacyPolicy(BuildContext context) => Navigator.of(context)
    .push(MaterialPageRoute<void>(builder: (_) => const PrivacyPolicyScreen()));

/// The full privacy policy, in the app's language. Works offline; the same
/// text is published as docs/privacy_policy.html for the Play listing.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    final policy = PrivacyPolicy.of(urdu: s.isUrdu);
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: Text(policy.title)),
      body: SelectionArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: [
            Text(policy.appName, style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(policy.effective, style: theme.textTheme.bodySmall),
            for (final section in policy.sections) ...[
              const SizedBox(height: 20),
              Text(section.title, style: theme.textTheme.titleMedium),
              for (final item in section.items)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: item.startsWith('• ')
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text('•  '),
                            Expanded(child: Text(item.substring(2))),
                          ],
                        )
                      : Text(item),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
