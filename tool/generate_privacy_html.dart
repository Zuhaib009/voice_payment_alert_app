// Builds docs/privacy_policy.html from lib/l10n/privacy_policy_content.dart,
// so the web page linked from Google Play matches the policy in the app.
//
//   dart run tool/generate_privacy_html.dart
//
// Run it again after changing the policy text or AppInfo, then upload the file.

import 'dart:io';

import 'package:money_reader/app/app_info.dart';
import 'package:money_reader/l10n/privacy_policy_content.dart';

void main() {
  final out = File('docs/privacy_policy.html');
  out.parent.createSync(recursive: true);
  out.writeAsStringSync(buildPrivacyHtml());
  stdout.writeln('Wrote ${out.path}');
}

String buildPrivacyHtml() {
  final b = StringBuffer()
    ..writeln('<!DOCTYPE html>')
    ..writeln('<html lang="en">')
    ..writeln('<head>')
    ..writeln('<meta charset="utf-8">')
    ..writeln('<meta name="viewport" content="width=device-width, initial-scale=1">')
    ..writeln('<title>${_esc(AppInfo.appName)} – Privacy Policy</title>')
    ..writeln('<style>')
    ..writeln('body{font-family:system-ui,-apple-system,"Segoe UI",Roboto,sans-serif;'
        'max-width:760px;margin:0 auto;padding:24px 20px 48px;line-height:1.6;color:#1b1b1f}')
    ..writeln('h1{margin-bottom:0}h2{margin-top:28px;font-size:1.15em}'
        '.date{color:#555;margin-top:4px}ul{padding-inline-start:22px}'
        'a{color:#0b57d0;word-break:break-all}hr{margin:48px 0;border:0;border-top:1px solid #ddd}')
    ..writeln('[lang=ur]{font-family:"Noto Nastaliq Urdu","Jameel Noori Nastaleeq",serif;'
        'line-height:2.2}')
    ..writeln('</style>')
    ..writeln('</head>')
    ..writeln('<body>')
    ..writeln('<p><a href="#en">English</a> · <a href="#ur">اردو</a></p>');
  _policy(b, PrivacyPolicy.of(urdu: false), 'en', 'ltr');
  b.writeln('<hr>');
  _policy(b, PrivacyPolicy.of(urdu: true), 'ur', 'rtl');
  b
    ..writeln('</body>')
    ..writeln('</html>');
  return b.toString();
}

void _policy(StringBuffer b, PrivacyPolicy p, String lang, String dir) {
  b
    ..writeln('<section id="$lang" lang="$lang" dir="$dir">')
    ..writeln('<h1>${_esc(p.appName)} – ${_esc(p.title)}</h1>')
    ..writeln('<p class="date">${_esc(p.effective)}</p>');
  for (final s in p.sections) {
    b.writeln('<h2>${_esc(s.title)}</h2>');
    var inList = false;
    for (final item in s.items) {
      final bullet = item.startsWith('• ');
      if (bullet && !inList) b.writeln('<ul>');
      if (!bullet && inList) b.writeln('</ul>');
      inList = bullet;
      b.writeln(bullet
          ? '<li>${_link(item.substring(2))}</li>'
          : '<p>${_link(item)}</p>');
    }
    if (inList) b.writeln('</ul>');
  }
  b.writeln('</section>');
}

String _esc(String s) => s
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');

/// Escapes [s] and turns web addresses and email addresses into links.
String _link(String s) => _esc(s).replaceAllMapped(
      RegExp(r'https?://[^\s<]+|[\w.+-]+@[\w-]+\.[\w.-]*\w'),
      (m) {
        final t = m[0]!;
        final href = t.startsWith('http') ? t : 'mailto:$t';
        return '<a href="$href">$t</a>';
      },
    );
