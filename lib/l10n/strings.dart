import 'package:material_ui/material_ui.dart';

/// All text shown in the app, in English and Urdu.
///
/// Each string is written as `_t(english, urdu)`, side by side, so a missing
/// translation is easy to spot. The language comes from the app's locale,
/// which follows Settings → App language (asked on first launch).
/// Brand names, system menu names (e.g. "Allow restricted settings") and
/// numbers stay in Latin letters, as they appear on the phone.
class S {
  const S._(this.isUrdu);

  final bool isUrdu;

  static const english = S._(false);
  static const urdu = S._(true);

  /// Strings for [code] ('ur' or 'en').
  static S forCode(String code) => code == 'ur' ? urdu : english;

  static S of(BuildContext context) =>
      forCode(Localizations.maybeLocaleOf(context)?.languageCode ?? 'en');

  /// Locale for date formatting.
  String get locale => isUrdu ? 'ur' : 'en';

  String _t(String en, String ur) => isUrdu ? ur : en;

  // ---------------------------------------------------------------- common
  String get appName => _t('Voice Payment Alert', 'وائس پیمنٹ الرٹ');
  String get cancel => _t('Cancel', 'منسوخ');
  String get delete => _t('Delete', 'حذف کریں');
  String get ok => _t('OK', 'ٹھیک ہے');
  String get allow => _t('Allow', 'اجازت دیں');
  String get fix => _t('Fix', 'ٹھیک کریں');
  String get done => _t('Done', 'مکمل');
  String get granted => _t('Granted', 'اجازت دی گئی');
  String get on => _t('On', 'آن');
  String get off => _t('Off', 'بند');
  String get yes => _t('Yes', 'ہاں');
  String get no => _t('No', 'نہیں');
  String get unknown => _t('Unknown', 'نامعلوم');
  String get sms => _t('SMS', 'ایس ایم ایس');
  String get openSettings => _t('Open settings', 'سیٹنگز کھولیں');
  String get appInfo => _t('App info', 'ایپ کی معلومات');
  String get today => _t('Today', 'آج');
  String get yesterday => _t('Yesterday', 'کل');
  String languageName(bool urdu) =>
      urdu ? _t('Urdu', 'اردو') : _t('English', 'انگریزی');
  String get female => _t('Female · خاتون', 'خاتون');
  String get male => _t('Male · مرد', 'مرد');
  String get urduOption => _t('اردو Urdu', 'اردو');
  String get englishOption => _t('English', 'انگریزی English');

  // ------------------------------------------------------------ navigation
  String get navHome => _t('Home', 'ہوم');
  String get navHistory => _t('History', 'ہسٹری');
  String get navApps => _t('Applications', 'ایپس');
  String get navSettings => _t('Settings', 'سیٹنگز');

  // ------------------------------------------------------ language chooser
  String get changeLanguageLater => _t('You can change this later in Settings.',
      'آپ اسے بعد میں سیٹنگز میں تبدیل کر سکتے ہیں۔');

  // ------------------------------------------------------------ onboarding
  String get welcome =>
      _t('Welcome to Voice Payment Alert', 'وائس پیمنٹ الرٹ میں خوش آمدید');
  String get intro => _t(
      'Voice Payment Alert announces money you receive or send through JazzCash, '
          'Easypaisa and Pakistani banks, even when the app is closed or the phone is locked. '
          'Everything is processed on this phone and nothing is uploaded.',
      'وائس پیمنٹ الرٹ جاز کیش، ایزی پیسہ اور پاکستانی بینکوں کے ذریعے آنے اور جانے والی رقم کا '
          'اعلان کرتا ہے، چاہے ایپ بند ہو یا فون لاک ہو۔ سب کچھ اسی فون پر پروسیس ہوتا ہے اور '
          'کچھ بھی اپ لوڈ نہیں کیا جاتا۔');
  String get stepNotificationsTitle =>
      _t('Notification access (required)', 'نوٹیفکیشن تک رسائی (ضروری)');
  String get stepNotificationsBody => _t(
      'Lets the app read notifications from the wallet and bank apps you choose. '
          'To hear bank SMS, also add your messaging app (e.g. Messages) in Applications. '
          'Notifications from other apps are ignored without being read. '
          'If the switch is greyed out, open App info, tap the ⋮ menu and choose '
          '"Allow restricted settings", then try again. '
          'On Android 13 and later, keep "Notifications", "Silent" and "Conversations" '
          'switched on under Voice Payment Alert ("Real-time" is not needed).',
      'ایپ کو آپ کی منتخب کردہ والٹ اور بینک ایپس کے نوٹیفکیشن پڑھنے دیتا ہے۔ بینک کے ایس ایم ایس '
          'سننے کے لیے ایپس ٹیب میں اپنی میسجنگ ایپ (مثلاً Messages) بھی شامل کریں۔ دوسری ایپس کے '
          'نوٹیفکیشن پڑھے بغیر نظرانداز کر دیے جاتے ہیں۔ اگر سوئچ گرے (غیر فعال) ہو تو ایپ کی '
          'معلومات کھولیں، ⋮ مینو پر ٹیپ کریں اور "Allow restricted settings" منتخب کریں، پھر '
          'دوبارہ کوشش کریں۔ اینڈرائیڈ 13 اور اس کے بعد والے فونز پر وائس پیمنٹ الرٹ کے اندر '
          '"Notifications"، "Silent" اور "Conversations" آن رکھیں ("Real-time" کی ضرورت نہیں)۔');
  String get stepBatteryTitle => _t('Battery (recommended)', 'بیٹری (تجویز کردہ)');
  String get stepBatteryBody => _t(
      'Set Voice Payment Alert to "Unrestricted" or "Don\'t optimise" so the phone does '
          'not delay announcements. On Xiaomi, Oppo, Vivo, Huawei and some Samsung '
          'phones also allow "Auto-start" in App info.',
      'وائس پیمنٹ الرٹ کو "Unrestricted" یا "Don\'t optimise" پر سیٹ کریں تاکہ فون اعلانات میں '
          'تاخیر نہ کرے۔ Xiaomi، Oppo، Vivo، Huawei اور کچھ Samsung فونز پر ایپ کی معلومات میں '
          '"Auto-start" کی اجازت بھی دیں۔');
  String get stepHoursTitle =>
      _t('When should payments be spoken?', 'ادائیگیوں کا اعلان کب کیا جائے؟');
  String get stepHoursBody => _t(
      'For example only during shop hours. Outside the hours, payments are still '
          'saved in History, just not spoken. You can change this later in Settings.',
      'مثلاً صرف دکان کے اوقات میں۔ ان اوقات کے علاوہ ادائیگیاں ہسٹری میں محفوظ ہوتی رہیں گی، '
          'بس ان کا اعلان نہیں ہوگا۔ آپ اسے بعد میں سیٹنگز میں تبدیل کر سکتے ہیں۔');
  String get anyTime => _t('Any time', 'کسی بھی وقت');
  String get setHours => _t('Set hours', 'اوقات مقرر کریں');
  String fromTime(String time) => _t('From $time', 'شروع: $time');
  String untilTime(String time) => _t('Until $time', 'اختتام: $time');
  String get stepVoiceTitle => _t('Choose the voice', 'آواز منتخب کریں');
  String get stepVoiceBody => _t(
      'Pick the language and a female or male voice. Tap a voice to hear it. '
          'Make sure media volume is up.',
      'اعلان کی زبان اور خاتون یا مرد کی آواز منتخب کریں۔ سننے کے لیے آواز پر ٹیپ کریں۔ '
          'میڈیا والیوم اونچا رکھیں۔');
  String get playTest => _t('Play test', 'آزمائشی اعلان سنیں');
  String get continueLabel => _t('Continue', 'جاری رکھیں');
  String get skipForNow => _t('Skip for now', 'ابھی چھوڑ دیں');

  // ----------------------------------------------------------------- voice
  String voiceTitle({required bool urdu, required bool male}) => _t(
      '${languageName(urdu)} ${male ? 'male' : 'female'} voice',
      '${languageName(urdu)} میں ${male ? 'مرد' : 'خاتون'} کی آواز');
  String get automatic => _t('Automatic', 'خودکار');
  String get ttsUnavailable => _t(
      'Text-to-speech is not available. Install or enable a voice in system settings.',
      'ٹیکسٹ ٹو اسپیچ دستیاب نہیں۔ سسٹم سیٹنگز میں کوئی آواز انسٹال یا فعال کریں۔');
  String get preview => _t('Preview', 'سنیں');
  String get automaticRecommended =>
      _t('Automatic (recommended)', 'خودکار (تجویز کردہ)');
  String get automaticMaleHint => _t(
      'Uses a male voice if one is installed, otherwise a deeper version of the available voice',
      'مرد کی آواز انسٹال ہو تو وہی، ورنہ دستیاب آواز کو بھاری کر کے استعمال کیا جاتا ہے');
  String get automaticFemaleHint => _t('Uses a female voice if one is installed',
      'خاتون کی آواز انسٹال ہو تو وہی استعمال ہوتی ہے');
  String noVoicesFound(bool urdu) => _t(
      'No ${languageName(urdu)} voices found', 'کوئی ${languageName(urdu)} آواز نہیں ملی');
  String get installVoiceData => _t(
      'Install voice data in the text-to-speech settings.',
      'ٹیکسٹ ٹو اسپیچ سیٹنگز میں وائس ڈیٹا انسٹال کریں۔');
  String voiceNumber(int n, String gender) => _t('Voice $n · $gender', 'آواز $n · $gender');
  String genderLabel(String gender) => switch (gender) {
        'male' => _t('Male', 'مرد'),
        'female' => _t('Female', 'خاتون'),
        _ => _t('Unknown gender', 'نامعلوم'),
      };
  String get needsInternet => _t('needs internet', 'انٹرنیٹ درکار');
  String get worksOffline => _t('works offline', 'آف لائن کام کرتی ہے');
  String moreVoicesHint(bool urdu) => _t(
      'Many phones have only one ${urdu ? 'Urdu voice' : 'voice per language'}. More voices can be '
          'installed in Google Text-to-speech → Settings → Install voice data${urdu ? ' → Urdu' : ''}.',
      'زیادہ تر فونز میں ${urdu ? 'صرف ایک اردو آواز' : 'ہر زبان کی صرف ایک آواز'} ہوتی ہے۔ مزید آوازیں '
          'Google Text-to-speech → Settings → Install voice data${urdu ? ' → Urdu' : ''} میں انسٹال کی جا سکتی ہیں۔');
  String get openTtsSettings =>
      _t('Open text-to-speech settings', 'ٹیکسٹ ٹو اسپیچ سیٹنگز کھولیں');

  // ------------------------------------------------------------------ home
  String get refreshStatus => _t('Refresh status', 'اسٹیٹس تازہ کریں');
  String get readMessage => _t('Read a message', 'پیغام پڑھیں');
  String get statusPaused => _t('Paused. Messages are not read or announced.',
      'روکا ہوا ہے۔ پیغامات نہ پڑھے جاتے ہیں نہ ان کا اعلان ہوتا ہے۔');
  String get statusPasteToHear =>
      _t('Paste a message to hear it announced.', 'اعلان سننے کے لیے پیغام پیسٹ کریں۔');
  String get statusListening => _t(
      'Listening in the background, even when the app is closed.',
      'پس منظر میں سن رہا ہے، چاہے ایپ بند ہو۔');
  String get statusSilent => _t('Recording transactions silently (voice is off).',
      'لین دین خاموشی سے محفوظ ہو رہے ہیں (آواز بند ہے)۔');
  String get statusNeedsAccess =>
      _t('Needs notification access.', 'نوٹیفکیشن تک رسائی درکار ہے۔');
  String get appIsOn => _t('Voice Payment Alert is ON', 'وائس پیمنٹ الرٹ آن ہے');
  String get appIsOff => _t('Voice Payment Alert is OFF', 'وائس پیمنٹ الرٹ بند ہے');
  String get transactionsDetected => _t('Transactions detected', 'شناخت شدہ لین دین');
  String get latestTransaction => _t('Latest transaction', 'تازہ ترین لین دین');
  String get nothingYet => _t('Nothing yet', 'ابھی کچھ نہیں');
  String get newTransactionsAppear => _t(
      'New transactions will appear here and be announced.',
      'نئے لین دین یہاں دکھائی دیں گے اور ان کا اعلان ہوگا۔');
  String get status => _t('Status', 'اسٹیٹس');
  String get backgroundService => _t('Background service', 'بیک گراؤنڈ سروس');
  String get serviceNotRunning => _t('Not running: notification access is off.',
      'نہیں چل رہی: نوٹیفکیشن تک رسائی بند ہے۔');
  String get serviceConnected => _t(
      'Connected. Works when the app is closed or the screen is locked.',
      'منسلک ہے۔ ایپ بند یا اسکرین لاک ہونے پر بھی کام کرتی ہے۔');
  String get serviceDisconnected =>
      _t('Disconnected by the system.', 'سسٹم نے منقطع کر دیا۔');
  String get reconnect => _t('Reconnect', 'دوبارہ جوڑیں');
  String get announcementsOffInSettings => _t(
      'Announcements are turned off in Settings.', 'سیٹنگز میں اعلانات بند ہیں۔');
  String get noTtsEngine => _t('No text-to-speech engine available on this device.',
      'اس ڈیوائس پر کوئی ٹیکسٹ ٹو اسپیچ انجن دستیاب نہیں۔');
  String get mediaMuted => _t(
      'Media volume is muted, so you will not hear announcements.',
      'میڈیا والیوم بند ہے، اس لیے اعلانات سنائی نہیں دیں گے۔');
  String get urduVoiceMissing => _t('Urdu voice not installed; English will be used.',
      'اردو آواز انسٹال نہیں؛ انگریزی استعمال ہوگی۔');
  String announcingIn(bool urdu) =>
      _t('Announcing in ${languageName(urdu)}.', 'اعلان ${languageName(urdu)} میں ہو رہا ہے۔');
  String get notificationAccess => _t('Notification access', 'نوٹیفکیشن تک رسائی');
  String get notificationAccessNeeded => _t(
      'Required to read JazzCash, Easypaisa and bank app notifications.',
      'جاز کیش، ایزی پیسہ اور بینک ایپس کے نوٹیفکیشن پڑھنے کے لیے ضروری ہے۔');
  String get voiceAnnouncements => _t('Voice announcements', 'آواز میں اعلانات');
  String get batteryOptimisation => _t('Battery optimisation', 'بیٹری آپٹیمائزیشن');
  String get unrestricted => _t('Unrestricted', 'بلا پابندی');
  String get batteryRestricted => _t(
      'Restricted. Some phones may delay or stop announcements.',
      'پابندی ہے۔ کچھ فونز اعلانات میں تاخیر کر سکتے ہیں یا روک سکتے ہیں۔');
  String get monitoredSources => _t('Monitored sources', 'نگرانی والے ذرائع');
  String get noSources => _t('No sources selected. Choose apps in the Applications tab.',
      'کوئی ذریعہ منتخب نہیں۔ ایپس ٹیب میں ایپس منتخب کریں۔');
  String forceStopped(String when) => _t(
      'The app was force-stopped on $when. Android blocks all background detection after '
          'a force-stop until the app is opened again. Opening it now has resumed monitoring.',
      'ایپ کو $when کو زبردستی بند (force-stop) کیا گیا تھا۔ اس کے بعد اینڈرائیڈ ایپ دوبارہ '
          'کھلنے تک بیک گراؤنڈ میں ہر شناخت روک دیتا ہے۔ ایپ کھولنے سے نگرانی دوبارہ شروع ہو گئی ہے۔');
  String get iosInfo => _t(
      'iOS does not allow apps to read SMS or other apps\' notifications. '
          'Copy a transaction message and tap "Read a message" to save it and hear it announced.',
      'iOS ایپس کو ایس ایم ایس یا دوسری ایپس کے نوٹیفکیشن پڑھنے کی اجازت نہیں دیتا۔ لین دین کا '
          'پیغام کاپی کریں اور "پیغام پڑھیں" پر ٹیپ کریں تاکہ وہ محفوظ ہو اور اس کا اعلان سنائی دے۔');

  // --------------------------------------------------------------- history
  String get clearHistory => _t('Clear history', 'ہسٹری صاف کریں');
  String get clearHistoryQuestion => _t('Clear history?', 'ہسٹری صاف کریں؟');
  String get clearHistoryBody => _t(
      'All saved transactions will be permanently deleted from this device.',
      'تمام محفوظ لین دین اس ڈیوائس سے مستقل طور پر حذف ہو جائیں گے۔');
  String get clear => _t('Clear', 'صاف کریں');
  String get todaysTotal => _t("Today's total", 'آج کا حساب');
  String get net => _t('Net (received − sent)', 'خالص (موصول − بھیجی گئی)');
  String transactionsCount(int n) =>
      _t(n == 1 ? '1 transaction' : '$n transactions', '$n لین دین');
  String get thisMonth => _t('This month', 'اس مہینے');
  String get thisYear => _t('This year', 'اس سال');
  String get selectDates => _t('Select dates', 'تاریخیں منتخب کریں');
  String get allDates => _t('All dates', 'تمام تاریخیں');
  String get last7Days => _t('Last 7 days', 'پچھلے 7 دن');
  String get oneDay => _t('One day…', 'ایک دن…');
  String get dateRange => _t('Date range…', 'تاریخوں کی حد…');
  String get dateRangeHint =>
      _t('Choose the first and last day', 'پہلا اور آخری دن منتخب کریں');
  String get showAllDates => _t('Show all dates', 'تمام تاریخیں دکھائیں');
  String get noTransactionsInRange =>
      _t('No transactions in these dates', 'ان تاریخوں میں کوئی لین دین نہیں');
  String get filterAll => _t('All', 'سب');
  String get received => _t('Received', 'موصول');
  String get sent => _t('Sent', 'بھیجی گئی');
  String get transactionDeleted => _t('Transaction deleted', 'لین دین حذف کر دیا گیا');
  String get noTransactions => _t('No transactions yet', 'ابھی کوئی لین دین نہیں');

  // ---------------------------------------------------- transaction detail
  String get transaction => _t('Transaction', 'لین دین');
  String get channelNotification => _t('App notification', 'ایپ نوٹیفکیشن');
  String get channelManual => _t('Manual entry', 'دستی اندراج');
  String get sender => _t('Sender', 'بھیجنے والا');
  String get recipient => _t('Recipient', 'وصول کنندہ');
  String get dateAndTime => _t('Date and time', 'تاریخ اور وقت');
  String get source => _t('Source', 'ذریعہ');
  String get detectedVia => _t('Detected via', 'کیسے ملا');
  String get announced => _t('Announced', 'اعلان ہوا');
  String get matchedRule => _t('Matched rule', 'مطابق قاعدہ');
  String get originalMessage => _t('Original message', 'اصل پیغام');
  String get announceAgain => _t('Announce again', 'دوبارہ اعلان کریں');
  String get moneyReceived => _t('Money received', 'رقم موصول ہوئی');
  String get moneySent => _t('Money sent', 'رقم بھیجی گئی');
  String fromName(String name) => _t('From $name', '$name سے');
  String toName(String name) => _t('To $name', '$name کو');

  // ------------------------------------------------------------------ apps
  String get addApp => _t('Add app', 'ایپ شامل کریں');
  String get appNotifications => _t('App notifications', 'ایپ نوٹیفکیشنز');
  String get noAppsSelected => _t('No apps selected', 'کوئی ایپ منتخب نہیں');
  String get noAppsBody => _t(
      'JazzCash, Easypaisa and supported bank apps are added automatically when installed. '
          'Tap "Add app" for others.',
      'جاز کیش، ایزی پیسہ اور معاون بینک ایپس انسٹال ہونے پر خود بخود شامل ہو جاتی ہیں۔ دوسری '
          'ایپس کے لیے "ایپ شامل کریں" پر ٹیپ کریں۔');
  String get notInstalled => _t('not installed', 'انسٹال نہیں');
  String get remove => _t('Remove', 'ہٹائیں');
  String get searchApps => _t('Search apps', 'ایپس تلاش کریں');

  // ---------------------------------------------------------- manual entry
  String get resultSaved => _t('Transaction saved.', 'لین دین محفوظ ہو گیا۔');
  String get resultDuplicate => _t('Already recorded: duplicate ignored.',
      'پہلے سے محفوظ ہے: دہرا پیغام نظرانداز کیا گیا۔');
  String get resultDisabled => _t('Monitoring is turned off.', 'نگرانی بند ہے۔');
  String get resultSensitive => _t('Ignored: looks like an OTP, PIN or security message.',
      'نظرانداز: یہ OTP، PIN یا سیکیورٹی پیغام لگتا ہے۔');
  String get resultEmpty => _t('Please enter a message.', 'براہِ کرم پیغام درج کریں۔');
  String get resultNoAmount => _t('No amount found, so nothing was announced.',
      'کوئی رقم نہیں ملی، اس لیے اعلان نہیں کیا گیا۔');
  String get resultInvalidAmount => _t('The amount is not valid.', 'رقم درست نہیں۔');
  String get resultNotTransaction => _t('This does not look like a transaction message.',
      'یہ لین دین کا پیغام نہیں لگتا۔');
  String resultError(String? reason) => _t(
      'Something went wrong: ${reason ?? 'unknown error'}',
      'کچھ غلط ہو گیا: ${reason ?? 'نامعلوم خرابی'}');
  String get pasteMessageHint => _t(
      'Paste a bank or wallet message. It is processed on this device only.',
      'بینک یا والٹ کا پیغام پیسٹ کریں۔ یہ صرف اسی ڈیوائس پر پروسیس ہوتا ہے۔');
  String get paste => _t('Paste', 'پیسٹ');
  String get detectAndAnnounce => _t('Detect and announce', 'شناخت کریں اور اعلان کریں');

  // -------------------------------------------------------------- settings
  String get appLanguage => _t('App language', 'ایپ کی زبان');
  String get announcements => _t('Announcements', 'اعلانات');
  String get couldNotSave => _t(
      "Couldn't save the setting on this phone. It applies until the app is closed.",
      'یہ سیٹنگ اس فون پر محفوظ نہیں ہو سکی۔ ایپ بند ہونے تک لاگو رہے گی۔');
  String get dailySummary => _t('Daily summary', 'روزانہ خلاصہ');
  String get dailySummarySwitch =>
      _t('Summary notification every night', 'ہر رات خلاصے کا نوٹیفکیشن');
  String get dailySummaryHint => _t(
      "A notification after midnight with yesterday's received, sent and net amounts",
      'آدھی رات کے بعد ایک نوٹیفکیشن جس میں کل کی موصول، بھیجی گئی اور خالص رقم ہو');
  String get testNotification =>
      _t('Send test notification (debug)', 'ٹیسٹ نوٹیفکیشن بھیجیں (ڈیبگ)');
  String get testNotificationSent =>
      _t('Test notification sent', 'ٹیسٹ نوٹیفکیشن بھیج دیا گیا');
  String get notificationsBlocked =>
      _t('Notifications are turned off for this app', 'اس ایپ کے نوٹیفکیشن بند ہیں');
  String get automaticAnnouncements => _t('Automatic announcements', 'خودکار اعلانات');
  String get speakEachTransaction =>
      _t('Speak each new transaction aloud', 'ہر نئے لین دین کا بلند آواز میں اعلان');
  String get announceReceived => _t('Announce money received', 'موصول رقم کا اعلان');
  String get announceSent => _t('Announce money sent', 'بھیجی گئی رقم کا اعلان');
  String get announceOnlyDuringHours =>
      _t('Announce only during set hours', 'صرف مقررہ اوقات میں اعلان');
  String hoursSummary(String range, bool speakingNow) => _t(
      '$range. Outside these hours payments are saved silently. '
          '${speakingNow ? 'Now: speaking.' : 'Now: silent.'}',
      '$range۔ ان اوقات کے علاوہ ادائیگیاں خاموشی سے محفوظ ہوں گی۔ '
          '${speakingNow ? 'ابھی: اعلان ہو رہا ہے۔' : 'ابھی: خاموش۔'}');
  String get speakAnyTime => _t('Speak at any time of day', 'دن کے کسی بھی وقت اعلان');
  String get from => _t('From', 'شروع');
  String get until => _t('Until', 'اختتام');
  String get announcementLanguage => _t('Announcement language', 'اعلان کی زبان');
  String get voice => _t('Voice', 'آواز');
  String get speechSpeed => _t('Speech speed', 'بولنے کی رفتار');
  String get announcementVolume => _t('Announcement volume', 'اعلان کا والیوم');
  String get testVoice => _t('Test voice', 'آواز آزمائیں');
  String get detection => _t('Detection', 'شناخت');
  String get duplicateDetection => _t('Duplicate detection', 'دہرے پیغامات کی شناخت');
  String get duplicateDetectionSubtitle => _t(
      'Announce once when the same transaction arrives from two apps (e.g. bank SMS and bank app)',
      'ایک ہی لین دین دو ایپس سے آئے (مثلاً بینک کا ایس ایم ایس اور بینک ایپ) تو ایک ہی بار اعلان ہو');
  String get duplicateWindow => _t('Duplicate window', 'دہرے پیغام کا وقفہ');
  String minutes(int m) => _t('$m min', '$m منٹ');
  String get privacyPolicy => _t('Privacy policy', 'رازداری کی پالیسی');
  String get privacyPolicySubtitle => _t('What the app reads, stores and shares',
      'ایپ کیا پڑھتی، محفوظ کرتی اور شیئر کرتی ہے');
  String get agreePrivacyPrefix => _t('By continuing you agree to the ', 'جاری رکھ کر آپ ');
  String get agreePrivacySuffix => _t('.', ' سے متفق ہوتے ہیں۔');
  String get privacyAndData => _t('Privacy and data', 'رازداری اور ڈیٹا');
  String get messagesStayOnPhone =>
      _t('Your messages stay on this phone', 'آپ کے پیغامات اسی فون پر رہتے ہیں');
  String get privacyDetails => _t(
      'Messages and transactions are processed and stored only on this device and are never uploaded, '
          'not even to the ad network. '
          'OTPs, PINs, passwords, verification codes and security alerts are ignored and never saved.\n'
          'Ads come from Google AdMob, which uses the internet and your device\'s advertising ID.',
      'پیغامات اور لین دین صرف اسی ڈیوائس پر پروسیس اور محفوظ ہوتے ہیں اور کبھی اپ لوڈ نہیں ہوتے، '
          'اشتہاری نیٹ ورک کو بھی نہیں۔ OTP، PIN، پاس ورڈ، تصدیقی کوڈ اور سیکیورٹی الرٹس نظرانداز کیے '
          'جاتے ہیں اور کبھی محفوظ نہیں ہوتے۔\n'
          'اشتہارات Google AdMob سے آتے ہیں، جو انٹرنیٹ اور آپ کی ڈیوائس کی ایڈورٹائزنگ آئی ڈی استعمال کرتا ہے۔');
  String get keepOriginalText => _t('Keep original message text', 'اصل پیغام کا متن محفوظ رکھیں');
  String get keepOriginalTextSubtitle => _t('Turn off to store only the extracted details',
      'بند کریں تو صرف نکالی گئی تفصیلات محفوظ ہوں گی');
  String get keepHistoryFor => _t('Keep history for', 'ہسٹری کتنی دیر رکھیں');
  String get forever => _t('Forever', 'ہمیشہ');
  String days(int n) => _t('$n days', '$n دن');
  String get oneYear => _t('1 year', '1 سال');
  String get deleteAllTransactions => _t('Delete all transactions', 'تمام لین دین حذف کریں');
  String get deleteAllQuestion => _t('Delete all transactions?', 'تمام لین دین حذف کریں؟');
  String get cannotBeUndone => _t('This cannot be undone.', 'یہ عمل واپس نہیں ہو سکتا۔');
  String get appearance => _t('Appearance', 'ظاہری شکل');
  String get theme => _t('Theme', 'تھیم');
  String get themeSystem => _t('System', 'سسٹم');
  String get themeLight => _t('Light', 'لائٹ');
  String get themeDark => _t('Dark', 'ڈارک');
  String get background => _t('Background', 'بیک گراؤنڈ');
  String get permissionSetup => _t('Permission setup', 'اجازتوں کا سیٹ اپ');
  String get permissionSetupSubtitle => _t('Review notification and battery settings',
      'نوٹیفکیشن اور بیٹری سیٹنگز کا جائزہ لیں');
  String get appInfoSubtitle => _t(
      'Auto-start, background and "restricted settings" options on some phones',
      'کچھ فونز پر آٹو اسٹارٹ، بیک گراؤنڈ اور "restricted settings" کے آپشنز');

  // ------------------------------------------------------------------- ads
  String get ads => _t('Ads', 'اشتہارات');
  String get watchVideoRemoveAds => _t('Watch a video, remove ads for 24 hours',
      'ویڈیو دیکھیں، 24 گھنٹے کے لیے اشتہارات ختم کریں');
  String adFreeUntil(String when) => _t(
      'Ad-free until $when. Watch again to add 24 hours.',
      '$when تک اشتہارات نہیں۔ مزید 24 گھنٹوں کے لیے دوبارہ دیکھیں۔');
  String get shortVideoAd => _t('A short video ad. Thank you for supporting Voice Payment Alert!',
      'ایک مختصر ویڈیو اشتہار۔ وائس پیمنٹ الرٹ کا ساتھ دینے کا شکریہ!');
  String get loadingVideo => _t('Loading a video…', 'ویڈیو لوڈ ہو رہی ہے…');
  String thanksNoAdsUntil(String when) =>
      _t('Thank you! No ads until $when.', 'شکریہ! $when تک کوئی اشتہار نہیں۔');
  String get watchToEnd => _t('Watch the video to the end to remove ads.',
      'اشتہارات ختم کرنے کے لیے ویڈیو آخر تک دیکھیں۔');
  String get adPrivacyChoices => _t('Ad privacy choices', 'اشتہارات کی رازداری');
  String get adPrivacySubtitle => _t('Change your consent for personalised ads',
      'ذاتی نوعیت کے اشتہارات کے لیے اپنی رضامندی تبدیل کریں');
}
