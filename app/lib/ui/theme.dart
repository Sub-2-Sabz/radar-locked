import 'package:flutter/material.dart';

const neon = Color(0xFF3CF614);
const amber = Color(0xFFFFC857);
const danger = Color(0xFFFF5D73);
const panel = Color(0xFF0E140D);
const panelLine = Color(0xFF1E2B1B);

ThemeData radarTheme() {
  final scheme = ColorScheme.fromSeed(seedColor: neon, brightness: Brightness.dark).copyWith(
    primary: neon,
    onPrimary: Colors.black,
    surface: const Color(0xFF050805),
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    scaffoldBackgroundColor: scheme.surface,
    appBarTheme: const AppBarTheme(backgroundColor: Colors.transparent, scrolledUnderElevation: 0),
    navigationBarTheme: const NavigationBarThemeData(backgroundColor: panel),
    navigationRailTheme: const NavigationRailThemeData(backgroundColor: panel),
    inputDecorationTheme: const InputDecorationTheme(
      filled: true,
      fillColor: panel,
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
    ),
  );
}

const digits = TextStyle(fontFeatures: [FontFeature.tabularFigures()]);
