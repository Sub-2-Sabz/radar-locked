import 'package:flutter/material.dart';

import '../data/settings.dart';

const accents = <String, (String, Color)>{
  'radar': ('Radar', Color(0xFF3CF614)),
  'cyber': ('Cyber', Color(0xFF22E5FF)),
  'violet': ('Violet', Color(0xFFB48CFF)),
  'gold': ('Gold', Color(0xFFFFD54A)),
  'rose': ('Rose', Color(0xFFFF6FD8)),
};

/// Accent and panel colours follow the chosen theme: see [applyLook].
Color neon = const Color(0xFF3CF614);
Color panel = const Color(0xFF0E140D);
Color panelLine = const Color(0xFF1E2B1B);
const amber = Color(0xFFFFC857);
const danger = Color(0xFFFF5D73);

/// Look settings read by widgets all over the app: see [applyLook].
double corners = 20;
bool compact = false;
bool mono = false;
bool ambientOn = true;

void applyLook(Settings s) {
  neon = s.accent == 'custom'
      ? HSVColor.fromAHSV(1, s.customHue % 360, 0.82, 1).toColor()
      : (accents[s.accent] ?? accents['radar']!).$2;
  final base = s.amoled ? Colors.black : const Color(0xFF0C0F0C);
  panel = Color.alphaBlend(neon.withValues(alpha: 0.04), base);
  panelLine = Color.alphaBlend(neon.withValues(alpha: 0.14), const Color(0xFF151815));
  _background = s.amoled ? Colors.black : Color.alphaBlend(neon.withValues(alpha: 0.015), const Color(0xFF050605));
  corners = s.corners;
  compact = s.compact;
  mono = s.mono;
  ambientOn = s.animation == 'full';
}

Color _background = const Color(0xFF050605);

ThemeData radarTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: neon, brightness: Brightness.dark).copyWith(
    primary: neon,
    onPrimary: Colors.black,
    surface: _background,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: mono ? 'monospace' : null,
    visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: panel),
    navigationRailTheme: NavigationRailThemeData(backgroundColor: panel),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(corners * 0.8)),
    ),
  );
}

const digits = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
