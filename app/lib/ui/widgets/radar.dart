import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../data/models.dart';
import '../theme.dart';
import 'motion.dart';

/// Sweeping radar. Each blip is a target: the closer to the centre, the sooner
/// it leaves beige. Tap a blip to lock on.
class Radar extends StatefulWidget {
  const Radar({
    super.key,
    required this.targets,
    required this.watched,
    required this.nowMs,
    required this.hoursAhead,
    required this.scanning,
    required this.onTap,
  });

  final List<Target> targets;
  final Set<int> watched;
  final int Function() nowMs;
  final double hoursAhead;
  final bool scanning;
  final void Function(Target) onTap;

  @override
  State<Radar> createState() => _RadarState();
}

class _RadarState extends State<Radar> with SingleTickerProviderStateMixin {
  late final AnimationController _sweep;

  @override
  void initState() {
    super.initState();
    _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 3600));
  }

  void _drive() {
    final speed = Duration(milliseconds: widget.scanning ? 1200 : 3600);
    if (reduceMotion(context)) {
      _sweep.stop();
    } else if (!_sweep.isAnimating || _sweep.duration != speed) {
      _sweep
        ..duration = speed
        ..repeat();
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drive();
  }

  @override
  void didUpdateWidget(Radar old) {
    super.didUpdateWidget(old);
    _drive();
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  Offset _place(Target t, double radius) {
    final angle = (t.id * 137.508) % 360 * math.pi / 180;
    final remaining = (t.declareMs - widget.nowMs()) / (widget.hoursAhead * 3600000);
    // Open nations share the centre, spread over a band so dots do not pile up.
    final r = t.isOpen
        ? radius * (0.26 + 0.03 * (t.id % 7))
        : radius * (0.45 + 0.49 * math.sqrt(remaining.clamp(0, 1)));
    return Offset(math.cos(angle) * r, math.sin(angle) * r);
  }

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: LayoutBuilder(builder: (context, box) {
        final radius = box.biggest.shortestSide / 2;
        return GestureDetector(
          onTapUp: (details) {
            final local = details.localPosition - Offset(radius, radius);
            Target? hit;
            var best = 28.0;
            for (final t in widget.targets) {
              final distance = (_place(t, radius) - local).distance;
              if (distance < best) {
                best = distance;
                hit = t;
              }
            }
            if (hit != null) widget.onTap(hit);
          },
          child: Stack(alignment: Alignment.center, children: [
            Positioned.fill(
              child: RepaintBoundary(
                child: CustomPaint(painter: _RadarPainter(_sweep, this)),
              ),
            ),
            Logo(size: radius * 0.34),
          ]),
        );
      }),
    );
  }
}

class _RadarPainter extends CustomPainter {
  _RadarPainter(this.sweep, this.state) : super(repaint: sweep);
  final Animation<double> sweep;
  final _RadarState state;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    canvas.translate(size.width / 2, size.height / 2);
    canvas.drawCircle(Offset.zero, radius, Paint()..color = const Color(0xFF07100A));
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..color = neon.withValues(alpha: 0.18);
    for (var i = 1; i <= 4; i++) {
      canvas.drawCircle(Offset.zero, radius * i / 4 - 0.5, line);
    }
    canvas.drawLine(Offset(-radius, 0), Offset(radius, 0), line);
    canvas.drawLine(Offset(0, -radius), Offset(0, radius), line);

    final angle = sweep.value * math.pi * 2;
    canvas
      ..save()
      ..rotate(angle);
    const tail = math.pi / 2;
    canvas.drawArc(
      Rect.fromCircle(center: Offset.zero, radius: radius),
      -tail,
      tail,
      true,
      Paint()
        ..shader = SweepGradient(
          startAngle: 0,
          endAngle: tail,
          transform: const GradientRotation(-tail),
          colors: [neon.withValues(alpha: 0), neon.withValues(alpha: 0.32)],
        ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
    );
    canvas.drawLine(
        Offset.zero,
        Offset(radius, 0),
        Paint()
          ..color = neon
          ..strokeWidth = 2);
    canvas.restore();

    for (final t in state.widget.targets.take(150)) {
      final at = state._place(t, radius);
      final since = (angle - math.atan2(at.dy, at.dx)) % (math.pi * 2);
      final glow = math.exp(-since * 0.9);
      final watched = state.widget.watched.contains(t.id);
      final color = watched ? amber : neon;
      canvas.drawCircle(at, 4 + 7 * glow, Paint()..color = color.withValues(alpha: 0.3 * glow));
      canvas.drawCircle(at, 3.5, Paint()..color = color.withValues(alpha: 0.4 + 0.6 * glow));
      if (watched) canvas.drawCircle(at, 8, line..color = amber);
    }
  }

  @override
  bool shouldRepaint(_RadarPainter old) => true;
}
