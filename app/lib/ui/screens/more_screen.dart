import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import '../widgets/page.dart';
import '../widgets/panel.dart';
import '../widgets/update_card.dart';
import 'about_screen.dart';
import 'customize_screen.dart';
import 'dnr_screen.dart';
import 'library_screen.dart';
import 'settings_screen.dart';
import 'stats_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key, required this.state});
  final AppState state;

  @override
  Widget build(BuildContext context) {
    final items = <(IconData, String, String, Widget Function())>[
      (Icons.bar_chart, 'My raids', 'Loot, win rate and history', () => StatsScreen(state: state)),
      (Icons.shield_outlined, 'Do not raid', 'Protected nations and alliances', () => DnrScreen(state: state)),
      (Icons.palette_outlined, 'Customize', 'Colours, motion, layout, sounds', () => CustomizeScreen(state: state)),
      (Icons.bookmarks_outlined, 'Presets and notes', 'Saved filters, notes, backup', () => LibraryScreen(state: state)),
      (Icons.tune, 'Settings', 'Targets, alarms, Discord, defence', () => SettingsScreen(state: state)),
      (Icons.info_outline, 'Updates and about', 'Version and changelog', () => AboutScreen(state: state)),
    ];
    return ListView(padding: const EdgeInsets.only(bottom: 24), children: [
      const Heading('More'),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: UpdateCard(state: state)),
      for (final (i, (icon, title, subtitle, page)) in items.indexed)
        Entrance(
          index: i,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Panel(children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(icon, color: neon),
                title: Text(title),
                subtitle: Text(subtitle),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => openPage(context, (_) => page()),
              ),
            ]),
          ),
        ),
    ]);
  }
}
