import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
import '../../speech/announcement_formatter.dart';
import '../../speech/voice_gender.dart';
import '../settings/privacy_policy_screen.dart';
import '../settings/voice_picker_sheet.dart';
import '../../l10n/strings.dart';

/// First-run permission walkthrough (Android). Every permission is explained
/// before the system prompt or settings page is opened.
class OnboardingScreen extends StatelessWidget {
  const OnboardingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final bridge = controller.bridge;
    final s = S.of(context);
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: Listenable.merge([controller.status, controller.settings]),
          builder: (context, _) {
            final status = controller.status.value;
            final settings = controller.settings.value;
            return ListView(
            padding: const EdgeInsets.all(20),
            children: [
              const SizedBox(height: 12),
              Icon(Icons.record_voice_over,
                  size: 56, color: Theme.of(context).colorScheme.primary),
              const SizedBox(height: 12),
              Text(s.welcome,
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.headlineSmall),
              const SizedBox(height: 8),
              Text(s.intro, textAlign: TextAlign.center),
              const SizedBox(height: 24),
              _Step(
                number: 1,
                title: s.stepNotificationsTitle,
                body: s.stepNotificationsBody,
                done: status.notificationAccess,
                action: s.openSettings,
                onPressed: bridge.openNotificationAccessSettings,
                secondaryAction: s.appInfo,
                onSecondary: bridge.openAppDetails,
              ),
              _Step(
                number: 2,
                title: s.stepBatteryTitle,
                body: s.stepBatteryBody,
                done: status.batteryOptimizationIgnored,
                action: s.openSettings,
                onPressed: bridge.openBatteryOptimizationSettings,
              ),
              _HoursStep(
                number: 3,
                settings: settings,
                set: controller.setSetting,
              ),
              _VoiceStep(number: 4, settings: settings),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    controller.setSetting(SettingKeys.onboardingDone, true),
                child: Text(status.notificationAccess
                    ? s.continueLabel
                    : s.skipForNow),
              ),
              const SizedBox(height: 4),
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(s.agreePrivacyPrefix,
                      style: Theme.of(context).textTheme.bodySmall),
                  TextButton(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      minimumSize: const Size(0, 36),
                    ),
                    onPressed: () => openPrivacyPolicy(context),
                    child: Text(s.privacyPolicy),
                  ),
                  Text(s.agreePrivacySuffix,
                      style: Theme.of(context).textTheme.bodySmall),
                ],
              ),
            ],
          );
          },
        ),
      ),
    );
  }
}

/// Numbered circle + title used by every step card.
class _StepHeader extends StatelessWidget {
  const _StepHeader({required this.number, required this.title, required this.done});

  final int number;
  final String title;
  final bool done;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: done ? scheme.primary : scheme.secondaryContainer,
          foregroundColor: done ? scheme.onPrimary : scheme.onSecondaryContainer,
          child: done
              ? const Icon(Icons.check, size: 16)
              : Text('$number', style: const TextStyle(fontSize: 13)),
        ),
        const SizedBox(width: 12),
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium)),
      ],
    );
  }
}

/// Step 5: language, female/male voice (previewed on tap), an optional
/// specific installed voice, and a test. Same settings as Settings → Announcements.
class _VoiceStep extends StatelessWidget {
  const _VoiceStep({required this.number, required this.settings});

  final int number;
  final AppSettings settings;

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final s = settings;
    final t = S.of(context);
    final urdu = s.language == AnnouncementLanguage.urdu;
    final male = s.voiceGender == VoiceGender.male;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _StepHeader(number: number, title: t.stepVoiceTitle, done: s.voiceChosen),
              const SizedBox(height: 8),
              Text(t.stepVoiceBody),
              const SizedBox(height: 12),
              SegmentedButton<AnnouncementLanguage>(
                segments: [
                  ButtonSegment(value: AnnouncementLanguage.urdu, label: Text(t.urduOption)),
                  ButtonSegment(value: AnnouncementLanguage.english, label: Text(t.englishOption)),
                ],
                selected: {s.language},
                onSelectionChanged: (v) async {
                  await controller.setSetting(SettingKeys.voiceStepDone, true);
                  await controller.setSetting(SettingKeys.language, v.first.code);
                  await controller.testVoice();
                },
              ),
              const SizedBox(height: 8),
              SegmentedButton<VoiceGender>(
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
                  controller.setSetting(SettingKeys.voiceGender, v.first.name);
                  controller.testVoice(gender: v.first);
                },
              ),
              const SizedBox(height: 4),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.record_voice_over),
                title: Text(t.voiceTitle(urdu: urdu, male: male)),
                subtitle: Text(s.voiceName ?? t.automatic),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => showModalBottomSheet<void>(
                  context: context,
                  isScrollControlled: true,
                  showDragHandle: true,
                  builder: (_) => const VoicePickerSheet(),
                ),
              ),
              FilledButton.tonalIcon(
                icon: const Icon(Icons.play_arrow),
                label: Text(t.playTest),
                onPressed: () async {
                  // Testing also counts as choosing the (default) voice.
                  await controller.setSetting(SettingKeys.voiceStepDone, true);
                  final ok = await controller.testVoice();
                  if (!ok && context.mounted) {
                    ScaffoldMessenger.of(context)
                        .showSnackBar(SnackBar(content: Text(t.ttsUnavailable)));
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Step extends StatelessWidget {
  const _Step({
    required this.number,
    required this.title,
    required this.body,
    required this.done,
    required this.action,
    required this.onPressed,
    this.secondaryAction,
    this.onSecondary,
  });

  final int number;
  final String title;
  final String body;
  final bool done;
  final String action;
  final VoidCallback onPressed;
  final String? secondaryAction;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: done ? scheme.primary : scheme.secondaryContainer,
                    foregroundColor: done ? scheme.onPrimary : scheme.onSecondaryContainer,
                    child: done
                        ? const Icon(Icons.check, size: 16)
                        : Text('$number', style: const TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(title,
                          style: Theme.of(context).textTheme.titleMedium)),
                ],
              ),
              const SizedBox(height: 8),
              Text(body),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                children: [
                  if (done)
                    Chip(
                        avatar: const Icon(Icons.check, size: 18),
                        label: Text(S.of(context).done))
                  else
                    FilledButton.tonal(onPressed: onPressed, child: Text(action)),
                  if (secondaryAction != null && !done)
                    TextButton(onPressed: onSecondary, child: Text(secondaryAction!)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Step 4: when payments are spoken. "Any time" or "Set hours" with From/Until.
/// The same setting is in Settings → Announcements.
class _HoursStep extends StatelessWidget {
  const _HoursStep({required this.number, required this.settings, required this.set});

  final int number;
  final AppSettings settings;
  final Future<void> Function(String key, Object value) set;

  static TimeOfDay _time(int minutes) =>
      TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60);

  Future<void> _pick(BuildContext context, String key, int current) async {
    final picked =
        await showTimePicker(context: context, initialTime: _time(current));
    if (picked != null) await set(key, picked.hour * 60 + picked.minute);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = S.of(context);
    final done = settings.announceHoursChosen;
    final on = settings.announceHoursEnabled;
    final start = settings.announceHoursStart;
    final end = settings.announceHoursEnd;
    String fmt(int m) => _time(m).format(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor: done ? scheme.primary : scheme.secondaryContainer,
                    foregroundColor: done ? scheme.onPrimary : scheme.onSecondaryContainer,
                    child: done
                        ? const Icon(Icons.check, size: 16)
                        : Text('$number', style: const TextStyle(fontSize: 13)),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(t.stepHoursTitle,
                        style: Theme.of(context).textTheme.titleMedium),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Text(t.stepHoursBody),
              const SizedBox(height: 12),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                      value: false, icon: const Icon(Icons.all_inclusive), label: Text(t.anyTime)),
                  ButtonSegment(
                      value: true, icon: const Icon(Icons.schedule), label: Text(t.setHours)),
                ],
                // Nothing selected until the user chooses.
                selected: done ? {on} : const <bool>{},
                emptySelectionAllowed: true,
                onSelectionChanged: (v) {
                  if (v.isNotEmpty) set(SettingKeys.announceHoursEnabled, v.first);
                },
              ),
              if (on) ...[
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    OutlinedButton.icon(
                      icon: const Icon(Icons.wb_sunny_outlined),
                      label: Text(t.fromTime(fmt(start))),
                      onPressed: () =>
                          _pick(context, SettingKeys.announceHoursStart, start),
                    ),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.nightlight_outlined),
                      label: Text(t.untilTime(fmt(end))),
                      onPressed: () =>
                          _pick(context, SettingKeys.announceHoursEnd, end),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
