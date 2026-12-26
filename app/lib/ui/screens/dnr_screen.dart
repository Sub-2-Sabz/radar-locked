import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/dnr.dart';
import '../theme.dart';

class DnrScreen extends StatefulWidget {
  const DnrScreen({super.key, required this.state});
  final AppState state;
  @override
  State<DnrScreen> createState() => _DnrScreenState();
}

class _DnrScreenState extends State<DnrScreen> {
  late final _text = TextEditingController(text: widget.state.localDnr);
  late final _url = TextEditingController(text: widget.state.settings.dnrUrl);

  @override
  void dispose() {
    _text.dispose();
    _url.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    final state = widget.state;
    final messenger = ScaffoldMessenger.of(context);
    state.settings.dnrUrl = _url.text.trim();
    await state.store.setJson('settings', state.settings.toJson());
    await state.saveDnr(_text.text);
    messenger.showSnackBar(SnackBar(content: Text(state.error ?? '${state.dnr.length} entries active')));
  }

  @override
  Widget build(BuildContext context) {
    final count = DnrList.parse(_text.text).length;
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text('Do not raid', style: Theme.of(context).textTheme.headlineSmall),
        const SizedBox(height: 8),
        const Text('One per line, by name or ID:\nalliance:1234\nalliance:Some Alliance\nnation:5678'),
        const SizedBox(height: 16),
        TextField(
          controller: _text,
          minLines: 6,
          maxLines: 14,
          autocorrect: false,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(labelText: 'My entries', alignLabelWithHint: true, helperText: '$count entries'),
        ),
        const SizedBox(height: 16),
        TextField(
          controller: _url,
          autocorrect: false,
          keyboardType: TextInputType.url,
          decoration: const InputDecoration(
            labelText: 'Shared list link (https, optional)',
            helperText: 'A raw text file in the same format, added to yours',
            helperMaxLines: 2,
          ),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(onPressed: _save, icon: const Icon(Icons.shield), label: const Text('Save and sync')),
        const SizedBox(height: 12),
        const Text('Alliances with a treaty with yours are also skipped (see Settings).',
            style: TextStyle(color: neon)),
      ],
    );
  }
}
