import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import '../widgets/radar.dart';
import '../widgets/target_card.dart';

class RadarScreen extends StatelessWidget {
  const RadarScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final targets = state.targets;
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
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 380),
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Radar(
                    targets: targets,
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
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                state.scannedOnce ? '${targets.length} targets locked' : 'Scanning the beige bloc…',
                style: text.titleSmall?.copyWith(color: neon),
              ),
            ),
          ),
          if (state.scannedOnce && targets.isEmpty)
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
            itemCount: targets.length,
            itemBuilder: (_, i) => Entrance(
              key: ValueKey(targets[i].id),
              index: i,
              child: TargetCard(state: state, target: targets[i]),
            ),
          ),
          const SliverToBoxAdapter(child: SizedBox(height: 16)),
        ],
      ),
    );
  }
}
