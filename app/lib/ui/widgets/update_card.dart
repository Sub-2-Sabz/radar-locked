import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../screens/detail_screen.dart';
import '../theme.dart';
import 'panel.dart';

/// Shown when a newer release exists.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final release = state.update;
    if (release == null) return const SizedBox.shrink();
    final progress = state.updateProgress;
    return Panel(color: neon, children: [
      Text('Version ${release.version} is ready', style: Theme.of(context).textTheme.titleMedium),
      if (release.notes.trim().isNotEmpty)
        Text(release.notes.trim(), maxLines: 5, overflow: TextOverflow.ellipsis,
            style: const TextStyle(color: Colors.white60)),
      const SizedBox(height: 8),
      if (progress != null) ...[
        LinearProgressIndicator(value: progress, minHeight: 8, borderRadius: BorderRadius.circular(6)),
        const SizedBox(height: 4),
        Text('Downloading ${(progress * 100).round()}%', textAlign: TextAlign.center),
      ] else if (release.asset != null)
        FilledButton.icon(
            onPressed: state.installUpdate, icon: const Icon(Icons.system_update), label: const Text('Update'))
      else
        FilledButton(onPressed: () => openWeb(release.url), child: const Text('Open release page')),
      if (state.updateStatus != null) Text(state.updateStatus!, style: const TextStyle(color: amber)),
    ]);
  }
}
