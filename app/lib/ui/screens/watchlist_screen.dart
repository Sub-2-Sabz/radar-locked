import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../widgets/motion.dart';
import '../widgets/add_target.dart';
import '../widgets/target_card.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final list = state.watch.values.toList()..sort((a, b) => a.exitUnix.compareTo(b.exitUnix));
    final mine = state.custom.where((t) => !state.isBlocked(t)).toList();
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 12, 8),
          child: Row(children: [
            Expanded(child: Text('My targets', style: Theme.of(context).textTheme.headlineSmall)),
            FilledButton.tonalIcon(
                onPressed: () => showAddTarget(context, state),
                icon: const Icon(Icons.add),
                label: const Text('Add')),
          ]),
        ),
        if (mine.isEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('Add any nation by name, leader name or ID.', style: TextStyle(color: Colors.white54)),
          ),
        for (final t in mine)
          Dismissible(
            key: ValueKey('mine-${t.id}'),
            onDismissed: (_) => state.removeCustom(t.id),
            child: TargetCard(state: state, target: t, heroFlag: !state.watch.containsKey(t.id)),
          ),
        if (mine.isNotEmpty)
          const Padding(
            padding: EdgeInsets.symmetric(horizontal: 20),
            child: Text('Swipe a card away to remove it.', style: TextStyle(color: Colors.white38, fontSize: 12)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Text('Watchlist', style: Theme.of(context).textTheme.headlineSmall),
        ),
        if (list.isEmpty)
          const Padding(
            padding: EdgeInsets.all(32),
            child: Column(children: [
              LockOn(child: Logo(size: 90)),
              SizedBox(height: 20),
              Text('Tap the bell on a target to get its alarms.', textAlign: TextAlign.center),
            ]),
          ),
        for (final (i, t) in list.indexed)
          Entrance(key: ValueKey(t.id), index: i, child: TargetCard(state: state, target: t)),
      ],
    );
  }
}
