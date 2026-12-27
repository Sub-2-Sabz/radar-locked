import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app_state.dart';
import '../../data/models.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/motion.dart';
import 'detail_screen.dart';

enum Phase {
  wait('Waiting', 'Stay close. Open the declare page in the last minute.'),
  open('Open the page', 'Open the declare page and hold.'),
  captcha('Do the CAPTCHA', 'Wait for the tick. Do not declare yet.'),
  ready('Ready', 'Finger on the button.'),
  declare('DECLARE', 'Go now.'),
  missed('Window passed', 'Declare anyway: a slot may still be free.');

  const Phase(this.title, this.hint);
  final String title, hint;

  static Phase at(int remainingMs) {
    if (remainingMs > 60000) return wait;
    if (remainingMs > 20000) return open;
    if (remainingMs > 3000) return captcha;
    if (remainingMs > 0) return ready;
    if (remainingMs > -30000) return declare;
    return missed;
  }
}

class SnipeScreen extends StatefulWidget {
  const SnipeScreen({super.key, required this.state, required this.target});
  final AppState state;
  final Target target;
  @override
  State<SnipeScreen> createState() => _SnipeScreenState();
}

class _SnipeScreenState extends State<SnipeScreen> with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  int _now = 0;
  Phase _phase = Phase.wait;
  int _beat = -1;

  @override
  void initState() {
    super.initState();
    _now = widget.state.clock.nowMs();
    _ticker = createTicker((_) => _frame())..start();
    widget.state.clock.sync();
    WakelockPlus.enable().catchError((_) {});
  }

  void _frame() {
    final now = widget.state.clock.nowMs();
    final remaining = widget.target.declareMs - now;
    final phase = Phase.at(remaining);
    final beat = remaining > 0 && remaining <= 3000 ? remaining ~/ 1000 : -1;
    if (phase != _phase) {
      phase == Phase.declare ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
    } else if (beat != _beat && beat >= 0) {
      HapticFeedback.selectionClick();
    }
    // Ten redraws a second are enough for a tenths countdown; 60 wasted battery.
    if (now ~/ 100 == _now ~/ 100 && phase == _phase) return;
    setState(() {
      _now = now;
      _phase = phase;
      _beat = beat;
    });
  }

  @override
  void dispose() {
    _ticker.dispose();
    WakelockPlus.disable().catchError((_) {});
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final t = widget.target;
    final remaining = t.declareMs - _now;
    final color = switch (_phase) { Phase.captcha || Phase.ready => amber, Phase.missed => danger, _ => neon };
    final progress = remaining <= 0 ? 1.0 : 1 - (remaining / 60000).clamp(0, 1);
    final big = remaining <= 0
        ? 'GO'
        : remaining < 60000
            ? (remaining / 1000).toStringAsFixed(1)
            : countdown(remaining);
    // One slow pulse per second: visible without flashing.
    final pulse = reduceMotion(context) ? 0.0 : (math.cos((remaining % 1000) / 1000 * math.pi * 2) + 1) / 2;
    final declaring = _phase == Phase.declare;

    return Scaffold(
      appBar: AppBar(title: Text(t.name)),
      body: AnimatedContainer(
        duration: const Duration(milliseconds: 500),
        decoration: BoxDecoration(
          gradient: RadialGradient(colors: [color.withValues(alpha: declaring ? 0.3 : 0.1), Colors.transparent]),
        ),
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(24),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(_phase.title,
                      key: ValueKey(_phase), style: text.headlineMedium?.copyWith(color: color)),
                ),
                const SizedBox(height: 8),
                Text(_phase.hint, textAlign: TextAlign.center),
                const SizedBox(height: 28),
                Transform.scale(
                  scale: 1 + (_phase == Phase.ready || declaring ? 0.04 * pulse : 0.0),
                  child: Ring(
                    size: 250,
                    instant: true,
                    width: 10,
                    value: progress.toDouble(),
                    color: color,
                    child: Text(big, style: text.displayLarge?.merge(digits).copyWith(color: color)),
                  ),
                ),
                const SizedBox(height: 28),
                Text(clockTime(_now, millis: true), style: text.headlineSmall?.merge(digits)),
                Text(
                  widget.state.clock.synced
                      ? 'Network time (your clock is ${(widget.state.clock.offset.inMilliseconds / 1000).toStringAsFixed(2)} s off)'
                      : 'Device clock: could not reach the time server',
                  textAlign: TextAlign.center,
                  style: text.bodySmall?.copyWith(color: Colors.white54),
                ),
                const SizedBox(height: 24),
                FilledButton.icon(
                  style: FilledButton.styleFrom(minimumSize: const Size(260, 58), backgroundColor: color),
                  onPressed: () => openWeb(t.declareUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open declare page'),
                ),
              ]),
            ),
          ),
        ),
      ),
    );
  }
}
