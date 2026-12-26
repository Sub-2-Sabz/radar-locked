import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/insights.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/ambient.dart';
import '../widgets/bar_chart.dart';
import '../widgets/flag.dart';
import '../widgets/motion.dart';
import '../widgets/panel.dart';

/// My recent wars and earnings.
class StatsScreen extends StatefulWidget {
  const StatsScreen({super.key, required this.state});
  final AppState state;
  @override
  State<StatsScreen> createState() => _StatsScreenState();
}

class _StatsScreenState extends State<StatsScreen> {
  late Future<RaidStats> _stats = widget.state.raidStats();

  Future<void> _reload() async {
    final next = widget.state.raidStats();
    setState(() {
      _stats = next;
    });
    // Errors are shown by the builder below.
    try {
      await next;
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return RefreshIndicator(
      onRefresh: _reload,
      child: FutureBuilder<RaidStats>(
        future: _stats,
        builder: (context, snap) {
          final s = snap.data;
          return ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.only(bottom: 24),
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 8, 8),
                child: Row(children: [
                  Expanded(child: Text('My raids', style: text.headlineSmall)),
                  IconButton(onPressed: _reload, icon: const Icon(Icons.refresh)),
                ]),
              ),
              if (snap.connectionState != ConnectionState.done)
                const Skeleton(height: 130, count: 3)
              else if (s == null)
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: Text('${snap.error}', style: const TextStyle(color: danger)),
                )
              else if (s.entries.isEmpty)
                const Padding(
                  padding: EdgeInsets.all(32),
                  child: Text('No wars yet. Go lock on to someone.', textAlign: TextAlign.center),
                )
              else
                for (final (i, section) in _sections(context, s).indexed)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                    child: Entrance(index: i, child: section),
                  ),
            ],
          );
        },
      ),
    );
  }

  List<Widget> _sections(BuildContext context, RaidStats s) {
    final text = Theme.of(context).textTheme;
    final rate = s.winRate;
    final best = s.best;
    return [
      Panel(title: 'LAST ${s.entries.length} WARS', children: [
        Center(
          child: CountUp(
            value: s.looted,
            format: money,
            style: text.displaySmall?.merge(digits).copyWith(color: neon, fontWeight: FontWeight.w800),
          ),
        ),
        const Text('looted', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
          Column(children: [
            Ring(
              value: rate ?? 0,
              color: neon,
              child: Text(rate == null ? '–' : '${(rate * 100).round()}%'),
            ),
            const Text('Win rate'),
          ]),
          Column(children: [
            Text('${s.wins} W · ${s.losses} L', style: text.titleLarge?.merge(digits)),
            Text('${s.raids} declared', style: const TextStyle(color: Colors.white60)),
          ]),
        ]),
        const SizedBox(height: 12),
        StatRow('Taken from you', money(s.lost)),
        StatRow('Net', '${s.net < 0 ? '-' : ''}${money(s.net.abs())}',
            style: digits.copyWith(color: s.net < 0 ? danger : neon)),
      ]),
      Panel(title: 'LOOT BY DAY', children: [
        BarChart(bars: [
          for (final (day, value) in s.daily(widget.state.clock.now())) Bar('${day.month}/${day.day}', value),
        ]),
      ]),
      if (best != null)
        Panel(title: 'BIGGEST HAUL', children: [
          Row(children: [
            Flag(best.opponentFlag, width: 60, height: 40),
            const SizedBox(width: 12),
            Expanded(child: Text(best.opponent, style: text.titleMedium)),
            Text(money(best.gained), style: text.titleLarge?.merge(digits).copyWith(color: neon)),
          ]),
        ]),
      Panel(title: 'RECENT', children: [
        for (final w in s.entries.take(12))
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Flag(w.opponentFlag, width: 36, height: 24, radius: 5),
            title: Text(w.opponent, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(
                '${w.attacker ? 'You attacked' : 'They attacked'} · ${w.won == null ? 'no winner' : (w.won! ? 'won' : 'lost')}'),
            trailing: Text(money(w.gained), style: digits),
          ),
      ]),
    ];
  }
}
