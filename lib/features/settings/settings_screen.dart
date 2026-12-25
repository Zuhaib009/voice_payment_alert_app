import 'package:material_ui/material_ui.dart';
import 'package:flutter/foundation.dart' show kDebugMode;

import '../../ads/ads_controller.dart';
import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
import '../../platform/native_status.dart';
import '../../processing/announcement_hours.dart';
import '../../speech/announcement_formatter.dart';
import '../../speech/voice_gender.dart';
import '../common/formatting.dart';
import 'privacy_policy_screen.dart';
import 'voice_picker_sheet.dart';
import '../../l10n/strings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    void set(String key, Object value) => controller.setSetting(key, value);
    final t = S.of(context);

    return Scaffold(
      appBar: AppBar(title: Text(t.navSettings)),
      body: ValueListenableBuilder<AppSettings>(
        valueListenable: controller.settings,
        builder: (context, s, _) => ListView(
          padding: const EdgeInsets.only(bottom: 32),
          children: [
            ListTile(
              leading: const Icon(Icons.language),
              title: Text(t.appLanguage),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'ur', label: Text('اردو')),
                    ButtonSegment(value: 'en', label: Text('English')),
                  ],
                  selected: {s.appLanguage},
                  onSelectionChanged: (v) => set(SettingKeys.appLanguage, v.first),
                ),
              ),
            ),
            _Header(t.announcements),
            SwitchListTile(
              secondary: const Icon(Icons.record_voice_over_outlined),
              title: Text(t.automaticAnnouncements),
              subtitle: Text(t.speakEachTransaction),
              value: s.announcementsEnabled,
              onChanged: (v) => set(SettingKeys.announcementsEnabled, v),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.south_west),
              title: Text(t.announceReceived),
              value: s.announceReceived,
              onChanged: s.announcementsEnabled
                  ? (v) => set(SettingKeys.announceReceived, v)
                  : null,
            ),
            SwitchListTile(
              secondary: const Icon(Icons.north_east),
              title: Text(t.announceSent),
              value: s.announceSent,
              onChanged: s.announcementsEnabled
                  ? (v) => set(SettingKeys.announceSent, v)
                  : null,
            ),
            _AnnouncementHoursTiles(settings: s, set: set),
            ListTile(
              leading: const Icon(Icons.translate),
              title: Text(t.announcementLanguage),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<AnnouncementLanguage>(
                  segments: [
                    ButtonSegment(
                        value: AnnouncementLanguage.english, label: Text(t.englishOption)),
                    ButtonSegment(
                        value: AnnouncementLanguage.urdu, label: Text(t.urduOption)),
                  ],
                  selected: {s.language},
                  onSelectionChanged: (v) =>
                      set(SettingKeys.language, v.first.code),
                ),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.wc),
              title: Text(t.voice),
              subtitle: Padding(
                padding: const EdgeInsets.only(top: 8),
                child: SegmentedButton<VoiceGender>(
                  segments: [
                    ButtonSegment(
                        value: VoiceGender.female,
                        icon: const Icon(Icons.face_3),
                        label: Text(t.female)),
                    ButtonSegment(
                        value: VoiceGender.male,
                        icon: const Icon(Icons.face),
                        label: Text(t.male)),
                  ],
                  selected: {s.voiceGender},
                  onSelectionChanged: (v) {
                    set(SettingKeys.voiceGender, v.first.name);
                    // Let the user hear the new voice straight away.
                    controller.testVoice(gender: v.first);
                  },
                ),
              ),
            ),
            ListTile(
                leading: const Icon(Icons.record_voice_over),
                title: Text(t.voiceTitle(
                    urdu: s.language == AnnouncementLanguage.urdu,
                    male: s.voiceGender == VoiceGender.male)),
                subtitle: Text(s.voiceName ?? t.automatic),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const VoicePickerSheet(),
                ),
              ),
            _SliderTile(
              icon: Icons.speed,
              title: t.speechSpeed,
              value: s.speechRate,
              min: 0.5,
              max: 2.0,
              divisions: 6,
              label: '${s.speechRate.toStringAsFixed(2)}×',
              onChanged: (v) => set(SettingKeys.speechRate, v),
            ),
            _SliderTile(
              icon: Icons.volume_up_outlined,
              title: t.announcementVolume,
              value: s.volume,
              min: 0.1,
              max: 1.0,
              divisions: 9,
              label: '${(s.volume * 100).round()}%',
              onChanged: (v) => set(SettingKeys.volume, v),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: FilledButton.tonalIcon(
                icon: const Icon(Icons.play_arrow),
                label: Text(t.testVoice),
                onPressed: () async {
                  final ok = await controller.testVoice();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(t.ttsUnavailable)));
                  }
                },
              ),
            ),
            if (controller.isAndroid) _DailySummaryTiles(settings: s),
            _Header(t.detection),
            SwitchListTile(
              secondary: const Icon(Icons.filter_alt_outlined),
              title: Text(t.duplicateDetection),
              subtitle: Text(t.duplicateDetectionSubtitle),
              value: s.duplicateDetection,
              onChanged: (v) => set(SettingKeys.duplicateDetection, v),
            ),
            ListTile(
              enabled: s.duplicateDetection,
              leading: const Icon(Icons.timer_outlined),
              title: Text(t.duplicateWindow),
              trailing: DropdownButton<int>(
                value: const [2, 5, 10, 30].contains(s.duplicateWindowMinutes)
                    ? s.duplicateWindowMinutes
                    : 5,
                onChanged: s.duplicateDetection
                    ? (v) => set(SettingKeys.duplicateWindowMinutes, v ?? 5)
                    : null,
                items: [
                  for (final m in const [2, 5, 10, 30])
                    DropdownMenuItem(value: m, child: Text(t.minutes(m))),
                ],
              ),
            ),
            _AdsSection(ads: controller.ads),
            _Header(t.privacyAndData),
            ListTile(
              leading: const Icon(Icons.shield_outlined),
              title: Text(t.messagesStayOnPhone),
              subtitle: Text(t.privacyDetails),
            ),
            ListTile(
              leading: const Icon(Icons.policy_outlined),
              title: Text(t.privacyPolicy),
              subtitle: Text(t.privacyPolicySubtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => openPrivacyPolicy(context),
            ),
            SwitchListTile(
              secondary: const Icon(Icons.notes),
              title: Text(t.keepOriginalText),
              subtitle: Text(t.keepOriginalTextSubtitle),
              value: s.storeRawText,
              onChanged: (v) async {
                set(SettingKeys.storeRawText, v);
                if (!v) await controller.transactions.removeStoredText();
              },
            ),
            ListTile(
              leading: const Icon(Icons.auto_delete_outlined),
              title: Text(t.keepHistoryFor),
              trailing: DropdownButton<int>(
                value: const [0, 30, 90, 365].contains(s.retentionDays)
                    ? s.retentionDays
                    : 0,
                onChanged: (v) async {
                  set(SettingKeys.retentionDays, v ?? 0);
                  await controller.transactions.applyRetention(v ?? 0);
                },
                items: [
                  DropdownMenuItem(value: 0, child: Text(t.forever)),
                  DropdownMenuItem(value: 30, child: Text(t.days(30))),
                  DropdownMenuItem(value: 90, child: Text(t.days(90))),
                  DropdownMenuItem(value: 365, child: Text(t.oneYear)),
                ],
              ),
            ),
            ListTile(
              leading: const Icon(Icons.delete_forever_outlined),
              title: Text(t.deleteAllTransactions),
              onTap: () async {
                final ok = await showDialog<bool>(
                  context: context,
                  builder: (c) => AlertDialog(
                    title: Text(t.deleteAllQuestion),
                    content: Text(t.cannotBeUndone),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(c, false),
                          child: Text(t.cancel)),
                      FilledButton(
                          onPressed: () => Navigator.pop(c, true),
                          child: Text(t.delete)),
                    ],
                  ),
                );
                if (ok == true) await controller.transactions.clear();
              },
            ),
            _Header(t.appearance),
            ListTile(
              leading: const Icon(Icons.dark_mode_outlined),
              title: Text(t.theme),
              trailing: DropdownButton<String>(
                value: s.themeMode,
                onChanged: (v) => set(SettingKeys.themeMode, v ?? 'system'),
                items: [
                  DropdownMenuItem(value: 'system', child: Text(t.themeSystem)),
                  DropdownMenuItem(value: 'light', child: Text(t.themeLight)),
                  DropdownMenuItem(value: 'dark', child: Text(t.themeDark)),
                ],
              ),
            ),
            if (controller.isAndroid) ...[
              _Header(t.background),
              ListTile(
                leading: const Icon(Icons.checklist),
                title: Text(t.permissionSetup),
                subtitle: Text(t.permissionSetupSubtitle),
                onTap: () => set(SettingKeys.onboardingDone, false),
              ),
              ListTile(
                leading: const Icon(Icons.app_settings_alt_outlined),
                title: Text(t.appInfo),
                subtitle: Text(t.appInfoSubtitle),
                onTap: controller.bridge.openAppDetails,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Daily summary switch, with a warning when notifications are blocked.
class _DailySummaryTiles extends StatelessWidget {
  const _DailySummaryTiles({required this.settings});

  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final t = S.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Header(t.dailySummary),
        SwitchListTile(
          secondary: const Icon(Icons.summarize_outlined),
          title: Text(t.dailySummarySwitch),
          subtitle: Text(t.dailySummaryHint),
          value: settings.dailySummaryEnabled,
          onChanged: controller.setDailySummary,
        ),
        if (settings.dailySummaryEnabled)
          ValueListenableBuilder<NativeStatus>(
            valueListenable: controller.status,
            builder: (context, status, _) => status.isAndroid && !status.notificationsEnabled
                ? ListTile(
                    leading: Icon(Icons.notifications_off_outlined,
                        color: Theme.of(context).colorScheme.error),
                    title: Text(t.notificationsBlocked),
                    trailing: FilledButton.tonal(
                      onPressed: controller.requestNotifications,
                      child: Text(t.allow),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
        // Debug builds only: see the notification without waiting for midnight.
        if (kDebugMode)
          ListTile(
            leading: const Icon(Icons.notification_add_outlined),
            title: Text(t.testNotification),
            onTap: () async {
              final messenger = ScaffoldMessenger.of(context);
              final posted = await controller.bridge.showTestSummary();
              if (!posted) {
                await controller.requestNotifications();
                return;
              }
              messenger.showSnackBar(SnackBar(content: Text(t.testNotificationSent)));
            },
          ),
      ],
    );
  }
}

class _Header extends StatelessWidget {
  const _Header(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 24, 16, 4),
        child: Text(text,
            style: Theme.of(context)
                .textTheme
                .titleSmall
                ?.copyWith(color: Theme.of(context).colorScheme.primary)),
      );
}

class _SliderTile extends StatefulWidget {
  const _SliderTile({
    required this.icon,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.divisions,
    required this.label,
    required this.onChanged,
  });

  final IconData icon;
  final String title;
  final double value;
  final double min;
  final double max;
  final int divisions;
  final String label;
  final ValueChanged<double> onChanged;

  @override
  State<_SliderTile> createState() => _SliderTileState();
}

class _SliderTileState extends State<_SliderTile> {
  double? _dragValue;

  @override
  Widget build(BuildContext context) {
    final value = (_dragValue ?? widget.value).clamp(widget.min, widget.max);
    return ListTile(
      leading: Icon(widget.icon),
      title: Text(widget.title),
      trailing: Text(widget.label),
      subtitle: Slider(
        value: value,
        min: widget.min,
        max: widget.max,
        divisions: widget.divisions,
        onChanged: (v) => setState(() => _dragValue = v),
        // Persist once, when the user lets go.
        onChangeEnd: (v) {
          widget.onChanged(v);
          setState(() => _dragValue = null);
        },
      ),
    );
  }
}

/// Rewarded video ("remove ads for 24 hours") and ad privacy choices.
class _AdsSection extends StatelessWidget {
  const _AdsSection({required this.ads});

  final AdsController ads;

  Future<void> _watch(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final t = S.of(context);
    final earned = await ads.watchRewarded();
    final until = ads.adFreeUntil;
    messenger.showSnackBar(SnackBar(
      content: Text(earned && until != null
          ? t.thanksNoAdsUntil(formatDateTime(until.millisecondsSinceEpoch, t.locale))
          : t.watchToEnd),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<bool>(
      valueListenable: ads.available,
      builder: (context, available, _) {
        if (!available) return const SizedBox.shrink();
        final t = S.of(context);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _Header(t.ads),
            ValueListenableBuilder<bool>(
              valueListenable: ads.backend.rewardedReady,
              builder: (context, ready, _) {
                final until = ads.adFreeUntil;
                return ListTile(
                  leading: const Icon(Icons.ondemand_video_outlined),
                  title: Text(t.watchVideoRemoveAds),
                  subtitle: Text(until != null
                      ? t.adFreeUntil(formatDateTime(until.millisecondsSinceEpoch, t.locale))
                      : ready
                          ? t.shortVideoAd
                          : t.loadingVideo),
                  enabled: ready,
                  onTap: ready ? () => _watch(context) : null,
                );
              },
            ),
            FutureBuilder<bool>(
              future: ads.privacyOptionsRequired(),
              builder: (context, snap) => snap.data == true
                  ? ListTile(
                      leading: const Icon(Icons.privacy_tip_outlined),
                      title: Text(t.adPrivacyChoices),
                      subtitle: Text(t.adPrivacySubtitle),
                      onTap: ads.showPrivacyOptions,
                    )
                  : const SizedBox.shrink(),
            ),
          ],
        );
      },
    );
  }
}

/// "Announce only during set hours": a switch plus From/Until times.
/// Outside the hours, transactions are still saved, just not spoken.
class _AnnouncementHoursTiles extends StatelessWidget {
  const _AnnouncementHoursTiles({required this.settings, required this.set});

  final AppSettings settings;
  final void Function(String key, Object value) set;

  static TimeOfDay _time(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  Future<void> _pick(BuildContext context, String key, int current) async {
    final picked = await showTimePicker(
        context: context, initialTime: _time(current));
    if (picked != null) set(key, picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final s = settings;
    final t = S.of(context);
    final enabled = s.announcementsEnabled;
    final on = s.announceHoursEnabled;
    final start = s.announceHoursStart;
    final end = s.announceHoursEnd;
    String fmt(int m) => _time(m).format(context);
    final speakingNow = AnnouncementHours.isWithin(
        AnnouncementHours.minuteOfDay(DateTime.now()), start, end);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          secondary: const Icon(Icons.schedule),
          title: Text(t.announceOnlyDuringHours),
          subtitle: Text(on
              ? t.hoursSummary('${fmt(start)} – ${fmt(end)}', speakingNow)
              : t.speakAnyTime),
          value: on,
          onChanged: enabled ? (v) => set(SettingKeys.announceHoursEnabled, v) : null,
        ),
        if (on) ...[
          ListTile(
            enabled: enabled,
            contentPadding: const EdgeInsetsDirectional.only(start: 72, end: 16),
            title: Text(t.from),
            trailing: Text(fmt(start), style: Theme.of(context).textTheme.titleMedium),
            onTap: () => _pick(context, SettingKeys.announceHoursStart, start),
          ),
          ListTile(
            enabled: enabled,
            contentPadding: const EdgeInsetsDirectional.only(start: 72, end: 16),
            title: Text(t.until),
            trailing: Text(fmt(end), style: Theme.of(context).textTheme.titleMedium),
            onTap: () => _pick(context, SettingKeys.announceHoursEnd, end),
          ),
        ],
      ],
    );
  }
}
