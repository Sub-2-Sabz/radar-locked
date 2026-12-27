import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../app_state.dart';
import '../../data/library.dart';
import '../format.dart';
import '../widgets/page.dart';
import '../widgets/panel.dart';
import 'detail_screen.dart';

/// Filter presets, target notes and backup.
class LibraryScreen extends StatefulWidget {
  const LibraryScreen({super.key, required this.state});
  final AppState state;
  @override
  State<LibraryScreen> createState() => _LibraryScreenState();
}

class _LibraryScreenState extends State<LibraryScreen> {
  final _name = TextEditingController();
  final _restore = TextEditingController();

  @override
  void dispose() {
    _name.dispose();
    _restore.dispose();
    super.dispose();
  }

  void _toast(String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.state, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final state = widget.state;
    String summary(Map<String, dynamic> p) {
      final s = applyPreset(state.settings, p);
      return '${money(s.minLoot)}+ · ${s.hoursAhead.round()} h · ${s.includeMembers ? 'with members' : 'unaligned'}';
    }

    final sections = <Widget>[
      Panel(title: 'FILTER PRESETS', children: [
        for (final e in state.presets.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e.key),
            subtitle: Text(summary(e.value)),
            onTap: () {
              _toast('Using ${e.key}');
              state.saveSettings(applyPreset(state.settings, e.value));
            },
            trailing: IconButton(
                tooltip: 'Delete', onPressed: () => state.deletePreset(e.key), icon: const Icon(Icons.close)),
          ),
        TextField(controller: _name, decoration: const InputDecoration(labelText: 'Name for current filters')),
        const SizedBox(height: 8),
        FilledButton.tonal(
          onPressed: () async {
            final name = _name.text.trim();
            if (name.isEmpty) return;
            _name.clear();
            await state.savePreset(name);
          },
          child: const Text('Save preset'),
        ),
      ]),
      Panel(title: 'TARGET NOTES', children: [
        if (state.notes.isEmpty)
          const Text('Add notes and tags from any target page.', style: TextStyle(color: Colors.white54)),
        for (final e in state.notes.entries)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(e.value.text.isEmpty ? e.value.tags.join(', ') : e.value.text),
            subtitle: Text('Nation ${e.key}${e.value.tags.isEmpty ? '' : ' · ${e.value.tags.join(', ')}'}'),
            onTap: () => openWeb(Uri.parse('https://politicsandwar.com/nation/id=${e.key}')),
            trailing: IconButton(
                tooltip: 'Delete',
                onPressed: () => state.setNote(e.key, text: '', tags: const []),
                icon: const Icon(Icons.close)),
          ),
      ]),
      Panel(title: 'BACKUP', children: [
        const Text('Settings, do-not-raid list, notes and presets. API keys and webhooks are left out.',
            style: TextStyle(color: Colors.white54)),
        const SizedBox(height: 8),
        FilledButton.tonalIcon(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: state.backup()));
            if (mounted) _toast('Backup copied. Paste it somewhere safe.');
          },
          icon: const Icon(Icons.copy),
          label: const Text('Copy backup'),
        ),
        const SizedBox(height: 12),
        TextField(
            controller: _restore,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(labelText: 'Paste a backup to restore')),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () async {
            try {
              await state.restore(_restore.text.trim());
              _restore.clear();
              if (mounted) _toast('Restored');
            } on FormatException {
              if (mounted) _toast('That is not a Radar Locked backup.');
            }
          },
          child: const Text('Restore'),
        ),
      ]),
    ];
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      const Heading('Presets and notes'),
      for (final section in sections)
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: section),
    ]);
  }
}
