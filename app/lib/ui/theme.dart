import 'package:flutter/material.dart';

const accents = <String, (String, Color)>{
  'radar': ('Radar', Color(0xFF3CF614)),
  'cyber': ('Cyber', Color(0xFF22E5FF)),
  'violet': ('Violet', Color(0xFFB48CFF)),
  'gold': ('Gold', Color(0xFFFFD54A)),
  'rose': ('Rose', Color(0xFFFF6FD8)),
};

/// Accent and panel colours follow the chosen theme: see [applyAccent].
Color neon = const Color(0xFF3CF614);
Color panel = const Color(0xFF0E140D);
Color panelLine = const Color(0xFF1E2B1B);
const amber = Color(0xFFFFC857);
const danger = Color(0xFFFF5D73);

void applyAccent(String key) {
  neon = (accents[key] ?? accents['radar']!).$2;
  panel = Color.alphaBlend(neon.withValues(alpha: 0.04), const Color(0xFF0C0F0C));
  panelLine = Color.alphaBlend(neon.withValues(alpha: 0.14), const Color(0xFF151815));
}

ThemeData radarTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: neon, brightness: Brightness.dark).copyWith(
    primary: neon,
    onPrimary: Colors.black,
    surface: Color.alphaBlend(neon.withValues(alpha: 0.015), const Color(0xFF050605)),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
    navigationBarTheme: NavigationBarThemeData(backgroundColor: panel),
    navigationRailTheme: NavigationRailThemeData(backgroundColor: panel),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: const OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
  );
}

const digits = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
