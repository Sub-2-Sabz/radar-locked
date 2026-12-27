import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/settings.dart';
import '../../services/alerts.dart';
import '../theme.dart';
import '../widgets/page.dart';
import '../widgets/panel.dart';

/// Look, sound and the Home layout. Changes apply immediately.
class CustomizeScreen extends StatelessWidget {
  const CustomizeScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: state, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final s = state.settings;
    // Shown cards in their order, then hidden ones.
    final order = [...s.home, ...homeCards.keys.where((k) => !s.home.contains(k))];
    Widget slider(String label, double value, double min, double max, int steps, void Function(double) set) =>
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(label),
          Slider(value: value.clamp(min, max).toDouble(), min: min, max: max, divisions: steps, onChanged: set),
        ]);
    Widget toggle(String label, bool value, void Function(bool) set) =>
        SwitchListTile(contentPadding: EdgeInsets.zero, title: Text(label), value: value, onChanged: set);

    final sections = <Widget>[
      Panel(title: 'COLOUR', children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final entry in accents.entries)
            ChoiceChip(
              avatar: CircleAvatar(backgroundColor: entry.value.$2),
              showCheckmark: false,
              label: Text(entry.value.$1),
              selected: s.accent == entry.key,
              onSelected: (_) => state.setAppearance(accent: entry.key),
            ),
          ChoiceChip(
            label: const Text('Custom'),
            selected: s.accent == 'custom',
            onSelected: (_) => state.setAppearance(accent: 'custom'),
          ),
        ]),
        if (s.accent == 'custom')
          slider('Hue', s.customHue, 0, 359, 359, (v) => state.setAppearance(customHue: v)),
        toggle('Pure black background (AMOLED)', s.amoled, (v) => state.setAppearance(amoled: v)),
      ]),
      Panel(title: 'MOTION AND SHAPE', children: [
        SegmentedButton<String>(
          segments: const [
            ButtonSegment(value: 'full', label: Text('Full')),
            ButtonSegment(value: 'calm', label: Text('Calm')),
            ButtonSegment(value: 'off', label: Text('Off')),
          ],
          selected: {s.animation},
          onSelectionChanged: (v) => state.setAppearance(animation: v.first),
        ),
        const SizedBox(height: 12),
        slider('Text size', s.textScale, 0.85, 1.3, 9, (v) => state.setAppearance(textScale: v)),
        slider('Corner roundness', s.corners, 4, 30, 13, (v) => state.setAppearance(corners: v)),
        toggle('Compact cards', s.compact, (v) => state.setAppearance(compact: v)),
        toggle('Monospace font', s.mono, (v) => state.setAppearance(mono: v)),
      ]),
      Panel(title: 'ALARM SOUND', children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final entry in Alerts.sounds.entries)
            ChoiceChip(
              label: Text(entry.value),
              selected: s.sound == entry.key,
              onSelected: (_) async {
                await state.setAppearance(sound: entry.key);
                await state.alerts.preview();
              },
            ),
        ]),
      ]),
      Panel(title: 'HOME SCREEN', children: [
        const Text('Drag to reorder, switch off to hide.', style: TextStyle(color: Colors.white54)),
        ReorderableListView(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          buildDefaultDragHandles: false,
          onReorder: (from, to) {
            final next = [...order];
            final moved = next.removeAt(from);
            next.insert(to > from ? to - 1 : to, moved);
            state.setAppearance(home: [
              for (final k in next)
                if (s.home.contains(k)) k,
            ]);
          },
          children: [
            for (final (i, key) in order.indexed)
              ListTile(
                key: ValueKey(key),
                contentPadding: EdgeInsets.zero,
                leading: ReorderableDragStartListener(index: i, child: const Icon(Icons.drag_handle)),
                title: Text(homeCards[key]!),
                trailing: Switch(
                  value: s.home.contains(key),
                  onChanged: (on) => state.setAppearance(home: [
                    for (final k in order)
                      if (k == key ? on : s.home.contains(k)) k,
                  ]),
                ),
              ),
          ],
        ),
      ]),
    ];

    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      const Heading('Customize'),
      for (final section in sections)
        Padding(padding: const EdgeInsets.fromLTRB(16, 0, 16, 12), child: section),
    ]);
  }
}
