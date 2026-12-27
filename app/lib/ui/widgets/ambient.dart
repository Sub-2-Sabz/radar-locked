import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../theme.dart';
import 'motion.dart';

/// Slow drifting grid and motes behind a screen.
class Ambient extends StatefulWidget {
  const Ambient({super.key, required this.child});
  final Widget child;
  @override
  State<Ambient> createState() => _AmbientState();
}

class _AmbientState extends State<Ambient> with SingleTickerProviderStateMixin {
  late final _drift = AnimationController(vsync: this, duration: const Duration(seconds: 24));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _drive();
  }

  @override
  void didUpdateWidget(Ambient old) {
    super.didUpdateWidget(old);
    _drive();
  }

  /// Calm and off modes draw no moving background at all.
  void _drive() {
    if (!ambientOn || reduceMotion(context)) {
      _drift.stop();
    } else if (!_drift.isAnimating) {
      _drift.repeat();
    }
  }

  @override
  void dispose() {
    _drift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(fit: StackFit.expand, children: [
        if (ambientOn) RepaintBoundary(child: CustomPaint(painter: _AmbientPainter(_drift, neon))),
        KeyedSubtree(key: const ValueKey('content'), child: widget.child),
      ]);
}

class _AmbientPainter extends CustomPainter {
  _AmbientPainter(this.t, this.color) : super(repaint: t);
  final Animation<double> t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const cell = 46.0;
    final shift = (t.value * cell * 4) % cell;
    final line = Paint()..color = color.withValues(alpha: 0.035);
    for (var x = shift - cell; x < size.width; x += cell) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), line);
    }
    for (var y = shift - cell; y < size.height; y += cell) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), line);
    }
    final dot = Paint();
    for (var i = 0; i < 18; i++) {
      // Fixed pseudo-random positions that rise and twinkle.
      final seed = i * 0.6180339887;
      final x = (seed % 1) * size.width;
      final y = ((seed * 7.31 - t.value * (1 + i % 3)) % 1) * size.height;
      final glow = 0.5 + 0.5 * math.sin((t.value * 6 + seed) * math.pi * 2);
      dot.color = color.withValues(alpha: 0.05 + 0.2 * glow);
      canvas.drawCircle(Offset(x, y), 1.2 + i % 3 * 0.5, dot);
    }
  }

  @override
  bool shouldRepaint(_AmbientPainter old) => old.color != color;
}

/// Loading placeholders with a moving highlight.
class Skeleton extends StatefulWidget {
  const Skeleton({super.key, this.height = 92, this.count = 4});
  final double height;
  final int count;
  @override
  State<Skeleton> createState() => _SkeletonState();
}

class _SkeletonState extends State<Skeleton> with SingleTickerProviderStateMixin {
  late final _sweep = AnimationController(vsync: this, duration: const Duration(milliseconds: 1400));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    reduceMotion(context) ? _sweep.stop() : _sweep.repeat();
  }

  @override
  void dispose() {
    _sweep.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _sweep,
        builder: (_, __) => Column(mainAxisSize: MainAxisSize.min, children: [
          for (var i = 0; i < widget.count; i++)
            Container(
              height: widget.height,
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 5),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                gradient: LinearGradient(
                  begin: Alignment(-3 + 6 * _sweep.value, -0.3),
                  end: Alignment(-1 + 6 * _sweep.value, 0.3),
                  colors: [panel, Color.alphaBlend(neon.withValues(alpha: 0.09), panel), panel],
                ),
              ),
            ),
        ]),
      );
}

/// Shrinks a little while pressed.
class PressScale extends StatefulWidget {
  const PressScale({super.key, required this.child});
  final Widget child;
  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;
  void _set(bool down) => setState(() => _down = down);

  @override
  Widget build(BuildContext context) => Listener(
        onPointerDown: (_) => _set(true),
        onPointerUp: (_) => _set(false),
        onPointerCancel: (_) => _set(false),
        child: AnimatedScale(
          scale: _down ? 0.975 : 1,
          duration: const Duration(milliseconds: 140),
          curve: Curves.easeOutCubic,
          child: widget.child,
        ),
      );
}
