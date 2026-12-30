import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/native.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/ambient.dart';
import '../widgets/motion.dart';
import '../widgets/radar.dart';
import '../widgets/target_card.dart';
import '../widgets/update_card.dart';
import '../widgets/warco_tip.dart';
import 'defence_screen.dart';

enum _Sort {
  soonest('Soonest'),
  richest('Richest'),
  odds('Best odds'),
  best('Best overall');

  const _Sort(this.label);
  final String label;
}

class RadarScreen extends StatefulWidget {
  const RadarScreen({super.key, required this.state});
  final AppState state;
  @override
  State<RadarScreen> createState() => _RadarScreenState();
}

class _RadarScreenState extends State<RadarScreen> {
  _Sort _sort = _Sort.richest;

  /// null shows everything; true only open nations; false only beiged ones.
  bool? _open;
  String _query = '';

  AppState get state => widget.state;

  double _odds(Target t) => state.me == null ? 0 : t.oddsAgainst(state.me!).average;

  List<Target> _shown() {
    final q = _query.trim().toLowerCase();
    final list = [
      for (final t in state.targets)
        if ((_open == null || t.isOpen == _open) &&
            (q.isEmpty ||
                t.name.toLowerCase().contains(q) ||
                t.leader.toLowerCase().contains(q) ||
                t.alliance.toLowerCase().contains(q)))
          t,
    ];
    double score(Target t) => switch (_sort) {
          _Sort.soonest => -t.exitUnix.toDouble(),
          _Sort.richest => t.lootFor(state.me) ?? 0,
          _Sort.odds => _odds(t),
          _Sort.best => Core.instance.rank(t.lootFor(state.me) ?? 0, _odds(t), t.inactiveDays(state.clock.now())),
        };
    final scores = {for (final t in list) t.id: score(t)};
    return list
      ..sort((a, b) {
        final first = scores[b.id]!.compareTo(scores[a.id]!);
        return first != 0 ? first : (b.loot ?? 0).compareTo(a.loot ?? 0);
      });
  }

  /// The slivers for one Home card. Order and visibility come from Customize.
  List<Widget> _card(BuildContext context, String card, List<Target> shown) {
    final text = Theme.of(context).textTheme;
    final targets = state.targets;
    Widget boxed(Widget child) =>
        SliverToBoxAdapter(child: Padding(padding: const EdgeInsets.fromLTRB(16, 8, 16, 0), child: child));
    switch (card) {
      case 'radar':
        return [
                SliverToBoxAdapter(
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 380),
                      child: Padding(
                        padding: const EdgeInsets.all(20),
                        child: Radar(
                          // Only the richest, so the dial stays readable.
                          targets: ([...targets]..sort((a, b) => (b.loot ?? 0).compareTo(a.loot ?? 0))).take(60).toList(),
                          watched: state.watch.keys.toSet(),
                          nowMs: state.clock.nowMs,
                          hoursAhead: state.settings.hoursAhead,
                          scanning: state.loading,
                          onTap: (t) => openTarget(context, state, t),
                        ),
                      ),
                    ),
                  ),
                ),
        ];
      case 'next':
        final waiting = state.watch.values.where((t) => !state.isBlocked(t)).toList()
          ..sort((a, b) => a.exitUnix.compareTo(b.exitUnix));
        if (waiting.isEmpty) return const [];
        return [
          SliverToBoxAdapter(child: TargetCard(state: state, target: waiting.first, heroFlag: false)),
        ];
      case 'defence':
        return [boxed(DefenceSummary(state: state))];
      case 'warco':
        return [
          boxed(WarcoTip(
              state: state,
              cacheKey: 'home',
              question: 'Give me the single most useful suggestion about my radar or defence right now.')),
        ];
      default:
        return [
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
                    child: Text(
                      state.scannedOnce ? '${targets.length} targets locked' : 'Scanning…',
                      style: text.titleSmall?.copyWith(color: neon),
                    ),
                  ),
                ),
                if (state.scannedOnce || targets.isNotEmpty)
                  SliverToBoxAdapter(
                    child: Column(children: [
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: TextFormField(
                          initialValue: _query,
                          onChanged: (v) => setState(() => _query = v),
                          decoration: const InputDecoration(
                              isDense: true, prefixIcon: Icon(Icons.search), hintText: 'Nation, leader or alliance'),
                        ),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                        child: Row(children: [
                          for (final (label, value) in const [('All', null), ('Open now', true), ('Beige', false)])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(label),
                                selected: _open == value,
                                onSelected: (_) => setState(() => _open = value),
                              ),
                            ),
                          for (final min in const [0.0, 1e6, 5e6, 10e6, 25e6])
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ActionChip(
                                label: Text(min == 0 ? 'Any loot' : '${money(min)}+'),
                                side: state.settings.minLoot == min ? BorderSide(color: neon) : null,
                                onPressed: () => state.saveSettings(state.settings.copy()..minLoot = min),
                              ),
                            ),
                        ]),
                      ),
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
                        child: Row(children: [
                          for (final sort in _Sort.values)
                            Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(sort.label),
                                selected: _sort == sort,
                                onSelected: (_) => setState(() => _sort = sort),
                              ),
                            ),
                        ]),
                      ),
                    ]),
                  ),
                if (!state.scannedOnce && state.loading) const SliverToBoxAdapter(child: Skeleton()),
                if (state.scannedOnce && shown.isEmpty)
                  const SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Nothing matches right now. Lower the minimum loot or look further ahead in Settings.',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  ),
                SliverList.builder(
                  itemCount: shown.length,
                  itemBuilder: (_, i) => Entrance(
                    key: ValueKey('${_sort.name}-${shown[i].id}'),
                    index: i,
                    child: TargetCard(state: state, target: shown[i]),
                  ),
                ),
        ];
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final shown = _shown();
    return RefreshIndicator(
      onRefresh: state.refresh,
      child: CustomScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 0),
              child: Row(children: [
                const Logo(size: 40),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text('Radar Locked', style: text.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                    Ticking(
                      nowMs: state.clock.nowMs,
                      builder: (_, now) {
                        final next = (now ~/ 7200000 + 1) * 7200000;
                        return Text('Next turn in ${countdown(next - now)}',
                            style: text.bodySmall?.merge(digits).copyWith(color: Colors.white60));
                      },
                    ),
                  ]),
                ),
                IconButton(
                    tooltip: 'Scan now',
                    onPressed: state.loading ? null : state.refresh,
                    icon: const Icon(Icons.refresh)),
              ]),
            ),
          ),
          SliverToBoxAdapter(
            child: AnimatedOpacity(
              opacity: state.loading ? 1 : 0,
              duration: const Duration(milliseconds: 300),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: TweenAnimationBuilder<double>(
                  tween: Tween(end: state.progress),
                  duration: const Duration(milliseconds: 400),
                  builder: (_, v, __) =>
                      LinearProgressIndicator(value: v, minHeight: 3, borderRadius: BorderRadius.circular(3)),
                ),
              ),
            ),
          ),
          if (state.error != null)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                child: Text(state.error!, style: const TextStyle(color: danger)),
              ),
            ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
              child: UpdateCard(state: state),
            ),
          ),
          for (final card in state.settings.home) ..._card(context, card, shown),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}
