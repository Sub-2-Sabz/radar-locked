"""ctypes bindings to the Rust core (same math as the app)."""
from __future__ import annotations

import ctypes as c
import os
from pathlib import Path

_NAMES = ("librl_core.so", "rl_core.dll", "librl_core.dylib")


def _find() -> str:
    if env := os.getenv("RL_CORE_LIB"):
        return env
    release = Path(__file__).resolve().parents[2] / "core" / "target" / "release"
    for name in _NAMES:
        if (release / name).exists():
            return str(release / name)
    raise FileNotFoundError("Build the core first: cargo build --release (in core/)")


lib = c.CDLL(_find())


def _bind(name, restype, *argtypes):
    fn = getattr(lib, name)
    fn.restype, fn.argtypes = restype, list(argtypes)
    return fn


D, I64, U8 = c.c_double, c.c_int64, c.c_uint8
PD = c.POINTER(D)

exit_unix = _bind("rl_exit_unix", I64, I64, c.c_uint32)
declare_ms = _bind("rl_declare_ms", I64, I64)
is_provisional = _bind("rl_is_provisional", U8, I64)
ground_strength = _bind("rl_ground_strength", D, D, D, D)
air_strength = _bind("rl_air_strength", D, D)
naval_strength = _bind("rl_naval_strength", D, D)
win_chance = _bind("rl_win_chance", D, D, D)
loot_predict = _bind("rl_loot_predict", D, D, D, D, D)
in_range = _bind("rl_in_range", U8, D, D, D, D)
_market_value = _bind("rl_market_value", D, PD, PD, c.c_size_t)
loot_baseline = _bind("rl_loot_baseline", D, D, U8, U8, U8, U8)


def market_value(amounts: list[float], prices: list[float]) -> float:
    n = min(len(amounts), len(prices))
    return _market_value((D * n)(*amounts[:n]), (D * n)(*prices[:n]), n)
