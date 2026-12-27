import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/warco/providers.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import '../widgets/page.dart';
import '../widgets/warco_orb.dart';
import 'warco_setup_screen.dart';

const _starters = [
  'Who should I hit next, and why?',
  'Am I safe right now?',
  'Set alarms for the three best targets',
  'Make my filters find bigger loot',
];

class WarcoScreen extends StatefulWidget {
  const WarcoScreen({super.key, required this.state});
  final AppState state;
  @override
  State<WarcoScreen> createState() => _WarcoScreenState();
}

class _WarcoScreenState extends State<WarcoScreen> {
  final _input = TextEditingController();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  void _send(String text) {
    _input.clear();
    widget.state.warco.send(text);
  }

  void _setup() => openPage(context, (_) => WarcoSetupScreen(state: widget.state));

  @override
  Widget build(BuildContext context) {
    final warco = widget.state.warco;
    return ListenableBuilder(
      listenable: warco,
      builder: (context, _) {
        final messages = warco.messages;
        return Column(children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
            child: Row(children: [
              WarcoOrb(size: 40, thinking: warco.thinking),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Warco', style: Theme.of(context).textTheme.titleLarge),
                  Text(warco.ready ? warco.kind.label : 'Not set up',
                      style: const TextStyle(color: Colors.white54, fontSize: 12)),
                ]),
              ),
              IconButton(
                  tooltip: 'Clear chat',
                  onPressed: messages.isEmpty ? null : warco.clear,
                  icon: const Icon(Icons.delete_outline)),
              IconButton(tooltip: 'Warco settings', onPressed: _setup, icon: const Icon(Icons.tune)),
            ]),
          ),
          Expanded(
            child: !warco.ready
                ? _welcome()
                // Newest at the bottom: the list is reversed.
                : ListView(reverse: true, padding: const EdgeInsets.all(12), children: [
                    if (warco.error != null)
                      Padding(
                        padding: const EdgeInsets.all(8),
                        child: Text(warco.error!, style: const TextStyle(color: danger)),
                      ),
                    if (warco.thinking) const _Typing(),
                    for (final p in warco.proposals.reversed)
                      Card(
                        color: panel,
                        child: ListTile(
                          leading: Icon(p.done ? Icons.check_circle : Icons.bolt, color: neon),
                          title: Text(p.action.label),
                          trailing: p.done
                              ? null
                              : FilledButton(onPressed: () => warco.run(p), child: const Text('Do it')),
                        ),
                      ),
                    for (final m in messages.reversed) _Bubble(m, key: ObjectKey(m)),
                    if (messages.isEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 24),
                        child: Column(children: [
                          for (final (i, s) in _starters.indexed)
                            Entrance(
                              index: i,
                              child: Padding(
                                padding: const EdgeInsets.all(4),
                                child: ActionChip(label: Text(s), onPressed: () => _send(s)),
                              ),
                            ),
                        ]),
                      ),
                  ]),
          ),
          if (warco.ready)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 12, 10),
              child: Row(children: [
                Expanded(
                  child: TextField(
                    controller: _input,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: _send,
                    decoration: const InputDecoration(hintText: 'Ask Warco', isDense: true),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  tooltip: 'Send',
                  onPressed: warco.thinking ? null : () => _send(_input.text),
                  icon: const Icon(Icons.arrow_upward),
                ),
              ]),
            ),
        ]);
      },
    );
  }

  Widget _welcome() => Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(children: [
            const WarcoOrb(size: 130),
            const SizedBox(height: 20),
            const Text(
              'Warco helps you pick targets, plan wars and run the app.\nBring your own API key: Gemini has a free tier.',
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            FilledButton.icon(onPressed: _setup, icon: const Icon(Icons.key), label: const Text('Set up Warco')),
          ]),
        ),
      );
}

class _Bubble extends StatelessWidget {
  const _Bubble(this.message, {super.key});
  final ChatMessage message;

  @override
  Widget build(BuildContext context) {
    final mine = message.fromUser;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
      duration: const Duration(milliseconds: 420),
      curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset((mine ? 24 : -24) * (1 - t), 0), child: child),
      ),
      child: Align(
        alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 520),
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: mine ? Color.alphaBlend(neon.withValues(alpha: 0.18), panel) : panel,
            borderRadius: BorderRadius.circular(corners),
            border: Border.all(color: panelLine),
          ),
          child: SelectableText(message.text),
        ),
      ),
    );
  }
}

class _Typing extends StatelessWidget {
  const _Typing();
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.all(10),
        child: Row(children: [
          const WarcoOrb(size: 24, thinking: true),
          const SizedBox(width: 8),
          Text('Thinking…', style: TextStyle(color: neon)),
        ]),
      );
}
