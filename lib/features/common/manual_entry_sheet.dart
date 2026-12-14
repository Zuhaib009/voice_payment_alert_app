import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/app_scope.dart';
import '../../l10n/strings.dart';

/// Lets the user paste or type a message and run it through the pipeline.
///
/// On iOS this is the main way to use the app, because iOS does not let apps
/// read SMS or other apps' notifications. On Android it is a quick way to
/// test the parser and voice with a real message.
/// Closing the sheet is a natural break, so a full-screen ad may follow
/// (subject to the ad rules).
Future<void> showManualEntrySheet(BuildContext context) async {
  final ads = AppScope.of(context).ads;
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => const _ManualEntrySheet(),
  );
  await ads.maybeShowInterstitial();
}

class _ManualEntrySheet extends StatefulWidget {
  const _ManualEntrySheet();

  @override
  State<_ManualEntrySheet> createState() => _ManualEntrySheetState();
}

class _ManualEntrySheetState extends State<_ManualEntrySheet> {
  final _text = TextEditingController();
  bool _busy = false;
  String? _result;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _paste() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    if (data?.text != null) setState(() => _text.text = data!.text!);
  }

  Future<void> _process() async {
    final controller = AppScope.of(context);
    final s = S.of(context);
    setState(() {
      _busy = true;
      _result = null;
    });
    final result = await controller.processText(_text.text);
    if (!mounted) return;
    setState(() {
      _busy = false;
      _result = switch (result.status) {
        'stored' => s.resultSaved,
        'duplicate' => s.resultDuplicate,
        'disabled' => s.resultDisabled,
        'rejected' => switch (result.reason) {
            'sensitive' => s.resultSensitive,
            'empty' => s.resultEmpty,
            'noAmount' => s.resultNoAmount,
            'invalidAmount' => s.resultInvalidAmount,
            _ => s.resultNotTransaction,
          },
        _ => s.resultError(result.reason),
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    final s = S.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(s.readMessage, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 4),
          Text(
            s.pasteMessageHint,
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _text,
            minLines: 3,
            maxLines: 6,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              hintText: 'You have received Rs. 5,000 from Ahmed Khan.',
              suffixIcon: IconButton(
                tooltip: s.paste,
                icon: const Icon(Icons.content_paste),
                onPressed: _paste,
              ),
            ),
          ),
          if (_result != null) ...[
            const SizedBox(height: 12),
            Text(_result!, style: Theme.of(context).textTheme.bodyLarge),
          ],
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _busy ? null : _process,
            icon: _busy
                ? const SizedBox.square(
                    dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.record_voice_over),
            label: Text(s.detectAndAnnounce),
          ),
        ],
      ),
    );
  }
}
