import 'package:flutter/material.dart';

import '../theme.dart';

/// Rounded card used on every detail screen.
class Panel extends StatelessWidget {
  const Panel({super.key, required this.children, this.title, this.color});
  final List<Widget> children;
  final String? title;
  final Color? color;

  @override
  Widget build(BuildContext context) => Container(
        padding: EdgeInsets.all(compact ? 12 : 16),
        decoration: BoxDecoration(
          color: panel,
          borderRadius: BorderRadius.circular(corners),
          border: Border.all(color: color ?? panelLine),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          if (title != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(title!,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: neon, letterSpacing: 1.2)),
            ),
          ...children,
        ]),
      );
}

class StatRow extends StatelessWidget {
  const StatRow(this.label, this.value, {super.key, this.style});
  final String label, value;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 3),
        child: Row(children: [
          Text(label, style: const TextStyle(color: Colors.white60)),
          const SizedBox(width: 12),
          Expanded(child: Text(value, textAlign: TextAlign.end, style: style ?? digits)),
        ]),
      );
}
