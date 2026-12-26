//! Battle strengths, roll odds, war range and target ranking.

pub fn ground_strength(soldiers: f64, tanks: f64, resisting_population: f64) -> f64 {
    soldiers * 1.75 + tanks * 40.0 + resisting_population * 0.0025
}

pub fn air_strength(aircraft: f64) -> f64 {
    aircraft * 3.0
}

pub fn naval_strength(ships: f64) -> f64 {
    ships * 4.0
}

/// Probability that one attacker roll beats one defender roll, where both roll
/// uniformly between 40 % and 100 % of their strength.
pub fn win_chance(attacker: f64, defender: f64) -> f64 {
    if attacker <= 0.0 {
        return 0.0;
    }
    if defender <= 0.0 {
        return 1.0;
    }
    let (a0, a1) = (0.4 * attacker, attacker);
    let (d0, d1) = (0.4 * defender, defender);
    let mut area = 0.0;
    let (lo, hi) = (a0.max(d0), a1.min(d1));
    if hi > lo {
        area += 0.5 * (hi * hi - lo * lo) - d0 * (hi - lo);
    }
    let above = a0.max(d1);
    if a1 > above {
        area += (d1 - d0) * (a1 - above);
    }
    (area / ((a1 - a0) * (d1 - d0))).clamp(0.0, 1.0)
}

pub fn in_range(mine: f64, theirs: f64, low_mult: f64, high_mult: f64) -> bool {
    theirs >= mine * low_mult && theirs <= mine * high_mult
}

/// Higher is better: loot, discounted by odds, boosted by inactivity.
pub fn rank(loot: f64, odds: f64, inactive_days: f64) -> f64 {
    let odds = odds.clamp(0.0, 1.0);
    let idle = inactive_days.clamp(0.0, 14.0);
    loot.max(0.0) * (0.25 + 0.75 * odds) * (1.0 + idle / 28.0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn odds() {
        assert!((win_chance(100.0, 100.0) - 0.5).abs() < 1e-9);
        assert_eq!(win_chance(0.0, 0.0), 0.0);
        assert_eq!(win_chance(10.0, 0.0), 1.0);
        assert_eq!(win_chance(1000.0, 100.0), 1.0);
        assert_eq!(win_chance(100.0, 1000.0), 0.0);
        let p = win_chance(150.0, 100.0);
        assert!(p > 0.5 && p < 1.0);
        assert!((p + win_chance(100.0, 150.0) - 1.0).abs() < 1e-9);
    }

    #[test]
    fn range() {
        assert!(in_range(1000.0, 750.0, 0.75, 2.5));
        assert!(in_range(1000.0, 2500.0, 0.75, 2.5));
        assert!(!in_range(1000.0, 749.0, 0.75, 2.5));
        assert!(!in_range(1000.0, 2501.0, 0.75, 2.5));
    }
}
