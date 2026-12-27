import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../../app_state.dart';
import '../../version.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import '../widgets/panel.dart';
import '../widgets/update_card.dart';
import 'detail_screen.dart';

/// Version, updates and the changelog.
class AboutScreen extends StatefulWidget {
  const AboutScreen({super.key, required this.state});
  final AppState state;
  @override
  State<AboutScreen> createState() => _AboutScreenState();
}

class _AboutScreenState extends State<AboutScreen> {
  late final Future<String> _log = rootBundle.loadString('assets/CHANGELOG.md');

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: widget.state, builder: (context, _) => _page(context));

  Widget _page(BuildContext context) {
    final state = widget.state;
    final text = Theme.of(context).textTheme;
    return ListView(padding: const EdgeInsets.fromLTRB(16, 0, 16, 32), children: [
      const Center(child: LockOn(size: 150, child: Logo(size: 110))),
      Text('Radar Locked', textAlign: TextAlign.center, style: text.headlineSmall),
      const Text('Version $appVersion', textAlign: TextAlign.center, style: TextStyle(color: Colors.white54)),
      const SizedBox(height: 16),
      UpdateCard(state: state),
      const SizedBox(height: 8),
      FilledButton.tonal(onPressed: state.checkForUpdate, child: const Text('Check for updates')),
      if (state.updateStatus != null && state.update == null)
        Text(state.updateStatus!, textAlign: TextAlign.center),
      SwitchListTile(
        title: const Text('Check for updates at start'),
        value: state.settings.autoUpdate,
        onChanged: (v) {
          state.settings.autoUpdate = v;
          state.saveQuietly();
        },
      ),
      Panel(title: 'WHAT IS NEW', children: [
        FutureBuilder<String>(
          future: _log,
          builder: (context, snap) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            for (final line in (snap.data ?? '').split('\n'))
              if (line.startsWith('## '))
                Padding(
                  padding: const EdgeInsets.only(top: 10, bottom: 4),
                  child: Text(line.substring(3), style: text.titleMedium?.copyWith(color: neon)),
                )
              else if (line.startsWith('### '))
                Text(line.substring(4), style: text.titleSmall)
              else if (line.startsWith('- '))
                Text('•  ${line.substring(2)}'),
          ]),
        ),
      ]),
      const SizedBox(height: 8),
      TextButton(
          onPressed: () => openWeb(Uri.https('github.com', '/$repoSlug')), child: const Text('Source code')),
      TextButton(
        onPressed: () =>
            showLicensePage(context: context, applicationName: 'Radar Locked', applicationVersion: appVersion),
        child: const Text('Open-source licences'),
      ),
    ]);
  }
}
