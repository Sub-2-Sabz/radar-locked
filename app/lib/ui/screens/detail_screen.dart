import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../../services/discord.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import 'snipe_screen.dart';

Future<void> openWeb(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

class DetailScreen extends StatelessWidget {
  const DetailScreen({super.key, required this.state, required this.target});
  final AppState state;
  final Target target;

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: state, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final t = state.watch[target.id] ?? target;
    final me = state.me;
    final text = Theme.of(context).textTheme;
    final watched = state.watch.containsKey(t.id);
    final odds = me == null ? null : t.oddsAgainst(me);
    final blocked = state.isBlocked(t);
    void toast(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

    final sections = <Widget>[
      Center(
        child: LockOn(
          child: Ring(
            size: 100,
            value: odds?.average ?? 0,
            color: neon,
            child: Text(odds == null ? '–' : '${(odds.average * 100).round()}%', style: text.headlineSmall),
          ),
        ),
      ),
      Column(children: [
        Text(t.name, textAlign: TextAlign.center, style: text.headlineSmall),
        Text('${t.leader} · ${t.allianceLabel}', textAlign: TextAlign.center),
        const SizedBox(height: 8),
        CountUp(
          value: t.lootFor(me) ?? 0,
          format: (v) => t.loot == null ? 'Unknown loot' : money(v),
          style: text.displaySmall?.merge(digits).copyWith(color: neon, fontWeight: FontWeight.w800),
        ),
        Text('estimated from their last defeat', style: text.bodySmall?.copyWith(color: Colors.white54)),
      ]),
      _Panel(children: [
        Ticking(
          nowMs: state.clock.nowMs,
          builder: (_, now) => _row('Declare in', countdown(t.declareMs - now), text.titleLarge?.merge(digits)),
        ),
        _row('Declare at', clockTime(t.declareMs)),
        _row('Inactive', '${t.inactiveDays(state.clock.now()).toStringAsFixed(1)} days'),
        _row('Cities / score', '${t.cities} / ${t.score.round()}'),
        if (t.unconfirmed)
          const Text('The turn just changed, so this time may move. Rescan in a few minutes.',
              style: TextStyle(color: amber)),
        if (blocked) const Text('On your do-not-raid list.', style: TextStyle(color: danger)),
      ]),
      if (odds != null)
        _Panel(children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _gauge(context, 'Ground', odds.ground),
            _gauge(context, 'Air', odds.air),
            _gauge(context, 'Naval', odds.naval),
          ]),
          const SizedBox(height: 8),
          _row('Soldiers', '${t.soldiers}'),
          _row('Tanks', '${t.tanks}'),
          _row('Aircraft', '${t.aircraft}'),
          _row('Ships', '${t.ships}'),
          Text('Odds of winning one roll, from the units seen at the last scan.',
              style: text.bodySmall?.copyWith(color: Colors.white54)),
        ]),
      FilledButton.icon(
        onPressed: blocked
            ? null
            : () => Navigator.of(context).push(smoothRoute<void>(SnipeScreen(state: state, target: t))),
        icon: const Icon(Icons.gps_fixed),
        label: const Text('Snipe mode'),
      ),
      FilledButton.tonalIcon(
        onPressed: () => state.toggleWatch(t),
        icon: Icon(watched ? Icons.notifications_off_outlined : Icons.notifications_active_outlined),
        label: Text(watched ? 'Remove alarm' : 'Set alarm'),
      ),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        OutlinedButton(onPressed: () => openWeb(t.nationUrl), child: const Text('Nation page')),
        OutlinedButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: state.settings.note));
            if (context.mounted) toast('War note copied');
          },
          child: const Text('Copy war note'),
        ),
        if (state.webhook.isNotEmpty && !blocked)
          OutlinedButton(
            onPressed: () async {
              final ok = await postTarget(state.webhook, t, t.lootFor(me));
              if (context.mounted) toast(ok ? 'Sent to Discord' : 'Discord refused it. Check the webhook.');
            },
            child: const Text('Send to Discord'),
          ),
      ]),
    ];

    return Scaffold(
      appBar: AppBar(),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            itemCount: sections.length,
            separatorBuilder: (_, __) => const SizedBox(height: 14),
            itemBuilder: (_, i) => Entrance(index: i, child: sections[i]),
          ),
        ),
      ),
    );
  }

  Widget _row(String label, String value, [TextStyle? style]) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Expanded(child: Text(label, style: const TextStyle(color: Colors.white60))),
          Text(value, style: style ?? digits),
        ]),
      );

  Widget _gauge(BuildContext context, String label, double value) => Column(children: [
        Ring(
          size: 72,
          width: 5,
          value: value,
          color: value >= 0.6 ? neon : (value >= 0.35 ? amber : danger),
          child: Text('${(value * 100).round()}%'),
        ),
        Text(label),
      ]);
}

class _Panel extends StatelessWidget {
  const _Panel({required this.children});
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: panelLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
      );
}
