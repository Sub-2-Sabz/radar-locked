import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../widgets/motion.dart';
import '../widgets/target_card.dart';

class WatchlistScreen extends StatelessWidget {
  const WatchlistScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final list = state.watch.values.toList()..sort((a, b) => a.exitUnix.compareTo(b.exitUnix));
    return ListView(
      padding: const EdgeInsets.only(bottom: 16),
      children: [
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
