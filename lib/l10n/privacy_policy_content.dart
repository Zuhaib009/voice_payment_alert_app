// Privacy policy text, in English and Urdu. Pure Dart (no Flutter imports) so
// tool/generate_privacy_html.dart can build docs/privacy_policy.html from the
// same text that the app shows. Keep it in step with what the app really does.

import '../app/app_info.dart';

class PolicySection {
  const PolicySection(this.title, this.items);

  final String title;

  /// Paragraphs. An item starting with "• " is shown as a bullet point.
  final List<String> items;
}

class PrivacyPolicy {
  const PrivacyPolicy({
    required this.appName,
    required this.title,
    required this.effective,
    required this.sections,
  });

  final String appName;
  final String title;
  final String effective;
  final List<PolicySection> sections;

  static PrivacyPolicy of({required bool urdu}) => urdu ? _urdu : _english;
}

const _name = AppInfo.appName;
const _dev = AppInfo.developerName;
const _email = AppInfo.contactEmail;
const _adsPolicy = 'https://policies.google.com/technologies/partner-sites';
const _googlePrivacy = 'https://policies.google.com/privacy';

const _english = PrivacyPolicy(
  appName: _name,
  title: 'Privacy Policy',
  effective: 'Effective date: ${AppInfo.policyEffectiveDate}',
  sections: [
    PolicySection('Summary', [
      '$_name ("the app") is published by $_dev. It reads payment notifications from the '
          'wallet, bank and messaging apps you choose and announces the transactions aloud.',
      'Your messages and transactions are processed and stored only on your phone. The app '
          'has no accounts and no servers of its own, and it never uploads, sells or shares '
          'your messages or transactions. The only data that leaves your phone is what Google '
          'AdMob uses to show ads (see "Advertising").',
    ]),
    PolicySection('Information the app reads', [
      '• Notifications from the apps you select in the Applications tab (for example '
          'JazzCash, Easypaisa, bank apps and your SMS app). The app reads the title and text '
          'to find transaction details. Notifications from apps you have not selected are '
          'ignored without their text being read.',
      '• On iPhone, messages you paste into the app with "Read a message".',
      '• The list of apps installed on your phone that can be opened from the launcher, only '
          'to let you choose which apps to monitor. This list is not stored or sent anywhere.',
      'The app does not have permission to read your SMS inbox, contacts, call log, location, '
          'camera, microphone or files.',
    ]),
    PolicySection('Information stored on your phone', [
      '• For each transaction: the amount, whether money was received or sent, the other '
          'party\'s name as written in the message, the source app, the date and time and, '
          'if "Keep original message text" is on, the original message text.',
      '• Your settings: language, voice, announcement hours, selected apps and similar choices.',
      'One-time passwords (OTPs), PINs, passwords, verification codes and security alerts are '
          'ignored and never saved.',
      'This data is kept in the app\'s private storage. It is excluded from Android cloud '
          'backup and device-to-device transfer.',
    ]),
    PolicySection('How long data is kept and how to delete it', [
      '• Transactions older than the period you choose in Settings → "Keep history for" '
          '(30, 90 or 365 days) are deleted automatically.',
      '• History → "Clear history" deletes all transactions at once, and you can delete a '
          'single transaction from its details screen.',
      '• Turning off "Keep original message text" deletes the stored message texts.',
      '• Uninstalling the app deletes all of its data.',
    ]),
    PolicySection('Advertising', [
      'The app shows ads from Google AdMob (Google LLC). To show and measure ads, AdMob may '
          'collect and process device information such as the advertising ID, IP address, '
          'device model, operating system and ad interactions, and may use cookies or similar '
          'technologies. Your messages and transactions are never given to AdMob or any other '
          'ad network.',
      'Where required by law (for example in the EEA and the UK), the app asks for your consent '
          'before personalised ads are shown. You can change that choice in Settings → '
          '"Ad privacy choices" when it is shown. You can also reset or delete your advertising '
          'ID, or opt out of ads personalisation, in your phone\'s Google settings.',
      'How Google uses data from apps that use its services: $_adsPolicy',
      'Google Privacy Policy: $_googlePrivacy',
    ]),
    PolicySection('Permissions', [
      '• Notification access: to read notifications from the apps you select. You grant it in '
          'Android settings and can turn it off at any time.',
      '• Internet: used only by Google AdMob to load ads.',
      '• Run at startup: to reconnect the notification reader after the phone restarts.',
      '• Prevent phone from sleeping: briefly, so an announcement can finish while the screen '
          'is off.',
    ]),
    PolicySection('Sharing and selling of data', [
      'We do not sell, rent or share your personal information. We do not receive your '
          'messages or transactions at all, because they never leave your phone. Apart from '
          'Google AdMob as described above, the app has no analytics, tracking or third-party '
          'data services.',
    ]),
    PolicySection('Security', [
      'Your data stays in the app\'s private storage, which other apps cannot read. Use a '
          'screen lock on your phone to protect it if your phone is lost.',
    ]),
    PolicySection('Children', [
      'The app is not directed to children under 13 and we do not knowingly collect '
          'information from children.',
    ]),
    PolicySection('Changes to this policy', [
      'We may update this policy when the app changes. The new version will be shown in the '
          'app and at the policy\'s web address, with a new effective date.',
    ]),
    PolicySection('Contact', [
      'Questions or requests about privacy: $_email',
    ]),
  ],
);

const _urdu = PrivacyPolicy(
  appName: 'وائس پیمنٹ الرٹ',
  title: 'رازداری کی پالیسی',
  effective: 'نافذ العمل تاریخ: ${AppInfo.policyEffectiveDate}',
  sections: [
    PolicySection('خلاصہ', [
      'وائس پیمنٹ الرٹ ("ایپ") $_dev کی جانب سے شائع کی گئی ہے۔ یہ آپ کی منتخب کردہ والٹ، بینک اور '
          'میسجنگ ایپس کے ادائیگی کے نوٹیفکیشن پڑھتی ہے اور لین دین کا آواز میں اعلان کرتی ہے۔',
      'آپ کے پیغامات اور لین دین صرف آپ کے فون پر پروسیس اور محفوظ ہوتے ہیں۔ ایپ کا نہ کوئی اکاؤنٹ ہے '
          'نہ اپنا کوئی سرور، اور یہ آپ کے پیغامات یا لین دین کبھی اپ لوڈ، فروخت یا شیئر نہیں کرتی۔ '
          'آپ کے فون سے صرف وہی ڈیٹا باہر جاتا ہے جو Google AdMob اشتہارات دکھانے کے لیے استعمال '
          'کرتا ہے (دیکھیں "اشتہارات")۔',
    ]),
    PolicySection('ایپ کون سی معلومات پڑھتی ہے', [
      '• ایپس ٹیب میں آپ کی منتخب کردہ ایپس کے نوٹیفکیشن (مثلاً جاز کیش، ایزی پیسہ، بینک ایپس اور آپ کی '
          'ایس ایم ایس ایپ)۔ ایپ لین دین کی تفصیل جاننے کے لیے عنوان اور متن پڑھتی ہے۔ جو ایپس آپ نے '
          'منتخب نہیں کیں ان کے نوٹیفکیشن متن پڑھے بغیر نظرانداز کر دیے جاتے ہیں۔',
      '• آئی فون پر، وہ پیغامات جو آپ "پیغام پڑھیں" کے ذریعے ایپ میں پیسٹ کرتے ہیں۔',
      '• آپ کے فون پر انسٹال وہ ایپس جو لانچر سے کھلتی ہیں، صرف اس لیے کہ آپ نگرانی کے لیے ایپس '
          'منتخب کر سکیں۔ یہ فہرست نہ محفوظ کی جاتی ہے نہ کہیں بھیجی جاتی ہے۔',
      'ایپ کو آپ کے ایس ایم ایس ان باکس، کانٹیکٹس، کال لاگ، لوکیشن، کیمرہ، مائیکروفون یا فائلز تک '
          'رسائی کی اجازت نہیں ہے۔',
    ]),
    PolicySection('آپ کے فون پر محفوظ ہونے والی معلومات', [
      '• ہر لین دین کے لیے: رقم، رقم آئی یا گئی، پیغام میں لکھا دوسرے فریق کا نام، ذریعہ ایپ، تاریخ '
          'اور وقت، اور اگر "اصل پیغام کا متن محفوظ رکھیں" آن ہو تو اصل پیغام کا متن۔',
      '• آپ کی سیٹنگز: زبان، آواز، اعلان کے اوقات، منتخب ایپس اور اسی طرح کے انتخاب۔',
      'ون ٹائم پاس ورڈ (OTP)، PIN، پاس ورڈ، تصدیقی کوڈ اور سیکیورٹی الرٹس نظرانداز کیے جاتے ہیں اور '
          'کبھی محفوظ نہیں ہوتے۔',
      'یہ ڈیٹا ایپ کی نجی اسٹوریج میں رہتا ہے اور اینڈرائیڈ کلاؤڈ بیک اپ اور ایک ڈیوائس سے دوسری '
          'ڈیوائس میں منتقلی میں شامل نہیں ہوتا۔',
    ]),
    PolicySection('ڈیٹا کتنی دیر رکھا جاتا ہے اور اسے کیسے حذف کریں', [
      '• سیٹنگز ← "ہسٹری کتنی دیر رکھیں" میں منتخب مدت (30، 90 یا 365 دن) سے پرانے لین دین خودبخود '
          'حذف ہو جاتے ہیں۔',
      '• ہسٹری ← "ہسٹری صاف کریں" سے تمام لین دین ایک ساتھ حذف ہوتے ہیں، اور کسی ایک لین دین کو اس '
          'کی تفصیل والی اسکرین سے حذف کیا جا سکتا ہے۔',
      '• "اصل پیغام کا متن محفوظ رکھیں" بند کرنے سے محفوظ شدہ پیغامات کا متن حذف ہو جاتا ہے۔',
      '• ایپ اَن انسٹال کرنے سے اس کا تمام ڈیٹا حذف ہو جاتا ہے۔',
    ]),
    PolicySection('اشتہارات', [
      'ایپ Google AdMob (Google LLC) کے اشتہارات دکھاتی ہے۔ اشتہارات دکھانے اور ان کی پیمائش کے لیے '
          'AdMob ڈیوائس کی معلومات جیسے ایڈورٹائزنگ آئی ڈی، IP ایڈریس، ڈیوائس ماڈل، آپریٹنگ سسٹم اور '
          'اشتہارات کے ساتھ تعامل جمع اور پروسیس کر سکتا ہے، اور کوکیز یا اسی طرح کی ٹیکنالوجی استعمال '
          'کر سکتا ہے۔ آپ کے پیغامات اور لین دین کبھی AdMob یا کسی اور اشتہاری نیٹ ورک کو نہیں دیے جاتے۔',
      'جہاں قانون کا تقاضا ہو (مثلاً یورپی اقتصادی علاقہ اور برطانیہ)، ذاتی نوعیت کے اشتہارات سے پہلے '
          'ایپ آپ کی رضامندی لیتی ہے۔ آپ یہ انتخاب سیٹنگز ← "اشتہارات کی رازداری" میں بدل سکتے ہیں '
          '(جب یہ آپشن دکھائی دے)۔ آپ اپنے فون کی Google سیٹنگز میں ایڈورٹائزنگ آئی ڈی ری سیٹ یا حذف '
          'بھی کر سکتے ہیں، یا ذاتی نوعیت کے اشتہارات بند کر سکتے ہیں۔',
      'Google اپنی سروسز استعمال کرنے والی ایپس کا ڈیٹا کیسے استعمال کرتا ہے: $_adsPolicy',
      'Google کی رازداری کی پالیسی: $_googlePrivacy',
    ]),
    PolicySection('اجازتیں', [
      '• نوٹیفکیشن تک رسائی: آپ کی منتخب کردہ ایپس کے نوٹیفکیشن پڑھنے کے لیے۔ یہ آپ اینڈرائیڈ سیٹنگز '
          'میں دیتے ہیں اور کسی بھی وقت بند کر سکتے ہیں۔',
      '• انٹرنیٹ: صرف Google AdMob کے اشتہارات لوڈ کرنے کے لیے۔',
      '• فون شروع ہونے پر چلنا: فون ری اسٹارٹ ہونے کے بعد نوٹیفکیشن ریڈر کو دوبارہ جوڑنے کے لیے۔',
      '• فون کو سونے سے روکنا: تھوڑی دیر کے لیے، تاکہ اسکرین بند ہونے پر بھی اعلان مکمل ہو سکے۔',
    ]),
    PolicySection('ڈیٹا کی شیئرنگ اور فروخت', [
      'ہم آپ کی ذاتی معلومات فروخت، کرائے پر یا شیئر نہیں کرتے۔ آپ کے پیغامات اور لین دین ہم تک پہنچتے '
          'ہی نہیں، کیونکہ وہ آپ کے فون سے باہر نہیں جاتے۔ اوپر بیان کردہ Google AdMob کے علاوہ ایپ میں '
          'کوئی اینالیٹکس، ٹریکنگ یا تیسرے فریق کی ڈیٹا سروس نہیں ہے۔',
    ]),
    PolicySection('حفاظت', [
      'آپ کا ڈیٹا ایپ کی نجی اسٹوریج میں رہتا ہے جسے دوسری ایپس نہیں پڑھ سکتیں۔ فون گم ہونے کی صورت '
          'میں حفاظت کے لیے اپنے فون پر اسکرین لاک استعمال کریں۔',
    ]),
    PolicySection('بچے', [
      'یہ ایپ 13 سال سے کم عمر بچوں کے لیے نہیں ہے اور ہم جان بوجھ کر بچوں کی معلومات جمع نہیں کرتے۔',
    ]),
    PolicySection('اس پالیسی میں تبدیلیاں', [
      'ایپ میں تبدیلی کی صورت میں ہم یہ پالیسی اپ ڈیٹ کر سکتے ہیں۔ نیا ورژن نئی نافذ العمل تاریخ کے ساتھ '
          'ایپ میں اور پالیسی کے ویب ایڈریس پر دکھایا جائے گا۔',
    ]),
    PolicySection('رابطہ', [
      'رازداری سے متعلق سوالات یا درخواستیں: $_email',
    ]),
  ],
);
