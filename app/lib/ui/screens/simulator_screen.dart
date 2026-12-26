import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/native.dart';
import '../../data/models.dart';
import '../theme.dart';
import '../widgets/ambient.dart';
import '../widgets/motion.dart';
import '../widgets/panel.dart';

const _names = ['Ground', 'Air', 'Naval'];
const _cost = [3, 4, 4];
const _damage = [
  [0, 4, 7, 10],
  [0, 6, 9, 12],
  [0, 8, 11, 14],
];
const _results = ['Failure', 'Pyrrhic', 'Moderate', 'Immense'];

/// Try different forces against a target and see the chance of beiging them.
class SimulatorScreen extends StatefulWidget {
  const SimulatorScreen({super.key, required this.state, required this.target});
  final AppState state;
  final Target target;
  @override
  State<SimulatorScreen> createState() => _SimulatorScreenState();
}

class _SimulatorScreenState extends State<SimulatorScreen> {
  late double _soldiers = widget.state.me?.soldiers ?? 0;
  late double _tanks = widget.state.me?.tanks ?? 0;
  late double _aircraft = widget.state.me?.aircraft ?? 0;
  late double _ships = widget.state.me?.ships ?? 0;
  double _maps = 30;
  final _random = math.Random();
  List<(int, int, int)> _run = []; // attack, result, resistance left

  List<double> get _odds {
    final core = Core.instance;
    final t = widget.target;
    return [
      core.winChance(core.groundStrength(_soldiers, _tanks, 0),
          core.groundStrength(t.soldiers.toDouble(), t.tanks.toDouble(), t.population.toDouble())),
      core.winChance(core.airStrength(_aircraft), core.airStrength(t.aircraft.toDouble())),
      core.winChance(core.navalStrength(_ships), core.navalStrength(t.ships.toDouble())),
    ];
  }

  /// One random war, always using the best next attack.
  void _fight() {
    final core = Core.instance;
    final p = _odds;
    var maps = _maps.round(), resistance = 100;
    final run = <(int, int, int)>[];
    while (resistance > 0) {
      final move = core.beigeMove(p[0], p[1], p[2], maps, resistance);
      if (move > 2) break;
      var wins = 0;
      for (var i = 0; i < 3; i++) {
        // Each roll is won with the computed chance.
        if (_random.nextDouble() < p[move]) wins++;
      }
      maps -= _cost[move];
      resistance = math.max(0, resistance - _damage[move][wins]);
      run.add((move, wins, resistance));
    }
    setState(() => _run = run);
  }

  Widget _unit(String label, double value, double max, void Function(double) set) {
    final top = math.max(max, math.max(value, 10.0));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      StatRow(label, '${value.round()}'),
      Slider(
        value: value.clamp(0, top).toDouble(),
        max: top,
        onChanged: (v) => setState(() {
          set(v.roundToDouble());
          _run = [];
        }),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final core = Core.instance;
    final text = Theme.of(context).textTheme;
    final t = widget.target;
    final me = widget.state.me;
    final p = _odds;
    final maps = _maps.round();
    final chance = core.beigeChance(p[0], p[1], p[2], maps, 100);
    final move = core.beigeMove(p[0], p[1], p[2], maps, 100);
    final left = _run.isEmpty ? 100 : _run.last.$3;

    double cap(double mine, int theirs) => math.max(mine, theirs.toDouble()) * 2;

    return Scaffold(
      appBar: AppBar(title: Text('Simulator · ${t.name}')),
      body: Ambient(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560),
            child: ListView(padding: const EdgeInsets.all(16), children: [
              Panel(children: [
                Center(
                  child: Ring(
                    size: 140,
                    width: 10,
                    value: chance,
                    color: chance >= 0.6 ? neon : (chance >= 0.3 ? amber : danger),
                    child: CountUp(value: chance * 100, format: (v) => '${v.round()}%', style: text.headlineMedium),
                  ),
                ),
                const SizedBox(height: 8),
                Text('chance to beige them with $maps MAPs', textAlign: TextAlign.center),
                Text(move > 2 ? 'No attack can do it.' : 'Best first attack: ${_names[move]}',
                    textAlign: TextAlign.center, style: TextStyle(color: neon)),
                Slider(
                  value: _maps,
                  min: 6,
                  max: 60,
                  divisions: 54,
                  label: '$maps MAPs',
                  onChanged: (v) => setState(() {
                    _maps = v;
                    _run = [];
                  }),
                ),
              ]),
              const SizedBox(height: 12),
              Panel(title: 'ONE ATTACK', children: [
                for (var k = 0; k < 3; k++) ...[
                  StatRow(_names[k], '${(p[k] * 100).round()}% per roll'),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 12,
                      child: Row(children: [
                        for (var w = 0; w < 4; w++)
                          Expanded(
                            flex: math.max(1, (core.outcome(p[k], w) * 1000).round()),
                            child: ColoredBox(color: [danger, amber, neon.withValues(alpha: 0.55), neon][w]),
                          ),
                      ]),
                    ),
                  ),
                  Text(
                    [for (var w = 3; w >= 0; w--) '${_results[w]} ${(core.outcome(p[k], w) * 100).round()}%']
                        .join(' · '),
                    style: text.bodySmall?.copyWith(color: Colors.white54),
                  ),
                  const SizedBox(height: 8),
                ],
              ]),
              const SizedBox(height: 12),
              Panel(title: 'YOUR FORCES', children: [
                _unit('Soldiers', _soldiers, cap(me?.soldiers ?? 0, t.soldiers), (v) => _soldiers = v),
                _unit('Tanks', _tanks, cap(me?.tanks ?? 0, t.tanks), (v) => _tanks = v),
                _unit('Aircraft', _aircraft, cap(me?.aircraft ?? 0, t.aircraft), (v) => _aircraft = v),
                _unit('Ships', _ships, cap(me?.ships ?? 0, t.ships), (v) => _ships = v),
              ]),
              const SizedBox(height: 12),
              Panel(title: 'PLAY IT OUT', children: [
                TweenAnimationBuilder<double>(
                  tween: Tween(end: left / 100),
                  duration: const Duration(milliseconds: 900),
                  curve: Curves.easeInOutCubic,
                  builder: (_, v, __) => LinearProgressIndicator(
                    value: v,
                    minHeight: 16,
                    borderRadius: BorderRadius.circular(8),
                    color: left == 0 ? danger : neon,
                  ),
                ),
                const SizedBox(height: 6),
                Text(left == 0 ? 'BEIGED' : '$left resistance left', textAlign: TextAlign.center),
                for (final (i, (kind, wins, rest)) in _run.indexed)
                  Entrance(
                    key: ValueKey('${identityHashCode(_run)}-$i'),
                    index: math.min(i, 8),
                    child: StatRow('${_names[kind]} · ${_results[wins]}', '$rest left'),
                  ),
                const SizedBox(height: 8),
                FilledButton.icon(onPressed: _fight, icon: const Icon(Icons.casino_outlined), label: const Text('Fight')),
              ]),
              const SizedBox(height: 8),
              Text('Ignores unit losses, fortify and air or ground control, so real wars will differ.',
                  style: text.bodySmall?.copyWith(color: Colors.white54)),
            ]),
          ),
        ),
      ),
    );
  }
}
