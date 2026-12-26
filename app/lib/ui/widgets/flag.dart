import 'package:flutter/material.dart';

import '../theme.dart';

/// A nation or alliance flag from the game, with a quiet placeholder.
class Flag extends StatelessWidget {
  const Flag(this.url, {super.key, this.width = 48, this.height = 32, this.radius = 8});
  final String url;
  final double width, height, radius;

  /// Only secure links are loaded.
  static String? secure(String url) {
    if (url.startsWith('http://')) return 'https://${url.substring(7)}';
    return url.startsWith('https://') ? url : null;
  }

  @override
  Widget build(BuildContext context) {
    final src = secure(url);
    final blank = SizedBox.expand(
      child: ColoredBox(
        color: panelLine,
        child: Center(
          child: Icon(Icons.flag_outlined,
              size: height.isFinite ? height * 0.55 : 40, color: neon.withValues(alpha: 0.6)),
        ),
      ),
    );
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: SizedBox(
        width: width,
        height: height,
        child: src == null
            ? blank
            : Image.network(
                src,
                fit: BoxFit.cover,
                cacheWidth: width.isFinite ? (width * MediaQuery.devicePixelRatioOf(context)).round() : 800,
                errorBuilder: (_, __, ___) => blank,
                frameBuilder: (_, child, frame, sync) => sync
                    ? child
                    : AnimatedSwitcher(
                        duration: const Duration(milliseconds: 450),
                        child: frame == null ? blank : SizedBox.expand(key: const ValueKey(1), child: child),
                      ),
              ),
      ),
    );
  }
}
