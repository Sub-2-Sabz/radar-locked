/// Bindings to the Rust core. Signatures mirror `core/src/ffi.rs`.
library;

import 'dart:ffi';
import 'dart:io';

import 'package:ffi/ffi.dart';

DynamicLibrary _open() {
  final override = Platform.environment['RL_CORE_LIB'];
  if (override != null) return DynamicLibrary.open(override);
  if (Platform.isAndroid) return DynamicLibrary.open('librl_core.so');
  final dir = File(Platform.resolvedExecutable).parent.path;
  if (Platform.isWindows) return DynamicLibrary.open('$dir\\rl_core.dll');
  return DynamicLibrary.open('$dir/lib/librl_core.so');
}

class Core {
  Core._(DynamicLibrary lib)
      : _exit = lib.lookupFunction<Int64 Function(Int64, Uint32), int Function(int, int)>('rl_exit_unix'),
        declareMs = lib.lookupFunction<Int64 Function(Int64), int Function(int)>('rl_declare_ms'),
        _provisional = lib.lookupFunction<Uint8 Function(Int64), int Function(int)>('rl_is_provisional'),
        groundStrength = lib.lookupFunction<Double Function(Double, Double, Double),
            double Function(double, double, double)>('rl_ground_strength'),
        airStrength = lib.lookupFunction<Double Function(Double), double Function(double)>('rl_air_strength'),
        navalStrength = lib.lookupFunction<Double Function(Double), double Function(double)>('rl_naval_strength'),
        winChance =
            lib.lookupFunction<Double Function(Double, Double), double Function(double, double)>('rl_win_chance'),
        _inRange = lib.lookupFunction<Uint8 Function(Double, Double, Double, Double),
            int Function(double, double, double, double)>('rl_in_range'),
        rank = lib.lookupFunction<Double Function(Double, Double, Double),
            double Function(double, double, double)>('rl_rank'),
        _marketValue = lib.lookupFunction<Double Function(Pointer<Double>, Pointer<Double>, Size),
            double Function(Pointer<Double>, Pointer<Double>, int)>('rl_market_value'),
        _baseline = lib.lookupFunction<Double Function(Double, Uint8, Uint8, Uint8, Uint8),
            double Function(double, int, int, int, int)>('rl_loot_baseline'),
        _project = lib.lookupFunction<Double Function(Double, Uint8, Uint8, Uint8),
            double Function(double, int, int, int)>('rl_loot_project'),
        outcome = lib.lookupFunction<Double Function(Double, Uint8), double Function(double, int)>('rl_outcome'),
        beigeChance = lib.lookupFunction<Double Function(Double, Double, Double, Uint32, Uint32),
            double Function(double, double, double, int, int)>('rl_beige_chance'),
        beigeMove = lib.lookupFunction<Uint8 Function(Double, Double, Double, Uint32, Uint32),
            int Function(double, double, double, int, int)>('rl_beige_move'),
        fastMaps = lib.lookupFunction<Double Function(Double, Double, Double, Uint32),
            double Function(double, double, double, int)>('rl_fast_maps'),
        fastMove = lib.lookupFunction<Uint8 Function(Double, Double, Double, Uint32),
            int Function(double, double, double, int)>('rl_fast_move'),
        lootPredict = lib.lookupFunction<Double Function(Double, Double, Double, Double),
            double Function(double, double, double, double)>('rl_loot_predict');

  static final Core instance = Core._(_open());

  final int Function(int, int) _exit;
  final int Function(int) declareMs;
  final int Function(int) _provisional;
  final double Function(double, double, double) groundStrength;
  final double Function(double) airStrength;
  final double Function(double) navalStrength;
  final double Function(double, double) winChance;
  final int Function(double, double, double, double) _inRange;
  final double Function(double, double, double) rank;
  final double Function(Pointer<Double>, Pointer<Double>, int) _marketValue;
  final double Function(double, int, int, int, int) _baseline;
  final double Function(double, int, int, int) _project;

  /// Chance of exactly `wins` of three rolls.
  final double Function(double, int) outcome;

  /// Arguments: ground, air and naval roll odds, MAPs, resistance left.
  final double Function(double, double, double, int, int) beigeChance;

  /// Best first attack: 0 ground, 1 air, 2 naval, 255 none.
  final int Function(double, double, double, int, int) beigeMove;

  /// Average MAPs to finish. Arguments: ground, air, naval odds, resistance.
  final double Function(double, double, double, int) fastMaps;

  /// Attack to use for the fewest MAPs: 0 ground, 1 air, 2 naval, 255 none.
  final int Function(double, double, double, int) fastMove;

  /// Arguments: last baseline, previous (0 if none), days between, days since.
  final double Function(double, double, double, double) lootPredict;

  int exitUnix(int nowUnix, int turns) => _exit(nowUnix, turns);
  bool isProvisional(int nowUnix) => _provisional(nowUnix) != 0;
  bool inRange(double mine, double theirs, double low, double high) => _inRange(mine, theirs, low, high) != 0;

  double marketValue(List<double> amounts, List<double> prices) {
    final n = amounts.length < prices.length ? amounts.length : prices.length;
    return using((arena) {
      final a = arena<Double>(n);
      final p = arena<Double>(n);
      for (var i = 0; i < n; i++) {
        a[i] = amounts[i];
        p[i] = prices[i];
      }
      return _marketValue(a, p, n);
    });
  }

  double lootBaseline(double value, int policy, bool ape, int warType, bool attacker) =>
      _baseline(value, policy, ape ? 1 : 0, warType, attacker ? 1 : 0);

  double lootProject(double base, int policy, bool ape, int warType) => _project(base, policy, ape ? 1 : 0, warType);
}
