import 'package:flutter/material.dart';

import '../format.dart';
import '../theme.dart';
import 'motion.dart';

class Bar {
  const Bar(this.label, this.value, {this.detail = ''});
  final String label, detail;
  final double value;
}

/// Bars that grow in one after another. Tap one to read it.
class BarChart extends StatefulWidget {
  const BarChart({super.key, required this.bars, this.height = 150});
  final List<Bar> bars;
  final double height;
  @override
  State<BarChart> createState() => _BarChartState();
}

class _BarChartState extends State<BarChart> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final bars = widget.bars;
    if (bars.isEmpty) return const Text('Nothing to chart yet.', style: TextStyle(color: Colors.white54));
    var top = 1.0;
    var best = 0;
    for (var i = 0; i < bars.length; i++) {
      if (bars[i].value > top) top = bars[i].value;
      if (bars[i].value > bars[best].value) best = i;
    }
    final shown = (_picked ?? best).clamp(0, bars.length - 1);
    final small = Theme.of(context).textTheme.labelSmall?.copyWith(color: Colors.white54);
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        child: Text(
          '${bars[shown].label} · ${money(bars[shown].value)} ${bars[shown].detail}',
          key: ValueKey(shown),
          style: digits.copyWith(color: neon),
        ),
      ),
      const SizedBox(height: 8),
      TweenAnimationBuilder<double>(
        tween: Tween(begin: reduceMotion(context) ? 1 : 0, end: 1),
        duration: const Duration(milliseconds: 1000),
        builder: (_, t, __) => SizedBox(
          height: widget.height,
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            for (var i = 0; i < bars.length; i++)
              Expanded(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _picked = i),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 3),
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Container(
                        height: 4 +
                            (widget.height - 4) *
                                (bars[i].value / top) *
                                Curves.easeOutCubic
                                    .transform(((t - 0.4 * i / bars.length) / 0.6).clamp(0, 1).toDouble()),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(6),
                          gradient: LinearGradient(
                            begin: Alignment.bottomCenter,
                            end: Alignment.topCenter,
                            colors: [neon.withValues(alpha: 0.2), neon.withValues(alpha: i == shown ? 1 : 0.55)],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      ),
      const SizedBox(height: 4),
      Row(children: [
        for (final bar in bars)
          Expanded(child: Text(bar.label, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.clip, style: small)),
      ]),
    ]);
  }
}
