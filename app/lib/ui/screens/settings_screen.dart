import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/settings.dart';
import '../../services/alerts.dart';
import '../format.dart';
import '../theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.state});
  final AppState state;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final Settings s = Settings.fromJson(widget.state.settings.toJson());
  late final _webhook = TextEditingController(text: widget.state.webhook);
  late final _note = TextEditingController(text: s.note);

  @override
  void dispose() {
    _webhook.dispose();
    _note.dispose();
    super.dispose();
  }

  Widget _slider(String label, double value, double min, double max, int steps, String Function(double) show,
          void Function(double) set) =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 0),
          child: Row(children: [
            Expanded(child: Text(label)),
            Text(show(value), style: TextStyle(color: neon)),
          ]),
        ),
        Slider(value: value.clamp(min, max), min: min, max: max, divisions: steps, onChanged: (v) => setState(() => set(v))),
      ]);

  Widget _title(String label) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 4),
        child: Text(label, style: Theme.of(context).textTheme.titleMedium?.copyWith(color: neon)),
      );

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    return ListView(
      padding: const EdgeInsets.only(bottom: 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 0),
          child: Text('Settings', style: Theme.of(context).textTheme.headlineSmall),
        ),
        if (state.apiLimit > 0)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
            child: Text('API calls today: ${state.apiUsed} of ${state.apiLimit}',
                style: const TextStyle(color: Colors.white54)),
          ),
        _title('Look and sound'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in accents.entries)
              ChoiceChip(
                avatar: CircleAvatar(backgroundColor: entry.value.$2),
                showCheckmark: false,
                label: Text(entry.value.$1),
                selected: s.accent == entry.key,
                onSelected: (_) {
                  setState(() => s.accent = entry.key);
                  state.setAppearance(accent: entry.key);
                },
              ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: Wrap(spacing: 8, runSpacing: 8, children: [
            for (final entry in Alerts.sounds.entries)
              ChoiceChip(
                label: Text(entry.value),
                selected: s.sound == entry.key,
                onSelected: (_) async {
                  setState(() => s.sound = entry.key);
                  await state.setAppearance(sound: entry.key);
                  await state.alerts.preview();
                },
              ),
          ]),
        ),
        _title('Targets'),
        _slider('Minimum loot', s.minLoot, 0, 50e6, 50, money, (v) => s.minLoot = v),
        _slider('Look ahead', s.hoursAhead, 2, 72, 35, (v) => '${v.round()} h', (v) => s.hoursAhead = v),
        _slider('Lowest score (× yours)', s.lowRange, 0.5, 1, 10, (v) => v.toStringAsFixed(2), (v) => s.lowRange = v),
        _slider(
            'Highest score (× yours)', s.highRange, 1.25, 2.5, 25, (v) => v.toStringAsFixed(2), (v) => s.highRange = v),
        SwitchListTile(
          title: const Text('Include alliance members'),
          subtitle: const Text('Off: only applicants and nations with no alliance'),
          value: s.includeMembers,
          onChanged: (v) => setState(() => s.includeMembers = v),
        ),
        if (s.includeMembers) ...[
          _slider('Members inactive for at least', s.memberIdleDays, 0, 30, 30, (v) => '${v.round()} days',
              (v) => s.memberIdleDays = v),
          _slider('Skip top alliances', s.skipTopAlliances, 0, 100, 20, (v) => 'top ${v.round()}',
              (v) => s.skipTopAlliances = v),
        ],
        SwitchListTile(
          title: const Text('Skip treaty partners'),
          value: s.skipTreaties,
          onChanged: (v) => setState(() => s.skipTreaties = v),
        ),
        _title('Alarms'),
        _slider('Warn me before', s.leadMinutes, 1, 30, 29, (v) => '${v.round()} min', (v) => s.leadMinutes = v),
        _slider('Loud alarm from', s.loudLoot, 0, 100e6, 100, money, (v) => s.loudLoot = v),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: OutlinedButton(
            onPressed: state.alerts.requestPermissions,
            child: const Text('Check alarm permissions'),
          ),
        ),
        _title('Discord and war note'),
        SwitchListTile(
          title: const Text('Post watched targets while the app is open'),
          value: s.discordAlerts,
          onChanged: (v) => setState(() => s.discordAlerts = v),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: Column(children: [
            TextField(
              controller: _webhook,
              obscureText: true,
              autocorrect: false,
              decoration: const InputDecoration(labelText: 'Discord webhook URL'),
            ),
            const SizedBox(height: 12),
            TextField(controller: _note, decoration: const InputDecoration(labelText: 'War declaration note')),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
          child: FilledButton(
            onPressed: () async {
              FocusScope.of(context).unfocus();
              final messenger = ScaffoldMessenger.of(context);
              // The shared-list link is edited on its own screen.
              s
                ..note = _note.text.trim()
                ..dnrUrl = state.settings.dnrUrl;
              messenger.showSnackBar(const SnackBar(content: Text('Saved')));
              await state.saveSettings(Settings.fromJson(s.toJson()), newWebhook: _webhook.text);
            },
            child: const Text('Save'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
          child: TextButton(onPressed: () => state.setKey(''), child: const Text('Remove my API key')),
        ),
        if (state.store.plainSecrets)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('No system keyring found, so secrets are stored unencrypted on this device.',
                style: TextStyle(color: amber)),
          ),
      ],
    );
  }
}
