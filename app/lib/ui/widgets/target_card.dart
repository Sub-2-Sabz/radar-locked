import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../format.dart';
import '../screens/detail_screen.dart';
import '../theme.dart';
import 'ambient.dart';
import 'flag.dart';
import 'motion.dart';

void openTarget(BuildContext context, AppState state, Target target) =>
    Navigator.of(context).push(smoothRoute<void>(DetailScreen(state: state, target: target)));

class TargetCard extends StatelessWidget {
  const TargetCard({super.key, required this.state, required this.target, this.heroFlag = true});
  final AppState state;
  final Target target;

  /// Off for a second copy of a target on one screen: Hero tags must be unique.
  final bool heroFlag;

  @override
  Widget build(BuildContext context) {
    final watched = state.watch.containsKey(target.id);
    final loot = target.lootFor(state.me);
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: 16, vertical: compact ? 3 : 5),
      child: PressScale(
        child: Material(
          color: panel,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(corners),
            side: BorderSide(color: watched ? amber.withValues(alpha: 0.7) : panelLine),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openTarget(context, state, target),
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, compact ? 6 : 12, 4, compact ? 6 : 12),
              child: Row(children: [
                Column(children: [
                  HeroMode(
                    enabled: heroFlag,
                    child: Hero(
                        tag: heroFlag ? 'flag-${target.id}' : 'next-${target.id}', child: Flag(target.flag, width: 52, height: 35)),
                  ),
                  const SizedBox(height: 6),
                  _Slots(target.slots),
                ]),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Text(target.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: text.titleMedium),
                    Text(
                      '${target.allianceLabel} · c${target.cities} · ${target.score.round()}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: text.bodySmall?.copyWith(color: Colors.white60),
                    ),
                    SizedBox(height: compact ? 2 : 6),
                    Text(money(loot), style: text.titleLarge?.merge(digits).copyWith(color: neon)),
                  ]),
                ),
                Ticking(
                  nowMs: state.clock.nowMs,
                  builder: (_, now) => Text(
                    target.vacation
                        ? 'Vacation'
                        : target.isOpen
                            ? 'Open now'
                            : '${target.unconfirmed ? '≈ ' : ''}${countdown(target.declareMs - now)}',
                    style: text.titleSmall?.merge(digits),
                  ),
                ),
                if (target.isOpen && !watched)
                  const SizedBox(width: 12)
                else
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
      ),
    );
  }
}

/// Three dots: filled ones are defensive war slots already taken.
class _Slots extends StatelessWidget {
  const _Slots(this.used);
  final int used;

  @override
  Widget build(BuildContext context) => Semantics(
        label: '$used of 3 defence slots used',
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 7,
              height: 7,
              margin: const EdgeInsets.symmetric(horizontal: 2),
              decoration: BoxDecoration(shape: BoxShape.circle, color: i < used ? amber : panelLine),
            ),
        ]),
      );
}
