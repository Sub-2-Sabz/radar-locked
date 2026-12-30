//! C ABI. Keep signatures in sync with `app/lib/core/native.dart`
//! and `python/radar_locked/core.py`.

use crate::{battle, combat, loot, turns};

#[no_mangle]
pub extern "C" fn rl_exit_unix(now: i64, turns_left: u32) -> i64 {
    turns::exit_unix(now, turns_left)
}

#[no_mangle]
pub extern "C" fn rl_declare_ms(boundary: i64) -> i64 {
    turns::declare_ms(boundary)
}

#[no_mangle]
pub extern "C" fn rl_is_provisional(now: i64) -> u8 {
    u8::from(turns::is_provisional(now))
}

#[no_mangle]
pub extern "C" fn rl_ground_strength(soldiers: f64, tanks: f64, population: f64) -> f64 {
    combat::ground_strength(soldiers, tanks, population)
}

#[no_mangle]
pub extern "C" fn rl_air_strength(aircraft: f64) -> f64 {
    combat::air_strength(aircraft)
}

#[no_mangle]
pub extern "C" fn rl_naval_strength(ships: f64) -> f64 {
    combat::naval_strength(ships)
}

#[no_mangle]
pub extern "C" fn rl_win_chance(attacker: f64, defender: f64) -> f64 {
    combat::win_chance(attacker, defender)
}

#[no_mangle]
pub extern "C" fn rl_in_range(mine: f64, theirs: f64, low: f64, high: f64) -> u8 {
    u8::from(combat::in_range(mine, theirs, low, high))
}

#[no_mangle]
pub extern "C" fn rl_rank(loot_value: f64, odds: f64, inactive_days: f64) -> f64 {
    combat::rank(loot_value, odds, inactive_days)
}

/// # Safety
/// `amounts` and `prices` must each point to `len` readable doubles.
#[no_mangle]
pub unsafe extern "C" fn rl_market_value(amounts: *const f64, prices: *const f64, len: usize) -> f64 {
    if amounts.is_null() || prices.is_null() {
        return 0.0;
    }
    let a = std::slice::from_raw_parts(amounts, len);
    let p = std::slice::from_raw_parts(prices, len);
    loot::market_value(a, p)
}

#[no_mangle]
pub extern "C" fn rl_loot_baseline(value: f64, policy: u8, ape: u8, war_type: u8, attacker: u8) -> f64 {
    loot::baseline(value, policy, ape != 0, war_type, attacker != 0)
}

#[no_mangle]
pub extern "C" fn rl_loot_project(base: f64, policy: u8, ape: u8, war_type: u8) -> f64 {
    loot::project(base, policy, ape != 0, war_type)
}

#[no_mangle]
pub extern "C" fn rl_outcome(p: f64, wins: u8) -> f64 {
    battle::outcome(p, wins)
}

#[no_mangle]
pub extern "C" fn rl_beige_chance(ground: f64, air: f64, naval: f64, maps: u32, resistance: u32) -> f64 {
    battle::beige([ground, air, naval], maps, resistance).0
}

#[no_mangle]
pub extern "C" fn rl_beige_move(ground: f64, air: f64, naval: f64, maps: u32, resistance: u32) -> u8 {
    battle::beige([ground, air, naval], maps, resistance).1
}

#[no_mangle]
pub extern "C" fn rl_fast_maps(ground: f64, air: f64, naval: f64, resistance: u32) -> f64 {
    battle::fastest([ground, air, naval], resistance).0
}

#[no_mangle]
pub extern "C" fn rl_fast_move(ground: f64, air: f64, naval: f64, resistance: u32) -> u8 {
    battle::fastest([ground, air, naval], resistance).1
}

#[no_mangle]
pub extern "C" fn rl_loot_predict(last: f64, prev: f64, days_between: f64, days_since: f64) -> f64 {
    loot::predict(last, prev, days_between, days_since)
}
