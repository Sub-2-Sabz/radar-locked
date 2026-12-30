import 'dart:async';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show ImageFilter, TileMode;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../../app_state.dart';
import '../../data/api.dart';
import '../../data/insights.dart';
import '../../data/models.dart';
import '../../services/overlay.dart';
import '../format.dart';
import '../theme.dart';
import '../widgets/flag.dart';
import '../widgets/motion.dart';
import 'detail_screen.dart';
import 'snipe_screen.dart';

/// Full-screen takeover for one target, with live tracking.
class SuperLockScreen extends StatefulWidget {
  const SuperLockScreen({super.key, required this.state, required this.target});
  final AppState state;
  final Target target;
  @override
  State<SuperLockScreen> createState() => _SuperLockScreenState();
}

class _SuperLockScreenState extends State<SuperLockScreen> with TickerProviderStateMixin {
  static const _every = Duration(seconds: 30);

  late final _intro = AnimationController(vsync: this, duration: const Duration(milliseconds: 2200));
  late final _spin = AnimationController(vsync: this, duration: const Duration(seconds: 12));
  late final Ticker _ticker;
  Timer? _poll;
  late Intel _intel = Intel.of(widget.target);
  final _feed = <(int, String)>[];
  int _now = 0;
  int _floatingAt = 0;
  bool _checking = false;
  bool _floating = false;
  bool _blocked = false;
  bool _gone = false;
  Phase _phase = Phase.wait;

  Target get t => widget.target;

  @override
  void initState() {
    super.initState();
    _now = widget.state.clock.nowMs();
    _phase = Phase.at(t.isOpen ? 0 : t.declareMs - _now);
    _ticker = createTicker((_) => _frame())..start();
    _poll = Timer.periodic(_every, (_) => _check());
    _log('Lock acquired. Checking every ${_every.inSeconds} s.');
    widget.state.clock.sync();
    _check();
    HapticFeedback.heavyImpact();
    WakelockPlus.enable().catchError((_) {});
    if (Platform.isAndroid) SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (reduceMotion(context)) {
      _intro.value = 1;
      _spin.stop();
    } else {
      if (_intro.status == AnimationStatus.dismissed) _intro.forward();
      if (!_spin.isAnimating) _spin.repeat();
    }
  }

  void _log(String message) {
    _feed.insert(0, (widget.state.clock.nowMs(), message));
    if (_feed.length > 30) _feed.removeLast();
  }

  void _frame() {
    final now = widget.state.clock.nowMs();
    final phase = Phase.at(t.isOpen ? 0 : t.declareMs - now);
    if (phase != _phase) phase == Phase.declare ? HapticFeedback.heavyImpact() : HapticFeedback.mediumImpact();
    // Ten redraws a second are enough for a tenths countdown; 60 wasted battery.
    if (now ~/ 100 == _now ~/ 100 && phase == _phase) return;
    setState(() {
      _now = now;
      _phase = phase;
    });
  }

  Future<void> _check() async {
    if (_checking || _blocked || _gone) return;
    _checking = true;
    try {
      final before = _intel;
      final beforeExit = t.exitUnix;
      final next = await widget.state.liveCheck(t);
      if (!mounted) return;
      if (next == null) {
        _gone = true;
        _log('This nation no longer exists.');
      } else {
        _intel = next;
        for (final change in next.changesSince(before)) {
          _log(change);
          HapticFeedback.vibrate();
        }
        if (t.exitUnix != beforeExit) _log('Beige exit moved: now ${clockTime(t.declareMs)}');
        if (widget.state.isBlocked(t)) {
          _blocked = true;
          _log('Now on your do-not-raid list. Lock released.');
          await _unfloat();
        }
      }
    } on ApiException catch (e) {
      if (mounted) _log(e.message);
    } finally {
      _checking = false;
    }
    if (_floating && _floatingAt != t.declareMs) {
      _floatingAt = t.declareMs;
      await FloatingCountdown.update(_deviceMs(t.declareMs));
    }
  }

  /// The overlay counts on the device clock, so convert from network time.
  int _deviceMs(int networkMs) => networkMs + DateTime.now().millisecondsSinceEpoch - widget.state.clock.nowMs();

  Future<void> _float() async {
    final messenger = ScaffoldMessenger.of(context);
    if (_floating) return _unfloat();
    if (!await FloatingCountdown.canDraw()) {
      messenger.showSnackBar(const SnackBar(content: Text('Allow "Display over other apps", then tap Float again.')));
      await FloatingCountdown.requestPermission();
      return;
    }
    final shown = await FloatingCountdown.show(
        name: t.name, url: t.declareUrl, atMs: _deviceMs(t.declareMs), color: neon.toARGB32());
    if (shown && mounted) {
      setState(() => _floating = true);
      _floatingAt = t.declareMs;
      messenger.showSnackBar(
          const SnackBar(content: Text('Floating. Tap it for the declare page, hold it to close.')));
    }
  }

  Future<void> _unfloat() async {
    if (!_floating) return;
    _floating = false;
    await FloatingCountdown.hide();
  }

  @override
  void dispose() {
    _poll?.cancel();
    _ticker.dispose();
    _intro.dispose();
    _spin.dispose();
    WakelockPlus.disable().catchError((_) {});
    if (Platform.isAndroid) SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    // The floating countdown stays: it is meant to outlive this screen.
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final me = widget.state.me;
    final remaining = t.isOpen ? 0 : t.declareMs - _now;
    final stopped = _blocked || _gone || _intel.vacation;
    final color = stopped || _phase == Phase.missed
        ? danger
        : (_phase == Phase.captcha || _phase == Phase.ready ? amber : neon);
    final big = remaining <= 0
        ? 'GO'
        : remaining < 60000
            ? (remaining / 1000).toStringAsFixed(1)
            : countdown(remaining);
    final pulse = reduceMotion(context) ? 0.0 : (math.cos((remaining % 1000) / 1000 * math.pi * 2) + 1) / 2;

    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(fit: StackFit.expand, children: [
        ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 16, sigmaY: 16, tileMode: TileMode.clamp),
          child: Opacity(opacity: 0.35, child: Flag(t.flag, width: double.infinity, height: double.infinity, radius: 0)),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 500),
          decoration: BoxDecoration(
            gradient: RadialGradient(
              radius: 1.1,
              colors: [color.withValues(alpha: _phase == Phase.declare ? 0.32 : 0.08), Colors.black87],
            ),
          ),
        ),
        SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: ListView(padding: const EdgeInsets.all(16), children: [
                Row(children: [
                  IconButton(onPressed: () => Navigator.of(context).pop(), icon: const Icon(Icons.close)),
                  Expanded(
                    child: Text('SUPER LOCK',
                        textAlign: TextAlign.center,
                        style: text.titleMedium?.copyWith(color: color, letterSpacing: 6)),
                  ),
                  IconButton(tooltip: 'Check now', onPressed: _check, icon: const Icon(Icons.sync)),
                ]),
                SizedBox(
                  height: 300,
                  child: AnimatedBuilder(
                    animation: Listenable.merge([_intro, _spin]),
                    builder: (_, child) => CustomPaint(
                      painter: _HudPainter(_intro.value, _spin.value, color),
                      child: child,
                    ),
                    child: Center(
                      child: FadeTransition(
                        opacity: CurvedAnimation(parent: _intro, curve: const Interval(0.55, 1)),
                        child: Column(mainAxisSize: MainAxisSize.min, children: [
                          Flag(t.flag, width: 84, height: 56, radius: 10),
                          const SizedBox(height: 8),
                          Transform.scale(
                            scale: 1 + (_phase == Phase.ready || _phase == Phase.declare ? 0.05 * pulse : 0),
                            child: Text(stopped ? '✕' : big,
                                style: text.displayMedium
                                    ?.merge(digits)
                                    .copyWith(color: color, fontWeight: FontWeight.w800)),
                          ),
                        ]),
                      ),
                    ),
                  ),
                ),
                Text(t.name, textAlign: TextAlign.center, style: text.headlineSmall),
                Text('${t.allianceLabel} · ${money(t.lootFor(me))}',
                    textAlign: TextAlign.center, style: const TextStyle(color: Colors.white70)),
                const SizedBox(height: 10),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 300),
                  child: Text(
                    stopped ? 'Cannot be attacked' : '${_phase.title} · ${_phase.hint}',
                    key: ValueKey('$stopped$_phase'),
                    textAlign: TextAlign.center,
                    style: TextStyle(color: color),
                  ),
                ),
                const SizedBox(height: 14),
                Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  for (var i = 0; i < 3; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 400),
                      curve: Curves.easeOutBack,
                      width: 56,
                      height: 8,
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(8),
                        color: i < t.slots ? amber : neon.withValues(alpha: 0.25),
                      ),
                    ),
                ]),
                Text('${t.slots} of 3 defence slots taken',
                    textAlign: TextAlign.center, style: text.bodySmall?.copyWith(color: Colors.white54)),
                const SizedBox(height: 14),
                FilledButton.icon(
                  style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(58), backgroundColor: color, foregroundColor: Colors.black),
                  onPressed: stopped ? null : () => openWeb(t.declareUrl),
                  icon: const Icon(Icons.open_in_new),
                  label: const Text('Open declare page'),
                ),
                if (FloatingCountdown.supported && !t.isOpen) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed: stopped ? null : _float,
                    icon: const Icon(Icons.picture_in_picture_alt),
                    label: Text(_floating ? 'Stop floating' : 'Float over the game'),
                  ),
                ],
                const SizedBox(height: 16),
                Text('LIVE FEED', style: text.labelLarge?.copyWith(color: color, letterSpacing: 2)),
                for (final (i, (at, message)) in _feed.take(8).indexed)
                  Entrance(
                    key: ValueKey('$at$message'),
                    index: 0,
                    child: Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('${clockTime(at)}  $message',
                          style: digits.copyWith(color: i == 0 ? Colors.white : Colors.white54)),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Rings, ticks and crosshair that fly in and settle around the target.
class _HudPainter extends CustomPainter {
  _HudPainter(this.intro, this.spin, this.color);
  final double intro, spin;
  final Color color;

  double _stage(double from, double to) =>
      Curves.easeOutCubic.transform(((intro - from) / (to - from)).clamp(0, 1).toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final radius = size.shortestSide / 2 - 8;
    final stroke = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    // Three counter-rotating segmented rings.
    for (var ring = 0; ring < 3; ring++) {
      final p = _stage(ring * 0.12, 0.55 + ring * 0.12);
      final r = radius * (1 - ring * 0.11) * (1.6 - 0.6 * p);
      final turn = spin * math.pi * 2 * (ring.isEven ? 1 : -1) * (ring + 1);
      stroke
        ..strokeWidth = ring == 0 ? 3 : 1.5
        ..color = color.withValues(alpha: (ring == 1 ? 0.35 : 0.75) * p);
      final parts = 3 + ring * 2;
      for (var i = 0; i < parts; i++) {
        canvas.drawArc(Rect.fromCircle(center: centre, radius: r), turn + i * math.pi * 2 / parts,
            math.pi * 2 / parts * 0.6 * p, false, stroke);
      }
    }

    // Tick marks light up one by one.
    final lit = _stage(0.3, 0.9) * 60;
    stroke.strokeWidth = 2;
    for (var i = 0; i < 60; i++) {
      final a = i * math.pi / 30 - math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      stroke.color = color.withValues(alpha: i < lit ? 0.55 : 0.08);
      canvas.drawLine(centre + dir * (radius * 0.66), centre + dir * (radius * (i % 5 == 0 ? 0.73 : 0.7)), stroke);
    }

    // Crosshair arms slide inwards.
    final arms = _stage(0.45, 0.85);
    stroke
      ..strokeWidth = 2.5
      ..color = color.withValues(alpha: arms);
    for (var i = 0; i < 4; i++) {
      final a = i * math.pi / 2;
      final dir = Offset(math.cos(a), math.sin(a));
      final out = radius * (1.9 - 0.82 * arms);
      canvas.drawLine(centre + dir * out, centre + dir * (out - radius * 0.2), stroke);
    }

    // Lock ping.
    final ping = ((intro - 0.75) / 0.25).clamp(0, 1).toDouble();
    if (ping > 0 && ping < 1) {
      stroke.color = color.withValues(alpha: 1 - ping);
      canvas.drawCircle(centre, radius * (0.55 + 0.6 * ping), stroke);
    }
  }

  @override
  bool shouldRepaint(_HudPainter old) => old.intro != intro || old.spin != spin || old.color != color;
}
