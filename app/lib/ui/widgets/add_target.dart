import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../../core/native.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../theme.dart';
import 'flag.dart';

/// Bottom sheet to add a nation by name, leader name or ID.
Future<void> showAddTarget(BuildContext context, AppState state) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) => _AddTarget(state: state),
    );

class _AddTarget extends StatefulWidget {
  const _AddTarget({required this.state});
  final AppState state;
  @override
  State<_AddTarget> createState() => _AddTargetState();
}

class _AddTargetState extends State<_AddTarget> {
  final _text = TextEditingController();
  bool _byLeader = false;
  bool _busy = false;
  String? _status;
  List<Target> _found = [];

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _status = null;
      _found = [];
    });
    var found = <Target>[];
    String? status;
    try {
      found = await widget.state.findNations(_text.text, byLeader: _byLeader);
      if (found.isEmpty) status = 'No match. Names must be typed in full.';
    } on ApiException catch (e) {
      status = e.message;
    }
    if (!mounted) return;
    setState(() {
      _busy = false;
      _found = found;
      _status = status;
    });
  }

  Future<void> _add(Target t) async {
    final navigator = Navigator.of(context);
    if (widget.state.isBlocked(t)) {
      setState(() => _status = '${t.name} is on your do-not-raid list.');
      return;
    }
    navigator.pop();
    await widget.state.addCustom(t);
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.state.me;
    final s = widget.state.settings;
    bool inRange(Target t) => me == null || Core.instance.inRange(me.score, t.score, s.lowRange, s.highRange);
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        SegmentedButton<bool>(
          segments: const [
            ButtonSegment(value: false, label: Text('Nation or ID')),
            ButtonSegment(value: true, label: Text('Leader')),
          ],
          selected: {_byLeader},
          onSelectionChanged: (v) => setState(() => _byLeader = v.first),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _text,
          autofocus: true,
          textInputAction: TextInputAction.search,
          onSubmitted: (_) => _search(),
          decoration: InputDecoration(
            labelText: _byLeader ? 'Leader name' : 'Nation name, ID or link',
            suffixIcon: IconButton(onPressed: _search, icon: const Icon(Icons.search)),
          ),
        ),
        if (_busy) const LinearProgressIndicator(),
        if (_status != null) Padding(padding: const EdgeInsets.all(8), child: Text(_status!)),
        ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: 260),
          child: ListView(shrinkWrap: true, children: [
            for (final t in _found)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Flag(t.flag, width: 46, height: 30),
                title: Text(t.name),
                subtitle: Text('${t.leader} · ${t.allianceLabel} · ${t.score.round()}'
                    '${inRange(t) ? '' : ' · out of your range'}'),
                trailing: Icon(Icons.add_circle, color: neon),
                onTap: () => _add(t),
              ),
          ]),
        ),
      ]),
    );
  }
}
