import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'motion.dart';

/// Warco's face: orbiting arcs around a core that spin faster while thinking.
class WarcoOrb extends StatefulWidget {
  const WarcoOrb({super.key, this.size = 40, this.thinking = false});
  final double size;
  final bool thinking;
  @override
  State<WarcoOrb> createState() => _WarcoOrbState();
}

class _WarcoOrbState extends State<WarcoOrb> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(seconds: 6));

  void _drive() {
    final speed = Duration(milliseconds: widget.thinking ? 1400 : 6000);
    if (reduceMotion(context)) {
      _spin.stop();
    } else if (!_spin.isAnimating || _spin.duration != speed) {
      _spin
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
  void didUpdateWidget(WarcoOrb old) {
    super.didUpdateWidget(old);
    _drive();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Warco',
        child: RepaintBoundary(
          child: CustomPaint(size: Size.square(widget.size), painter: _OrbPainter(_spin, neon)),
        ),
      );
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final r = size.width / 2;
    final turn = t.value * math.pi * 2;
    final beat = 0.5 + 0.5 * math.sin(turn * 2);
    canvas.drawCircle(centre, r * (0.26 + 0.06 * beat), Paint()..color = color);
    canvas.drawCircle(centre, r * (0.45 + 0.08 * beat), Paint()..color = color.withValues(alpha: 0.18));
    final arc = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = math.max(1.5, size.width * 0.05);
    for (var i = 0; i < 3; i++) {
      arc.color = color.withValues(alpha: 0.9 - i * 0.25);
      canvas.drawArc(Rect.fromCircle(center: centre, radius: r * (0.62 + i * 0.17)),
          turn * (i.isEven ? 1 : -1) + i * 2.1, math.pi * (0.9 - i * 0.15), false, arc);
    }
  }

  @override
  bool shouldRepaint(_OrbPainter old) => old.color != color;
}
