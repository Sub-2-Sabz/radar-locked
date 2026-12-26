import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../widgets/ambient.dart';
import 'dnr_screen.dart';
import 'radar_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';
import 'watchlist_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key, required this.state});
  final AppState state;
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {

  static const _tabs = [
    (Icons.radar, 'Radar'),
    (Icons.notifications_active_outlined, 'Watchlist'),
    (Icons.bar_chart, 'Stats'),
    (Icons.shield_outlined, 'No raid'),
    (Icons.tune, 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState lifecycle) {
    if (lifecycle == AppLifecycleState.resumed) {
      widget.state.clock.sync().then((_) => widget.state.refresh());
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final index = state.tab;
    final page = switch (index) {
      0 => RadarScreen(state: state),
      1 => WatchlistScreen(state: state),
      2 => StatsScreen(state: state),
      3 => DnrScreen(state: state),
      _ => SettingsScreen(state: state),
    };
    final body = SafeArea(
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 380),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, a) => FadeTransition(
          opacity: a,
          child: SlideTransition(
            position: Tween(begin: const Offset(0, 0.03), end: Offset.zero).animate(a),
            child: child,
          ),
        ),
        child: KeyedSubtree(key: ValueKey(index), child: page),
      ),
    );
    void select(int i) => setState(() => state.tab = i);
    return LayoutBuilder(builder: (context, box) {
      if (box.maxWidth >= 720) {
        return Scaffold(
          body: Row(children: [
            NavigationRail(
              selectedIndex: index,
              onDestinationSelected: select,
              labelType: NavigationRailLabelType.all,
              destinations: [
                for (final (icon, label) in _tabs) NavigationRailDestination(icon: Icon(icon), label: Text(label)),
              ],
            ),
            Expanded(
              child: Ambient(
                child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 760), child: body)),
              ),
            ),
          ]),
        );
      }
      return Scaffold(
        body: Ambient(child: body),
        bottomNavigationBar: NavigationBar(
          selectedIndex: index,
          onDestinationSelected: select,
          destinations: [for (final (icon, label) in _tabs) NavigationDestination(icon: Icon(icon), label: label)],
        ),
      );
    });
  }
}
