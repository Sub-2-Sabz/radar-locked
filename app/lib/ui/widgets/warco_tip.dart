import 'package:flutter/material.dart';

import '../../app_state.dart';
import '../theme.dart';
import 'panel.dart';
import 'warco_orb.dart';

/// A suggestion from Warco on another screen. Hidden without a key or if turned off.
class WarcoTip extends StatefulWidget {
  const WarcoTip({super.key, required this.state, required this.cacheKey, required this.question});
  final AppState state;
  final String cacheKey, question;
  @override
  State<WarcoTip> createState() => _WarcoTipState();
}

class _WarcoTipState extends State<WarcoTip> {
  String? _text;
  bool _loading = false;
  bool _asked = false;

  Future<void> _ask({bool fresh = false}) async {
    if (_loading) return;
    setState(() => _loading = true);
    String text;
    try {
      text = await widget.state.warco
          .tip(widget.cacheKey, widget.question, keep: fresh ? Duration.zero : const Duration(minutes: 30));
    } catch (e) {
      text = '$e';
    }
    if (!mounted) return;
    setState(() {
      _text = text;
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    if (!state.settings.warcoTips || !state.warco.ready) return const SizedBox.shrink();
    // Ask once there is something to talk about, and only once per screen.
    if (!_asked && state.scannedOnce && !state.loading) {
      _asked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _ask();
      });
    }
    return Panel(children: [
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        WarcoOrb(size: 34, thinking: _loading),
        const SizedBox(width: 12),
        Expanded(
          child: AnimatedSize(
            duration: const Duration(milliseconds: 350),
            curve: Curves.easeOutCubic,
            alignment: Alignment.topLeft,
            child: Text(_text ?? (_loading ? 'Thinking…' : 'Warco'),
                style: TextStyle(color: _text == null ? neon : null)),
          ),
        ),
        IconButton(
          tooltip: 'New tip',
          visualDensity: VisualDensity.compact,
          onPressed: _loading ? null : () => _ask(fresh: true),
          icon: const Icon(Icons.refresh, size: 18),
        ),
      ]),
    ]);
  }
}
