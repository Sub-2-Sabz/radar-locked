import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../format.dart';
import '../screens/detail_screen.dart';
import '../theme.dart';
import 'motion.dart';

void openTarget(BuildContext context, AppState state, Target target) =>
    Navigator.of(context).push(smoothRoute<void>(DetailScreen(state: state, target: target)));

class TargetCard extends StatelessWidget {
  const TargetCard({super.key, required this.state, required this.target});
  final AppState state;
  final Target target;

  @override
  Widget build(BuildContext context) {
    final watched = state.watch.containsKey(target.id);
    final loot = target.lootFor(state.me);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
      child: Material(
        color: panel,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: watched ? amber.withValues(alpha: 0.7) : panelLine),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openTarget(context, state, target),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 12),
            child: Row(children: [
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text(target.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                  Text(
                    '${target.allianceLabel} · c${target.cities} · ${target.score.round()} score',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: text.bodySmall?.copyWith(color: Colors.white60),
                  ),
                  const SizedBox(height: 6),
                  Text(money(loot), style: text.titleLarge?.merge(digits).copyWith(color: neon)),
                ]),
              ),
              Ticking(
                nowMs: state.clock.nowMs,
                builder: (_, now) => Text(
                  '${target.unconfirmed ? '≈ ' : ''}${countdown(target.declareMs - now)}',
                  style: text.titleMedium?.merge(digits),
                ),
              ),
              IconButton(
                tooltip: watched ? 'Remove alarm' : 'Set alarm',
                onPressed: () => state.toggleWatch(target),
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 350),
                  transitionBuilder: (child, a) => ScaleTransition(
                    scale: CurvedAnimation(parent: a, curve: Curves.easeOutBack),
                    child: child,
                  ),
                  child: Icon(watched ? Icons.notifications_active : Icons.notifications_none,
                      key: ValueKey(watched), color: watched ? amber : null),
                ),
              ),
            ]),
          ),
        ),
      ),
    );
  }
}
