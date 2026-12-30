import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/attack_plan.dart';
import '../../data/defence.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/ambient.dart';
import '../widgets/flag.dart';
import '../widgets/motion.dart';
import '../widgets/page.dart';
import '../widgets/panel.dart';
import 'detail_screen.dart';

class DefenceScreen extends StatelessWidget {
  const DefenceScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final d = state.defence;
    final me = state.me;
    return RefreshIndicator(
      onRefresh: state.refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          Heading('War room', action: IconButton(onPressed: state.refresh, icon: const Icon(Icons.refresh))),
          if (d == null || me == null)
            const Skeleton(height: 110, count: 3)
          else
            for (final (i, section) in _sections(context, d, me).indexed)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Entrance(index: i, child: section),
              ),
        ],
      ),
    );
  }

  List<Widget> _sections(BuildContext context, Defence d, Me me) => [
        for (final plan in state.plans) _plan(plan),
        if (state.plans.isEmpty)
          const Panel(title: 'MY ATTACKS', children: [
            Text('Declare a war and its attack plan and reminders appear here.',
                style: TextStyle(color: Colors.white54)),
          ]),
        DefenceSummary(state: state),
        for (final w in d.wars)
          Panel(title: 'INCOMING WAR', color: danger.withValues(alpha: 0.6), children: [
            _who(w.attacker, me),
            const SizedBox(height: 8),
            _resistance('You', w.myResistance, neon),
            _resistance('Them', w.theirResistance, danger),
            StatRow('MAPs, you / them', '${w.myMaps} / ${w.theirMaps}'),
            StatRow('Turns left', '${w.turnsLeft}'),
            TextButton(
              onPressed: () => openWeb(Uri.parse('https://politicsandwar.com/nation/war/timeline/war=${w.id}')),
              child: const Text('Open war'),
            ),
          ]),
        Panel(title: 'HOSTILES IN RANGE (${d.threats.length})', children: [
          if (d.threats.isEmpty)
            const Text(
              'None found. Hostiles are alliances at war with yours, plus any IDs you add in Settings.',
              style: TextStyle(color: Colors.white54),
            ),
          for (final t in d.threats.take(25))
            InkWell(
              onTap: () => openWeb(Uri.parse('https://politicsandwar.com/nation/id=${t.id}')),
              child: Padding(padding: const EdgeInsets.symmetric(vertical: 6), child: _who(t.force, me)),
            ),
        ]),
        Text(
          'Checked ${clockTime(d.checked.millisecondsSinceEpoch)}. New wars ring an alarm while the app is running.',
          style: const TextStyle(color: Colors.white54, fontSize: 12),
        ),
      ];

  Widget _plan(WarPlan p) => Panel(title: 'ATTACK PLAN', color: neon.withValues(alpha: 0.5), children: [
        Row(children: [
          Flag(p.flag, width: 46, height: 30),
          const SizedBox(width: 12),
          Expanded(child: Text(p.name, maxLines: 1, overflow: TextOverflow.ellipsis)),
          Text('${p.maps} MAPs', style: digits.copyWith(color: neon)),
        ]),
        const SizedBox(height: 8),
        _resistance('Them', p.resistance, danger),
        Text(
          p.steps.isEmpty
              ? 'None of your units can win a roll right now.'
              : 'About ${p.averageMaps.ceil()} MAPs on average · ${p.turnsLeft} turns left'
                  '${p.finishes ? '' : ' · may not finish in time'}',
          style: const TextStyle(color: Colors.white60, fontSize: 12),
        ),
        for (final (i, s) in p.steps.indexed)
          Entrance(
            index: i,
            child: Ticking(
              nowMs: state.clock.nowMs,
              builder: (_, now) => ListTile(
                contentPadding: EdgeInsets.zero,
                dense: true,
                leading: Icon(const [Icons.shield, Icons.flight, Icons.directions_boat][s.kind],
                    color: s.atMs <= now ? neon : Colors.white38),
                title: Text('${attackNames[s.kind]} · ${attackCosts[s.kind]} MAPs'),
                subtitle: Text('leaves about ${s.resistanceAfter} resistance'),
                trailing: Text(s.atMs <= now ? 'Ready' : countdown(s.atMs - now), style: digits),
              ),
            ),
          ),
        TextButton(
          onPressed: () => openWeb(Uri.parse('https://politicsandwar.com/nation/war/timeline/war=${p.warId}')),
          child: const Text('Open war and attack'),
        ),
        const Text('The plan updates from the real result after you attack and refresh.',
            style: TextStyle(color: Colors.white54, fontSize: 12)),
      ]);

  Widget _who(Force f, Me me) {
    final odds = f.oddsOn(me);
    return Row(children: [
      Flag(f.flag, width: 46, height: 30),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(f.name, maxLines: 1, overflow: TextOverflow.ellipsis),
          Text('${f.alliance.isEmpty ? 'No alliance' : f.alliance} · ${f.score.round()}',
              maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white54, fontSize: 12)),
          Text('${f.soldiers.round()} / ${f.tanks.round()} / ${f.aircraft.round()} / ${f.ships.round()}',
              style: digits.copyWith(fontSize: 12)),
        ]),
      ),
      Text('${(odds.average * 100).round()}%',
          style: digits.copyWith(color: odds.average >= 0.5 ? danger : neon, fontSize: 16)),
    ]);
  }

  Widget _resistance(String label, int value, Color color) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          SizedBox(width: 48, child: Text(label)),
          Expanded(
            child: TweenAnimationBuilder<double>(
              tween: Tween(end: (value / 100).clamp(0, 1).toDouble()),
              duration: const Duration(milliseconds: 900),
              curve: Curves.easeOutCubic,
              builder: (_, v, __) => LinearProgressIndicator(
                  value: v, minHeight: 10, color: color, borderRadius: BorderRadius.circular(6)),
            ),
          ),
          SizedBox(width: 40, child: Text('$value', textAlign: TextAlign.end, style: digits)),
        ]),
      );
}

/// One-line status, also shown on Home.
class DefenceSummary extends StatelessWidget {
  const DefenceSummary({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final d = state.defence;
    if (d == null) return const SizedBox.shrink();
    final attacked = d.wars.isNotEmpty;
    final color = attacked ? danger : (d.threats.isEmpty ? neon : amber);
    return Panel(color: color.withValues(alpha: 0.5), children: [
      Row(children: [
        Icon(attacked ? Icons.warning_amber : Icons.verified_user_outlined, color: color, size: 32),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(attacked ? '${d.wars.length} attacking you' : 'No one is attacking you',
                style: Theme.of(context).textTheme.titleMedium),
            Text(
              '${d.openSlots} defence slots open · ${d.threats.length} hostiles in range'
              '${d.beigeTurns > 0 ? ' · beige ${d.beigeTurns} turns' : ''}',
              style: const TextStyle(color: Colors.white60, fontSize: 12),
            ),
          ]),
        ),
      ]),
    ]);
  }
}
