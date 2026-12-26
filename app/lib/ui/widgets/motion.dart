import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';

bool reduceMotion(BuildContext context) => MediaQuery.of(context).disableAnimations;

class Logo extends StatelessWidget {
  const Logo({super.key, this.size = 40});
  final double size;
  @override
  Widget build(BuildContext context) =>
      Image.asset('assets/brand/logo.png', width: size, height: size, filterQuality: FilterQuality.medium);
}

/// Slide and fade in, staggered by [index].
class Entrance extends StatelessWidget {
  const Entrance({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (reduceMotion(context) || index > 8) return child;
    final delay = index * 60;
    final total = delay + 420;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: total),
      curve: Interval(delay / total, 1, curve: Curves.easeOutCubic),
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, 28 * (1 - t)), child: child),
      ),
      child: child,
    );
  }
}

/// Rebuilds once a second with the current time.
class Ticking extends StatefulWidget {
  const Ticking({super.key, required this.nowMs, required this.builder});
  final int Function() nowMs;
  final Widget Function(BuildContext context, int nowMs) builder;
  @override
  State<Ticking> createState() => _TickingState();
}

class _TickingState extends State<Ticking> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, widget.nowMs());
}

/// A number that rolls up to its value.
class CountUp extends StatelessWidget {
  const CountUp({super.key, required this.value, required this.format, this.style});
  final double value;
  final String Function(double) format;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value),
        duration: reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 1100),
        curve: Curves.easeOutExpo,
        builder: (_, v, __) => Text(format(v), style: style),
      );
}

/// Circular gauge that sweeps to [value] (0..1), with a soft glow.
class Ring extends StatelessWidget {
  const Ring({super.key, required this.value, required this.color, required this.child, this.size = 92, this.width = 7, this.instant = false});
  final bool instant;
  final double value, size, width;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: value.clamp(0, 1).toDouble()),
        duration: instant || reduceMotion(context) ? Duration.zero : const Duration(milliseconds: 900),
        curve: Curves.easeOutCubic,
        builder: (_, v, child) => CustomPaint(
          painter: _RingPainter(v, color, width),
          child: SizedBox.square(dimension: size, child: Center(child: child)),
        ),
        child: child,
      );
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.value, this.color, this.width);
  final double value, width;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(width);
    final track = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = panelLine;
    canvas.drawOval(rect, track);
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round
      ..color = color.withValues(alpha: 0.35)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6);
    final sweep = value * math.pi * 2;
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc);
    canvas.drawArc(rect, -math.pi / 2, sweep, false, arc..color = color..maskFilter = null);
  }

  @override
  bool shouldRepaint(_RingPainter old) => old.value != value || old.color != color;
}

/// Four brackets that spin in and lock around [child], followed by a ping.
class LockOn extends StatelessWidget {
  const LockOn({super.key, required this.child, this.size = 140});
  final Widget child;
  final double size;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
        tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 1100),
        builder: (_, t, child) => CustomPaint(
          foregroundPainter: _LockPainter(t),
          child: SizedBox.square(dimension: size, child: Center(child: child)),
        ),
        child: child,
      );
}

class _LockPainter extends CustomPainter {
  _LockPainter(this.t);
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    final close = Curves.easeOutBack.transform((t / 0.65).clamp(0, 1).toDouble());
    final centre = size.center(Offset.zero);
    final half = size.width / 2 * (1.5 - 0.6 * close);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..color = neon.withValues(alpha: (t * 3).clamp(0, 1).toDouble());
    canvas
      ..save()
      ..translate(centre.dx, centre.dy)
      ..rotate((1 - close) * math.pi / 2);
    for (var i = 0; i < 4; i++) {
      canvas
        ..drawPath(
            Path()
              ..moveTo(half - 20, -half)
              ..lineTo(half, -half)
              ..lineTo(half, -half + 20),
            paint)
        ..rotate(math.pi / 2);
    }
    canvas.restore();
    final ping = ((t - 0.55) / 0.45).clamp(0, 1).toDouble();
    if (ping > 0 && ping < 1) {
      canvas.drawCircle(centre, size.width * (0.3 + 0.35 * ping),
          paint..color = neon.withValues(alpha: 0.6 * (1 - ping)));
    }
  }

  @override
  bool shouldRepaint(_LockPainter old) => old.t != t;
}

/// Page change with a gentle zoom and fade.
Route<T> smoothRoute<T>(Widget page) => PageRouteBuilder<T>(
      transitionDuration: const Duration(milliseconds: 420),
      reverseTransitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (_, __, ___) => page,
      transitionsBuilder: (_, animation, __, child) {
        final curved =
            CurvedAnimation(parent: animation, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInCubic);
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(scale: Tween(begin: 0.94, end: 1.0).animate(curved), child: child),
        );
      },
    );
