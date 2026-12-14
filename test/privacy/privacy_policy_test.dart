import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:money_reader/features/settings/privacy_policy_screen.dart';
import 'package:money_reader/l10n/privacy_policy_content.dart';

import '../../tool/generate_privacy_html.dart';

void main() {
  test('English and Urdu policies have the same sections', () {
    final en = PrivacyPolicy.of(urdu: false);
    final ur = PrivacyPolicy.of(urdu: true);
    expect(ur.sections.length, en.sections.length);
    for (var i = 0; i < en.sections.length; i++) {
      expect(ur.sections[i].items.length, en.sections[i].items.length,
          reason: 'section "${en.sections[i].title}"');
    }
  });

  test('the policy covers what Play reviewers look for', () {
    final text = PrivacyPolicy.of(urdu: false)
        .sections
        .expand((s) => [s.title, ...s.items])
        .join('\n');
    for (final topic in [
      'Notification access',
      'AdMob',
      'advertising ID',
      'never uploads',
      'Clear history',
      'Children',
      'Contact',
    ]) {
      expect(text, contains(topic));
    }
  });

  test('docs/privacy_policy.html is up to date', () {
    final file = File('docs/privacy_policy.html');
    expect(file.existsSync(), isTrue,
        reason: 'run: dart run tool/generate_privacy_html.dart');
    expect(file.readAsStringSync(), buildPrivacyHtml(),
        reason: 'policy text changed: dart run tool/generate_privacy_html.dart');
  });

  for (final code in ['en', 'ur']) {
    testWidgets('privacy policy screen renders in $code', (tester) async {
      await tester.pumpWidget(MaterialApp(
        locale: Locale(code),
        supportedLocales: const [Locale('en'), Locale('ur')],
        localizationsDelegates: GlobalMaterialLocalizations.delegates,
        home: const PrivacyPolicyScreen(),
      ));
      final policy = PrivacyPolicy.of(urdu: code == 'ur');
      expect(find.text(policy.title), findsOneWidget);
      expect(find.text(policy.effective), findsOneWidget);
      await tester.scrollUntilVisible(
          find.text(policy.sections.last.title), 300);
      expect(tester.takeException(), isNull);
    });
  }
}
