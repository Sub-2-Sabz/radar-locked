import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_state.dart';
import '../../data/insights.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/ambient.dart';
import '../widgets/bar_chart.dart';
import '../widgets/flag.dart';
import '../widgets/motion.dart';
import '../widgets/panel.dart';
import '../widgets/warco_tip.dart';
import 'simulator_screen.dart';
import 'snipe_screen.dart';
import 'super_lock_screen.dart';

Future<void> openWeb(Uri url) => launchUrl(url, mode: LaunchMode.externalApplication);

class DetailScreen extends StatefulWidget {
  const DetailScreen({super.key, required this.state, required this.target});
  final AppState state;
  final Target target;
  @override
  State<DetailScreen> createState() => _DetailScreenState();
}

class _DetailScreenState extends State<DetailScreen> {
  late Future<Profile> _profile = widget.state.profile(widget.target.id);

  @override
  Widget build(BuildContext context) => ListenableBuilder(listenable: widget.state, builder: (context, _) => _page());

  void _toast(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  void _go(Widget page) => Navigator.of(context).push(smoothRoute<void>(page));

  Widget _page() {
    final state = widget.state;
    final t = state.watch[widget.target.id] ?? widget.target;
    final me = state.me;
    final text = Theme.of(context).textTheme;
    final watched = state.watch.containsKey(t.id);
    final odds = me == null ? null : t.oddsAgainst(me);
    final blocked = state.isBlocked(t);

    final sections = <Widget>[
      Column(children: [
        LockOn(
          size: 130,
          child: Ring(
            size: 100,
            value: odds?.average ?? 0,
            color: neon,
            child: Text(odds == null ? '–' : '${(odds.average * 100).round()}%', style: text.headlineSmall),
          ),
        ),
        CountUp(
          value: t.lootFor(me) ?? 0,
          format: (v) => t.loot == null ? 'Unknown loot' : money(v),
          style: text.displaySmall?.merge(digits).copyWith(color: neon, fontWeight: FontWeight.w800),
        ),
        Text(t.loot == null ? 'no defeat on record' : 'estimate · ${t.confidenceLabel} confidence',
            style: text.bodySmall?.copyWith(color: Colors.white54)),
      ]),
      Panel(children: [
        Ticking(
          nowMs: state.clock.nowMs,
          builder: (_, now) => StatRow('Declare in', t.isOpen ? 'Open now' : countdown(t.declareMs - now),
              style: text.titleLarge?.merge(digits)),
        ),
        if (!t.isOpen) StatRow('Declare at', clockTime(t.declareMs)),
        StatRow('Inactive', '${t.inactiveDays(state.clock.now()).toStringAsFixed(1)} days'),
        StatRow('Defence slots used', '${t.slots} of 3'),
        if (t.unconfirmed)
          const Text('The turn just changed, so this time may move. Rescan in a few minutes.',
              style: TextStyle(color: amber)),
        if (blocked) const Text('On your do-not-raid list.', style: TextStyle(color: danger)),
      ]),
      FilledButton.icon(
        style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(56)),
        onPressed: blocked ? null : () => _go(SuperLockScreen(state: state, target: t)),
        icon: const Icon(Icons.gps_fixed),
        label: const Text('SUPER LOCK'),
      ),
      if (t.isOpen)
        FilledButton.tonalIcon(
          onPressed: blocked ? null : () => openWeb(t.declareUrl),
          icon: const Icon(Icons.open_in_new),
          label: const Text('Open declare page'),
        )
      else
        Row(children: [
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: () => state.toggleWatch(t),
            icon: Icon(watched ? Icons.notifications_off_outlined : Icons.notifications_active_outlined),
            label: Text(watched ? 'Remove alarm' : 'Set alarm'),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: FilledButton.tonalIcon(
            onPressed: blocked ? null : () => _go(SnipeScreen(state: state, target: t)),
            icon: const Icon(Icons.timer_outlined),
            label: const Text('Snipe mode'),
          ),
        ),
      ]),
      WarcoTip(
        state: state,
        cacheKey: 'target-${t.id}-${t.exitUnix}',
        question: 'Should I hit nation id ${t.id}, and how?',
      ),
      _Notes(state: state, id: t.id),
      if (odds != null)
        Panel(title: 'MILITARY', children: [
          Row(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
            _gauge('Ground', odds.ground),
            _gauge('Air', odds.air),
            _gauge('Naval', odds.naval),
          ]),
          const SizedBox(height: 8),
          StatRow('Soldiers', '${t.soldiers}'),
          StatRow('Tanks', '${t.tanks}'),
          StatRow('Aircraft', '${t.aircraft}'),
          StatRow('Ships', '${t.ships}'),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: () => _go(SimulatorScreen(state: state, target: t)),
            icon: const Icon(Icons.science_outlined),
            label: const Text('Battle simulator'),
          ),
        ]),
      FutureBuilder<Profile>(
        future: _profile,
        builder: (context, snap) => AnimatedSwitcher(
          duration: const Duration(milliseconds: 500),
          child: snap.hasData
              ? _ProfileView(snap.data!, key: const ValueKey('profile'))
              : snap.hasError && snap.connectionState == ConnectionState.done
                  ? Panel(key: const ValueKey('error'), children: [
                      Text('${snap.error}', style: const TextStyle(color: danger)),
                      TextButton(
                        onPressed: () => setState(() {
                          _profile = state.profile(t.id);
                        }),
                        child: const Text('Try again'),
                      ),
                    ])
                  : const Skeleton(key: ValueKey('loading'), height: 120, count: 2),
        ),
      ),
      Wrap(alignment: WrapAlignment.center, spacing: 8, runSpacing: 8, children: [
        OutlinedButton(onPressed: () => openWeb(t.nationUrl), child: const Text('Nation page')),
        OutlinedButton(
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: state.settings.note));
            if (mounted) _toast('War note copied');
          },
          child: const Text('Copy war note'),
        ),
        if (state.webhook.isNotEmpty && !blocked)
          OutlinedButton(
            onPressed: () async {
              final ok = await state.sendToDiscord(t);
              if (mounted) _toast(ok ? 'Sent to Discord' : 'Discord refused it. Check the webhook.');
            },
            child: const Text('Send to Discord'),
          ),
      ]),
    ];

    return Scaffold(
      body: Ambient(
        child: CustomScrollView(slivers: [
          SliverAppBar(
            expandedHeight: 230,
            pinned: true,
            backgroundColor: panel,
            flexibleSpace: FlexibleSpaceBar(
              titlePadding: const EdgeInsets.fromLTRB(56, 0, 16, 14),
              title: Text(t.name, maxLines: 1, overflow: TextOverflow.ellipsis),
              background: _Header(target: t),
            ),
          ),
          SliverToBoxAdapter(
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 560),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 32),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    for (final (i, section) in sections.indexed)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: Entrance(index: i, child: section),
                      ),
                  ]),
                ),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _gauge(String label, double value) => Column(children: [
        Ring(
          size: 72,
          width: 5,
          value: value,
          color: value >= 0.6 ? neon : (value >= 0.35 ? amber : danger),
          child: Text('${(value * 100).round()}%'),
        ),
        Text(label),
      ]);
}

/// Your own note and tags for this nation.
class _Notes extends StatefulWidget {
  const _Notes({required this.state, required this.id});
  final AppState state;
  final int id;
  @override
  State<_Notes> createState() => _NotesState();
}

class _NotesState extends State<_Notes> {
  static const _tags = ['farm', 'risky', 'revenge', 'skip'];
  late final _text = TextEditingController(text: widget.state.notes[widget.id]?.text ?? '');

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tags = widget.state.notes[widget.id]?.tags ?? const <String>[];
    return Panel(title: 'MY NOTES', children: [
      TextField(
        controller: _text,
        minLines: 1,
        maxLines: 3,
        decoration: const InputDecoration(hintText: 'Saved as you type', isDense: true),
        onChanged: (v) => widget.state.setNote(widget.id, text: v),
      ),
      const SizedBox(height: 8),
      Wrap(spacing: 8, children: [
        for (final tag in _tags)
          FilterChip(
            label: Text(tag),
            selected: tags.contains(tag),
            onSelected: (on) => widget.state.setNote(widget.id, tags: [
              ...tags.where((t) => t != tag),
              if (on) tag,
            ]),
          ),
      ]),
    ]);
  }
}

/// Their flag as a blurred backdrop, with the flag itself on top.
class _Header extends StatelessWidget {
  const _Header({required this.target});
  final Target target;

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 22, sigmaY: 22, tileMode: TileMode.clamp),
          child: Flag(target.flag, width: double.infinity, height: double.infinity, radius: 0),
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.black.withValues(alpha: 0.35), Colors.black.withValues(alpha: 0.85)],
            ),
          ),
        ),
        Align(
          alignment: const Alignment(0, -0.15),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Hero(tag: 'flag-${target.id}', child: Flag(target.flag, width: 150, height: 100, radius: 14)),
            const SizedBox(height: 8),
            Text('${target.leader} · ${target.allianceLabel}', style: const TextStyle(color: Colors.white70)),
          ]),
        ),
      ]);
}

class _ProfileView extends StatelessWidget {
  const _ProfileView(this.p, {super.key});
  final Profile p;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    String day(String key) => p.text(key).split('T').first.split(' ').first;
    final rank = asRank(p.alliance['rank']);
    final history = p.wars.take(10).toList().reversed.toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (p.allianceId != 0) ...[
        Panel(title: 'ALLIANCE', children: [
          Row(children: [
            Flag(p.allianceText('flag'), width: 72, height: 48),
            const SizedBox(width: 12),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(p.allianceText('name'), style: text.titleMedium),
                Text(
                  [
                    if (p.allianceText('acronym').isNotEmpty) p.allianceText('acronym'),
                    if (rank.isNotEmpty) rank,
                    p.label('alliance_position'),
                  ].join(' · '),
                  style: text.bodySmall?.copyWith(color: Colors.white60),
                ),
              ]),
            ),
          ]),
          const SizedBox(height: 8),
          StatRow('Alliance score', money(double.tryParse(p.allianceText('score'))).replaceAll(r'$', '')),
          StatRow('Average member', money(double.tryParse(p.allianceText('average_score'))).replaceAll(r'$', '')),
          if (p.treaties.isEmpty)
            const Text('No treaties on record.', style: TextStyle(color: Colors.white54))
          else
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final treaty in p.treaties) Chip(label: Text('${treaty.type} · ${treaty.partner}')),
            ]),
          Wrap(spacing: 8, children: [
            TextButton(
              onPressed: () => openWeb(Uri.parse('https://politicsandwar.com/alliance/id=${p.allianceId}')),
              child: const Text('Alliance page'),
            ),
            for (final (label, key) in const [('Forum', 'forum_link'), ('Wiki', 'wiki_link'), ('Discord', 'discord_link')])
              if (p.allianceText(key).startsWith('https://'))
                TextButton(onPressed: () => openWeb(Uri.parse(p.allianceText(key))), child: Text(label)),
          ]),
        ]),
        const SizedBox(height: 14),
      ],
      Panel(title: 'BACKGROUND', children: [
        StatRow('Leader', p.text('leader_name')),
        StatRow('Continent', p.text('continent').toUpperCase()),
        StatRow('Government', p.label('government_type')),
        StatRow('War policy', p.label('war_policy')),
        StatRow('Domestic policy', p.label('domestic_policy')),
        StatRow('Economic / social', '${p.label('economic_policy')} / ${p.label('social_policy')}'),
        StatRow('Founded', day('date')),
        StatRow('Last seen', day('last_active')),
        StatRow('Population', '${p.number('population')}'),
        StatRow('Projects', '${p.number('projects')}'),
        StatRow('Missiles / nukes', '${p.number('missiles')} / ${p.number('nukes')}'),
        StatRow('Wars won / lost', '${p.number('wars_won')} / ${p.number('wars_lost')}'),
      ]),
      const SizedBox(height: 14),
      Panel(title: 'WAR HISTORY', children: [
        BarChart(bars: [
          for (final w in history)
            Bar('${w.date.month}/${w.date.day}', w.lost, detail: 'taken by ${w.opponent}'),
        ]),
        const SizedBox(height: 8),
        for (final w in p.wars.take(5))
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: Flag(w.opponentFlag, width: 36, height: 24, radius: 5),
            title: Text(w.opponent, maxLines: 1, overflow: TextOverflow.ellipsis),
            subtitle: Text(w.won == null ? 'No winner' : (w.won! ? 'They won' : 'They lost')),
            trailing: Text(money(w.lost), style: digits),
          ),
      ]),
    ]);
  }

  static String asRank(Object? v) {
    final rank = int.tryParse('${v ?? ''}') ?? 0;
    return rank > 0 ? 'rank #$rank' : '';
  }
}
