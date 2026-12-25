# Voice Payment Alert

Voice Payment Alert is mobile app. It reads payment notifications from the wallet, bank and messaging apps you choose and announces the transactions aloud

Voice Payment Alert listens for transaction messages from JazzCash, Easypaisa and Pakistani bank apps, and bank SMS shown by your messaging app. It pulls out the amount, the direction (received or sent) and the other party's name, stores the transaction on the device, and reads it aloud:

> "You have received five thousand rupees from Ahmed Khan."
> "آپ کو Ahmed Khan کی طرف سے پانچ ہزار روپے موصول ہوئے ہیں۔"

On Android it keeps working when the app is minimised, swiped away from recent apps, or the screen is locked, and it resumes after a reboot. iOS doesn't let apps read SMS or other apps' notifications, so on iOS you paste a message into the app.

| Home | History | Settings | Onboarding |
|---|---|---|---|
| ![](docs/screenshots/1_home.png) | ![](docs/screenshots/2_history.png) | ![](docs/screenshots/4_settings.png) | ![](docs/screenshots/5_onboarding.png) |

(The screenshots come from the widget-test renderer. Urdu text and a few symbols show as boxes because that renderer has no Urdu font. They display correctly on a phone.)

---

## 1. Setup and installation

### Requirements

| Tool | Version |
|---|---|
| Flutter | 3.50 stable or newer (Dart 3.14). Material comes from `package:material_ui`. |
| Android Studio / Android SDK | SDK 36, build-tools, platform-tools |
| JDK | 17 or newer |
| Xcode (iOS only) | Current stable, macOS |

### Build and run (Android)

```bash
cd money_reader
flutter pub get
flutter run            # debug build on a connected phone
```

```bash
flutter build apk --release
```

The generated Drift code (`lib/data/app_database.g.dart`) is already in the project. If you change the tables, regenerate it:

```bash
dart run build_runner build
```

Then update `assets/config/schema.sql` to match (see §4.4).

### First launch on the phone

1. Open the app. The setup screen walks through each permission.
2. **Notification access (required):** tap *Open settings* and switch on *Voice Payment Alert transaction announcer*.
   On Android 13 and later, apps installed outside Google Play (for example a sideloaded APK) may show this switch greyed out. Go to *App info → ⋮ → Allow restricted settings* and try again.
3. **Battery (recommended):** set the app to *Unrestricted* / *Don't optimise*. On Xiaomi, Oppo, Vivo, Realme, Huawei and some Samsung phones, also turn on *Auto-start* or *Allow background activity* in App info. Those vendors' task killers are the most common reason a listener stops.
4. Pick announcement hours and a voice, then tap *Test voice*. Announcements play at **media volume**, so check that it isn't muted. The dashboard warns you if it is.
6. On the *Applications* tab, check which apps are monitored. Supported wallet and bank apps are added automatically when they're installed, and *Add app* lets you add any other app.

### Run on iOS

```bash
cd ios && pod install && cd ..   # only if your setup uses CocoaPods; Swift Package Manager needs nothing
flutter run -d <iphone>
```

---

### One Flutter engine per process

`MainActivity` creates its Flutter engine once (`FlutterEngineCache`) and reuses it for every launch, instead of letting each launch create a new engine. The notification listener keeps the process running after the app is closed, and on some phones (seen on an Oppo/Realme device) a second engine started in that surviving process never drew its first frame: the app stayed on the launch screen. With one shared engine, reopening is instant and shows the UI as it was left. The engine is created on the first launch, never by the background service alone.

### App name, icon and splash

* **Name:** "Voice Payment Alert" (Android `android:label`, iOS `CFBundleDisplayName`, in-app texts).
* **Package ID:** `com.xhbtech.paymentalerts` (Android `applicationId` and `namespace` in `android/app/build.gradle.kts`, Kotlin package `com.xhbtech.paymentalerts`, iOS bundle ID in `ios/Runner.xcodeproj`). Don't change it after the first Play Store release: Android and Play treat a new ID as a different app. Internal names (the Dart package `money_reader`, channel names, the database file) are not visible to users and stay as they are.
* **Icon:** generated from the 1024×1024 artwork. Android uses an adaptive icon (`mipmap-anydpi-v26`: the full picture in the safe zone on a blurred copy of itself, so it looks right in circle, squircle and rounded masks) plus classic PNGs for older phones; iOS uses `AppIcon.appiconset` (no transparency, as Apple requires).
* **Splash:** the phone's launch screen shows the icon on the brand colour `#072E3E` (Android 12+ always shows the system splash with the app icon). Then the app shows the full splash picture `assets/branding/splash.jpg` (cover-fit, at least 1.5 s) while it loads, followed by the app. iOS shows the splash picture from the first moment (`LaunchScreen.storyboard`).

## 2. Tests

```bash
flutter test                                   # Dart: parser, formatter, Urdu names, duplicates, DB, ads, widgets (124 tests)
```

```bash
cd android && ./gradlew :app:testDebugUnitTest # Kotlin JVM tests: parser, formatter, Urdu names, voice selection, duplicates
```

Both test suites read the **same fixtures**, so the Kotlin parser (which runs in the background on Android) and the Dart parser (iOS and manual entry) can't drift apart:

* `test/fixtures/parser_samples.json`: 35 messages (JazzCash, Easypaisa, bank IBFT, Raast, Meezan, NayaPay, lakh-style grouping, paisa, honorifics, sentence ends) plus negative cases: OTP, verification code, PIN change, login alert, failed transfer, cashback promo, balance enquiry, chat message, zero amount, no amount. It also includes the SMS-sender checks.
* `test/fixtures/announcement_samples.json`: English and Urdu number words (thousand/lakh/crore, plus spoken forms such as ڈھائی ہزار), full sentences, and name transliteration.
* `test/data/schema_parity_test.dart`: checks that the native `schema.sql` produces exactly the tables Drift expects.
* `test/widgets/app_smoke_test.dart`: renders every tab in Android and iOS mode, opens a transaction, and renders onboarding.

> **Phase 8 (real-world samples).** The wallet and bank texts in the fixtures follow typical formats but were written for testing. Before release, collect real notifications and SMS from JazzCash, Easypaisa and the target banks (with the personal details redacted) and add them to `parser_samples.json`. When a sample fails, add or adjust a rule in `parsing_rules.json` (see §4.2). No code changes are needed.

---

## 3. Architecture

```
App notification (wallet, bank or SMS app)
        ──► NotificationReaderService ──► TransactionProcessor (single thread)
                                                   │
                                                   ├─ settings + monitored apps (SQLite)
                                                   ├─ TransactionParser (rules JSON)  ── validation
                                                   ├─ DuplicateDetector (recent rows)
                                                   ├─ TransactionRepository.insert ──► money_reader.db ◄── Drift (Flutter UI)
                                                   ├─ EventStream ──► Flutter UI (only if open)
                                                   └─ SpeechService (TTS queue) ──► voice
```

The whole pipeline is native Kotlin and **never needs the Flutter engine**. The Flutter UI only displays the shared database and edits settings.

### Project layout

```
assets/config/
  parsing_rules.json      shared parsing rules (Kotlin + Dart)
  known_apps.json         default wallet/bank apps (package names)
  urdu_names.json         Urdu spellings of names for Urdu announcements
  schema.sql              native copy of the Drift schema
lib/
  app/                    AppController (wiring), AppScope, theme
  ads/                    AdMob: AdPolicy (when ads show), AdsController, GoogleAdsBackend, AdConfig (IDs)
  data/                   Drift database, settings keys, repositories
  parsing/                Dart parser (mirror of the Kotlin one)
  processing/             duplicate detector, hashing, iOS/manual pipeline
  speech/                 number words (EN/UR), announcement sentences
  platform/               typed MethodChannel / EventChannel bridge
  features/               home, history, apps, settings, onboarding screens
android/app/src/main/kotlin/com/xhbtech/paymentalerts/
  service/NotificationReaderService.kt   NotificationListenerService
  service/ListenerState.kt               access check, connection state, rebind
  service/NotificationText.kt            text extraction (BigText/Inbox/Messaging)
  receiver/BootReceiver.kt               rebind after boot / app update
  parser/TransactionParser.kt            rules engine (pure Kotlin)
  parser/ParsingConfig.kt, NameSanitizer.kt, AmountUtils.kt
  speech/SpeechService.kt                TextToSpeech queue, audio focus, wake lock
  speech/AnnouncementFormatter.kt, NumberWords.kt, UrduTransliterator.kt
  speech/VoiceSelector.kt                male/female voice choice + pitch fallback
  pipeline/TransactionProcessor.kt       the pipeline above
  pipeline/DuplicateDetector.kt          duplicate rules + SHA-256 text hash
  data/TransactionRepository.kt          native reads/writes of the shared DB
  data/MoneyReaderDatabase.kt, NativeSettings.kt
  bridge/NativeBridge.kt, EventStream.kt  Flutter channels
  MainActivity.kt
ios/Runner/AppDelegate.swift             iOS channel: status + AVSpeechSynthesizer
```

The specification named `SpeechService.kt` and `TransactionRepository.kt`. `SpeechService` is a process-wide object rather than an Android `Service`, because the bound notification listener already keeps the process alive, so there's no need for a separate, permanently running service.

---

## 4. Design decisions

### 4.1 Background reliability (Android 12–16)

| Situation | Behaviour |
|---|---|
| App minimised, swiped from recents, screen locked | The **system** keeps `NotificationReaderService` bound while notification access is granted. The process stays alive and notifications are delivered. No foreground service or persistent notification is needed. |
| Bank SMS | Read from the messaging app's notification (Google Messages, Samsung Messages, …), which is monitored by default when installed. The app has no SMS permission. |
| Listener disconnected by the system | `onListenerDisconnected` calls `requestRebind()`. The dashboard shows *Disconnected* with a *Reconnect* button, which retries with a component toggle. |
| Reboot / app update | The system rebinds enabled listeners itself. `BootReceiver` (`BOOT_COMPLETED`, `MY_PACKAGE_REPLACED`) also requests a rebind as a safety net. Detection starts after the first unlock, because the database lives in credential-encrypted storage. |
| **Force-stop** | Android blocks every receiver and the listener until the user opens the app again. No app can work around this. On Android 11+ the dashboard reads `ApplicationExitInfo` and explains what happened, and opening the app requests a rebind. |
| Battery optimisation / OEM killers | The dashboard shows the status and links to the battery settings list. It deliberately doesn't use `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`, because Google Play restricts that permission. |
| Screen off while speaking | A partial wake lock (with a time limit) is held only while the queue is speaking. Audio focus is taken as `GAIN_TRANSIENT_MAY_DUCK`, so music is lowered rather than stopped. |
| WorkManager | Not used. Nothing here is a deferrable job: real-time delivery comes from the listener and receiver, and the history retention clean-up is a cheap `DELETE` after each insert. |

### 4.1a Which notifications are read

The listener receives every notification an app *posts*, however Android shows it: lock screen, heads-up pop-up, status bar, notification drawer, silent or minimised, during Do Not Disturb, and with "hide sensitive content" on the lock screen (the listener gets the full content, not the lock-screen version). `NotificationText` reads every common style:

* **MessagingStyle** (Google Messages, Samsung Messages, chat-style bank apps): every message, using each message's own time; messages older than 30 minutes are skipped, so a long conversation doesn't replay history.
* **InboxStyle** ("3 new messages"): every line; only lines not seen before for that notification are processed.
* **BigTextStyle / plain**: title + full text. Fallbacks: big title, ticker text.
* **Updated notifications** (same notification, new text, e.g. "Processing…" → "Rs 500 received"): the new text is processed.

Skipped on purpose: group *summary* notifications (their individual notifications are read instead, so nothing is announced twice) and ongoing notifications ("JazzCash is running").

**Missed while disconnected.** When the listener (re)connects (after a reboot, an app update or a force-stop followed by opening the app), notifications from the last 15 minutes still in the drawer are processed. Ones already handled are rejected as duplicates.

**Cannot be read:** notifications from an app whose notifications the user has turned *off* in system settings (Android never posts them), apps in a work profile, apps whose notifications contain no text at all (custom picture-only layouts), and, from Android 15, notifications that Android itself hides from listeners because it detects a one-time code in them (normal transaction alerts are unaffected).

### 4.2 Parsing rules (`assets/config/parsing_rules.json`)

Rules are data, not code. Each rule has an `id`, `sources` (`*`, `sms`, `notification`, `manual` or a package name), a `type`, a `priority` and a regex that uses the macros `{CUR}`, `{AMOUNT}` and `{NAME}`. To add a format specific to one bank:

```json
{
  "id": "hbl_raast_in",
  "sources": ["com.hbl.android.hblmobilebanking", "sms"],
  "type": "received",
  "priority": 250,
  "pattern": "Raast\\s+credit\\s+of\\s+{CUR}\\s*{AMOUNT}\\s+from\\s+{NAME}"
}
```

Then add a sample to `test/fixtures/parser_samples.json` and run both test suites. Regex rules that hold on both platforms: use named groups, at most one `amount` and one `name` group per pattern (Java rejects repeats, and the Dart loader enforces the same limit), no inline flags.

How a message is handled:

* **Normalise:** collapse whitespace, including non-breaking spaces.
* **Ignore sensitive messages:** anything matching `ignorePatterns` (OTP, verification code, PIN, password, login, security alert, "do not share", failed/declined/reversed) is dropped before any extraction and is never stored.
* **Rules:** tried by priority. The first rule whose match yields a valid amount (greater than 0 and no more than `maxAmount`) wins.
* **Names:** the name is trimmed at stop words ("on", "via", "your", "TID"…) and at sentence ends, ALL-CAPS names are title-cased so TTS doesn't spell them out, and the name is validated. If nothing plausible remains, the sender is **Unknown**. Names are never guessed.
* **Fallback:** a direction keyword plus a currency amount that isn't a balance, fee or limit gives a transaction with an unknown counterparty, for example *"Your account has been credited with Rs. 10,000."*
* **Personal senders:** SMS from personal mobile numbers (`smsIgnoreSenderPattern`) are ignored. Banks and wallets send from short codes or names, and fake "you have received Rs…" scam SMS usually come from ordinary 03xx numbers. Announcing those would help the scammer.

### 4.3 Duplicate detection

1. **Same text within 24 h:** always a duplicate. This covers re-posted notifications and repeated broadcasts.
2. **Same direction, same amount, compatible name, from a different source** (for example an SMS and the JazzCash app) within the configurable window (default 5 min): a duplicate when *Duplicate detection* is on.

Two identical transfers reported by the *same* app are both kept, because a wallet reports each real transfer once. All processing runs on a single thread, so an SMS and a notification that arrive at the same moment can't both pass the check.

### 4.3a App language (Urdu / English)

The very first screen on first launch asks *اپنی زبان منتخب کریں / Choose your language*. Choosing **اردو** shows every screen in Urdu, right to left, including Flutter's own dialogs (time picker, etc.), and sets announcements to Urdu; choosing **English** does the same in English. Settings → *App language* switches it at any time. The screen language and the announcement language are separate settings (`app_language` and `language`), so the app can be in English while announcing in Urdu, or the other way round. Users who finished onboarding before this version are not asked again.

All texts are in `lib/l10n/strings.dart`, written as `_t('English', 'اردو')` side by side; add new texts there. Dates use Urdu month and day names; digits stay 0–9, as on bank messages. Brand names and phone menu names (e.g. "Allow restricted settings") stay in Latin letters. The startup error screen, shown only if the app fails to load before settings are read, stays in English.

### 4.3b Announcement hours

Settings → *Announce only during set hours* (off by default; 9:00 AM – 10:00 PM when switched on). Outside the hours, SMS and notification transactions are still detected and saved in History, just not spoken; the background pipeline checks the hours at the moment a transaction arrives (`AnnouncementHours`, Kotlin and Dart). Overnight ranges work (e.g. 10:00 PM – 6:00 AM), and the same start and end time means all day. A message read in by hand (*Read a message*) and the test voice are always spoken.

On first launch, onboarding step 4 (*When should payments be spoken?*) asks the user to choose *Any time* or *Set hours* (with editable From/Until times). The choice can be changed later in Settings. Step 5 (*Choose the voice*) picks Urdu or English and a female or male voice (each previews when tapped), optionally a specific installed voice, and plays a test. Urdu and female are preselected.

### 4.3a Announcement queue

Announcements are spoken **strictly one at a time, in arrival order**. If several SMS messages or notifications arrive at the same moment, the first one is spoken to the end, then after a 0.6 s pause the second, and so on. Nothing is interrupted or skipped.

* Android: `SpeechService` gives the TTS engine one announcement at a time (`AnnouncementQueue`) and starts the next only when the engine reports the end. Voice, pitch and rate are engine-wide settings, so handing over several at once would let a later announcement change the voice of one still playing. If the engine never reports an end, a safety timeout (at least 20 s, longer for long text) moves on to the next.
* The background pipeline also processes messages one by one in the order they arrive, so the speaking order matches the order transactions came in. Duplicates (the same payment as both SMS and app notification) are still announced only once.
* iOS: `AVSpeechSynthesizer` already plays queued utterances one after another, with the same pause.

### 4.4 One database, two writers, one SQLite library

The Kotlin pipeline writes to `money_reader.db` through `android.database.sqlite`. Flutter reads it through **Drift with the `drift_sqflite` executor**, which also uses the Android framework SQLite library. This matters: loading two *different* SQLite builds into one process (for example `sqlite3_flutter_libs` plus the framework one) and opening the same file can corrupt it, because POSIX locks are per process. Both sides use WAL mode, and the framework's busy timeout handles overlapping writes.

Both connections must be **opened** in WAL mode. sqflite only does that with the `com.tekartik.sqflite.wal_enabled` meta-data in `AndroidManifest.xml`. Without it, when the background service already has the file open (usually the case after the first launch), Android tries to switch the file out of WAL while opening the UI's connection, the file is locked, and the UI can't open its database. Don't remove that meta-data, and don't run `PRAGMA journal_mode` on Android.

Startup never blocks the first frame: `main()` shows a splash at once, loads `AppController` with a 20-second limit, and shows an error with **Retry** if loading fails. Optional native calls during startup (status, installed apps, listener rebind) are skipped after 5 seconds rather than holding up the app.

Drift owns migrations (`user_version`). If the background pipeline runs before the UI ever has, it creates the tables from `assets/config/schema.sql` using `IF NOT EXISTS` and doesn't touch `user_version`. `schema_parity_test.dart` fails if the two schemas diverge. When you change the schema, bump `DbSchema.version`, add a Drift migration, and update `schema.sql`.

Settings and the monitored-app list live in the same database (`app_settings`, `monitored_apps`), so the background pipeline always uses the user's current choices.

---

### 4.5 Natural Urdu and male/female voices

**Urdu sentences** are written the way people speak, not as a word-for-word translation:

| Transaction | Announcement |
|---|---|
| Received Rs 2,500 from MUHAMMAD ALI | محمد علی نے آپ کو ڈھائی ہزار روپے بھیجے ہیں۔ |
| Received Rs 1,50,000 from Raza Traders | رضا ٹریڈرز نے آپ کو ڈیڑھ لاکھ روپے بھیجے ہیں۔ |
| Sent Rs 1,200, no name | آپ نے بارہ سو روپے بھیجے ہیں۔ |
| Received Rs 10,000, no name | آپ کو دس ہزار روپے موصول ہوئے ہیں۔ |

* **Names in Urdu script.** Urdu voices read Latin letters badly and often switch to an English voice mid-sentence. Names are converted using `assets/config/urdu_names.json` (about 450 common Pakistani names, surnames, titles and business words), with phonetic rules for anything not listed. Add an entry to that file to fix how a name is spoken. Abbreviations such as "M." or "HBL" are spelled letter by letter (ایم, ایچ بی ایل).
* **Spoken amounts.** Halves use ڈیڑھ / ڈھائی / ساڑھے (ڈھائی ہزار, ساڑھے تین لاکھ), 1,100–1,900 are said in hundreds (بارہ سو), and 100 is سو. Amounts that don't fit these patterns are spelled in full.

**Voice gender** (Settings → Voice: Female · خاتون / Male · مرد; switching plays a preview):

1. If you picked a specific voice for that language and gender (Settings → *… voice*), it is used.
2. Otherwise the app looks for an installed voice of that gender. Android has no official gender field, so gender is detected from the engine's voice features, the voice name, or known Google voice codes.
3. If the phone has no voice of that gender (common for Urdu, where there is often a single voice), the available voice is pitched down for Male (0.75) or up for Female (1.25).

The voice picker lists the installed voices with their detected gender, whether they work offline, and a preview button. It also links to the system text-to-speech settings, where more voices can be installed (Google Text-to-speech → Settings → Install voice data → Urdu). On iOS, voices report their gender directly.

### 4.6 Ads (Google AdMob)

Ads come from AdMob through the official `google_mobile_ads` plugin (code in `lib/ads/`). The rules are in `AdPolicy` and covered by tests:

| Where | Format | Rule |
|---|---|---|
| Bottom of Home, History, Applications | Anchored adaptive banner | Always, with a gap above the navigation bar (against accidental taps). Hidden on Settings and onboarding. |
| Closing a transaction's details, closing *Read a message* (iOS) | Full-screen (video) interstitial | At most once every **3 minutes** and **6 times a day**, none in the **first 24 hours** after install, never while an announcement is speaking or queued. |
| Settings → *Watch a video, remove ads for 24 hours* | Rewarded video | Only when the user taps it. Removes banners and full-screen ads for 24 hours; watching again adds 24 hours. |

**Testing the video ads.** Debug and profile builds (`flutter run`) use Google's test ads and relaxed rules (`AdPolicy.testing`): no 24-hour wait and 30 seconds between full-screen ads, so you see one the first time you close a transaction's details (or, on iOS, the *Read a message* sheet). Release builds use the normal rules above. The rewarded video is always in Settings → *Watch a video, remove ads for 24 hours*. Ads need an internet connection; if Google's consent form was declined in a region that requires consent, no ads are shown.

No app-open ads: people open the app to check that it works, and an ad there is the fastest way to get uninstalled. Ads only appear while the app is on screen; background announcements never trigger an ad.

**Consent.** Google's User Messaging Platform form is shown on the home screen where the law requires it (EEA, UK, Switzerland). Without consent, no ads are requested. Settings → *Ad privacy choices* lets the user change it.

**Setting up your own AdMob account**

1. Create an AdMob account, add the app (Android and, if needed, iOS), and create three ad units per platform: *Banner*, *Interstitial* (allow video), *Rewarded*.
2. App IDs: put the Android one in `android/gradle.properties` (`admobAppId=ca-app-pub-…~…`) and the iOS one in `ios/Runner/Info.plist` (`GADApplicationIdentifier`). For iOS, also paste Google's full `SKAdNetworkItems` list into `Info.plist`.
3. Ad unit IDs: put them in `lib/ads/ad_config.dart`. Debug builds always use Google's test ads; release builds use your IDs (or test ads while an ID is empty).
4. Never tap your own real ads. Test with a debug build, or register your phone as a test device in the AdMob console.
5. Publish an `app-ads.txt` on your developer website, as AdMob instructs.
6. Google Play Console:
   * *Contains ads*: **Yes**.
   * *Data safety*: declare **Device or other IDs** (advertising ID), **App interactions** and **diagnostics**, collected and shared by the AdMob SDK for advertising and analytics. Messages and financial info are **not** collected or shared.
   * *Advertising ID* declaration: **Yes**, used for advertising.
   * A privacy policy URL is required. Say that the app processes messages only on the device, and that it shows Google AdMob ads, which use the advertising ID.
7. To ship a build without ads: `flutter build apk --dart-define=ADS_ENABLED=false`.

## 5. Permissions, privacy and Google Play

| Permission | Why |
|---|---|
| Notification access (`BIND_NOTIFICATION_LISTENER_SERVICE`) | To read wallet and bank app notifications. Granted by the user in system settings. |
| `RECEIVE_BOOT_COMPLETED` | To nudge the listener after a reboot. |
| `WAKE_LOCK` | So an announcement finishes with the screen off. |

* `INTERNET` is used **only by Google AdMob** to load ads (the AdMob SDK also adds `AD_ID` and `ACCESS_NETWORK_STATE`). The app's own code never sends messages, transactions or settings anywhere; the ad SDK never sees them.
* Notifications from apps you didn't select are discarded **before their text is read**.
* OTPs, PINs, passwords, verification codes and security alerts are ignored and never written to disk.
* *Keep original message text* can be switched off, in which case only the extracted fields are stored. *Keep history for* (30/90/365 days) deletes older rows automatically.
* `allowBackup=false` and data-extraction rules keep the database out of cloud backup and device transfer.

**Battery optimisation.** *Open settings* in onboarding step 2 (and *Fix* on Home) opens App info, where Battery → *Unrestricted* / *No restrictions* is one tap away. If that fails, the general "Battery optimisation" list opens; it is filtered to "Not optimised", so choose "All apps" to find Voice Payment Alert. The app does **not** use the Play-restricted `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS` permission.

**Release build fails in `lintVitalAnalyzeRelease` with `NoSuchMethodError ... List.removeLast()`.** The lint bundled with this Android Gradle Plugin needs Java 21, and Gradle was running on Java 17. `android/build.gradle.kts` now skips the automatic "lint vital" step, so `flutter build apk --release` works on Java 17 as well. Using Java 21 is still recommended: install JDK 21 (e.g. Temurin 21) and run `flutter config --jdk-dir "C:\Program Files\Eclipse Adoptium\jdk-21..."` (or Android Studio's bundled JDK 21), then `flutter doctor -v` to check.

**Release app closes immediately ("Failed to create an instance of androidx.work.impl.WorkDatabase").** R8 shrinking removed WorkManager's generated Room database class (WorkManager comes with Google Mobile Ads and starts at launch). `android/app/proguard-rules.pro` keeps WorkManager, Room and androidx.startup classes. If a future release build crashes at startup, get the reason with `adb logcat -d -b crash`.

**Notification types (Android 13+).** Android 13+ shows four types under the app's notification access: *Real-time* (ongoing: calls, music, navigation), *Conversations* (chat-style, including SMS shown by the Messages app), *Notifications* (alerting) and *Silent*. Bank and wallet alerts are *Notifications* or *Silent*, and bank SMS read from the Messages app are *Conversations*, so keep those three on; *Real-time* is not needed. The manifest requests exactly these three by default (`android.service.notification.default_filter_types`), and onboarding step 1 says so.

**"Restricted setting" (Android 13+).** For an APK installed outside the Play Store, the notification-access switch is greyed out: App info → ⋮ → *Allow restricted settings*, then turn access on. Apps installed from Play don't get this block.

**Google Play policy (initial release).** This build is prepared for Play:

* No `RECEIVE_SMS` (restricted to default SMS apps) and no `SmsReceiver`. Bank SMS are announced from the messaging app's notification instead; Google Messages and Samsung Messages are monitored by default when installed, and duplicate detection stops a payment being announced twice when both the bank app and its SMS report it.
* No `REQUEST_IGNORE_BATTERY_OPTIMIZATIONS`; the user changes battery settings in App info.
* No foreground service and no `QUERY_ALL_PACKAGES` (the app picker uses a `<queries>` launcher intent).
* Notification-listener access is allowed but needs a prominent in-app disclosure before the settings page opens; onboarding step 1 is that disclosure. In the Play Console Data safety form, declare that notification content is processed on-device only and not collected or shared, and that AdMob collects the advertising ID.
* A privacy policy URL is required (notification access, ads). The policy is built into the app (Settings → *Privacy policy*, and a link under the onboarding *Continue* button), in English and Urdu. The same text is in `docs/privacy_policy.html` for the Play Console:
  1. Fill in `lib/app/app_info.dart` (developer name, contact email, policy URL).
  2. Run `dart run tool/generate_privacy_html.dart`. A test fails if the HTML is out of date.
  3. The policy is published with GitHub Pages (repository Settings → Pages → *Deploy from a branch*, `main`, `/docs`) at https://zuhaib009.github.io/voice_payment_alert_app/privacy_policy.html. Enter that URL under Play Console → App content → Privacy policy. Pushing to `main` updates the page.
  The text lives in `lib/l10n/privacy_policy_content.dart`; update it if the app starts reading or sharing anything new.

---

## 6. iOS

The iOS build uses the same Flutter UI, Dart parser and Drift database (via sqflite). `AppDelegate.swift` implements the `money_reader/native` channel with `AVSpeechSynthesizer`, which supports English and Urdu voices where installed and queues announcements. iOS doesn't allow automatic SMS or notification reading, so the user copies a message and taps **Read a message**. A Share Extension that sends text into the app can be added later as a separate Xcode target.

---

## 7. Known limitations

* **Unverified formats:** wallet and bank message formats vary and change. The rules and fixtures need checking against real samples (Phase 8).
* **Dates:** the transaction time is when the message arrived on the phone, not a date parsed from the text.
* **Urdu voice:** whether an Urdu voice exists depends on the phone's TTS engine (Google TTS: *Settings → Text-to-speech → Install voice data → Urdu*). Without one, announcements fall back to English, and the dashboard says so.
* **Male voice:** if no real male voice is installed for a language, the male voice is the available voice at a lower pitch. It sounds deeper but less natural than a real male voice. Gender detection on Android is best effort; use the voice picker if Automatic chooses the wrong one.
* **Unusual names:** names missing from `urdu_names.json` are converted by rules and may sound slightly off. Add them to the file.
* **Default app list:** the package names in `known_apps.json` should be checked against each Play Store listing. Users can add any installed app themselves.
