import 'package:flutter/material.dart';

import 'app_state.dart';
import 'data/store.dart';
import 'ui/screens/onboarding.dart';
import 'ui/screens/shell.dart';
import 'ui/theme.dart';
import 'ui/widgets/motion.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final state = AppState(await Store.open());
  final starting = state.init();
  runApp(RadarLockedApp(state: state, starting: starting));
}

class RadarLockedApp extends StatelessWidget {
  const RadarLockedApp({super.key, required this.state, required this.starting});
  final AppState state;
  final Future<void> starting;

  @override
  Widget build(BuildContext context) {
    // Rebuilds on every change, so a new accent colour reaches every screen.
    return ListenableBuilder(
      listenable: state,
      builder: (context, _) => MaterialApp(
        title: 'Radar Locked',
        debugShowCheckedModeBanner: false,
        theme: radarTheme(),
        // Text size and animation level apply to every screen from here.
        builder: (context, child) {
          final media = MediaQuery.of(context);
          return MediaQuery(
            data: media.copyWith(
              textScaler: TextScaler.linear(media.textScaler.scale(1) * state.settings.textScale),
              disableAnimations: media.disableAnimations || state.settings.animation == 'off',
            ),
            child: child!,
          );
        },
        home: FutureBuilder<void>(
          future: starting,
          builder: (context, snapshot) {
            final Widget page;
            if (snapshot.connectionState != ConnectionState.done && !state.hasKey) {
              page = const Scaffold(body: Center(child: Logo(size: 160)));
            } else if (!state.hasKey) {
              page = Onboarding(state: state);
            } else {
              page = Shell(state: state);
            }
            return AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              switchInCurve: Curves.easeOutCubic,
              child: KeyedSubtree(key: ValueKey(page.runtimeType), child: page),
            );
          },
        ),
      ),
    );
  }
}
