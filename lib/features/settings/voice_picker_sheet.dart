import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../data/app_settings.dart';
import '../../platform/native_bridge.dart';
import '../../speech/announcement_formatter.dart';
import '../../speech/voice_gender.dart';
import '../../l10n/strings.dart';

/// Lists the installed voices for the current language so the user can
/// choose the one used for the selected gender, with a preview button.
class VoicePickerSheet extends StatefulWidget {
  const VoicePickerSheet({super.key});

  @override
  State<VoicePickerSheet> createState() => _VoicePickerSheetState();
}

class _VoicePickerSheetState extends State<VoicePickerSheet> {
  Future<List<TtsVoice>>? _voices;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final controller = AppScope.of(context);
    _voices ??= controller.bridge.getVoices(controller.settings.value.language.code);
  }

  @override
  Widget build(BuildContext context) {
    final controller = AppScope.of(context);
    final t = S.of(context);
    return ValueListenableBuilder<AppSettings>(
      valueListenable: controller.settings,
      builder: (context, s, _) {
        final urdu = s.language == AnnouncementLanguage.urdu;
        final male = s.voiceGender == VoiceGender.male;
        final key = SettingKeys.voiceName(s.language, s.voiceGender);
        final selected = s.voiceName;

        Widget option({required String title, String? subtitle, String? voiceName}) {
          final isSelected = selected == voiceName;
          return ListTile(
            leading: Icon(isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
                color: isSelected ? Theme.of(context).colorScheme.primary : null),
            title: Text(title),
            subtitle: subtitle == null ? null : Text(subtitle),
            onTap: () => controller.setSetting(key, voiceName ?? ''),
            trailing: IconButton(
              tooltip: t.preview,
              icon: const Icon(Icons.play_circle_outline),
              onPressed: () => controller.testVoice(voiceName: voiceName),
            ),
          );
        }

        return SafeArea(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.75),
            child: FutureBuilder<List<TtsVoice>>(
              future: _voices,
              builder: (context, snap) {
                final voices = snap.data ?? const <TtsVoice>[];
                return ListView(
                  shrinkWrap: true,
                  children: [
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                      child: Text(
                        t.voiceTitle(urdu: urdu, male: male),
                        style: Theme.of(context).textTheme.titleLarge,
                      ),
                    ),
                    option(
                      title: t.automaticRecommended,
                      subtitle: male ? t.automaticMaleHint : t.automaticFemaleHint,
                    ),
                    const Divider(),
                    if (snap.connectionState != ConnectionState.done)
                      const Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(child: CircularProgressIndicator()),
                      )
                    else if (voices.isEmpty)
                      ListTile(
                        leading: const Icon(Icons.info_outline),
                        title: Text(t.noVoicesFound(urdu)),
                        subtitle: Text(t.installVoiceData),
                      ),
                    for (var i = 0; i < voices.length; i++)
                      option(
                        title: t.voiceNumber(i + 1, t.genderLabel(voices[i].gender)),
                        subtitle: '${voices[i].locale} · '
                            '${voices[i].networkRequired ? t.needsInternet : t.worksOffline} · '
                            '${voices[i].name}',
                        voiceName: voices[i].name,
                      ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
                      child: Text(
                        t.moreVoicesHint(urdu),
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ),
                    if (controller.isAndroid)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
                        child: OutlinedButton.icon(
                          icon: const Icon(Icons.download),
                          label: Text(t.openTtsSettings),
                          onPressed: controller.bridge.openTtsSettings,
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}
