//! Attack outcomes, resistance damage and the chance of beiging a defender.
//! Damage per roll result and MAP costs follow the CTOwned war guides.
//! Unit losses and control effects (air superiority and so on) are not modelled.

/// Ground, air, naval.
pub const COST: [usize; 3] = [3, 4, 4];
/// Resistance removed by 0..=3 winning rolls, per attack kind.
pub const DAMAGE: [[usize; 4]; 3] = [[0, 4, 7, 10], [0, 6, 9, 12], [0, 8, 11, 14]];
pub const NO_MOVE: u8 = 255;
const MAX_MAPS: usize = 96;

/// Probability of exactly `wins` out of three rolls, each won with chance `p`.
pub fn outcome(p: f64, wins: u8) -> f64 {
    let p = p.clamp(0.0, 1.0);
    let q = 1.0 - p;
    match wins {
        0 => q * q * q,
        1 => 3.0 * p * q * q,
        2 => 3.0 * p * p * q,
        3 => p * p * p,
        _ => 0.0,
    }
}

/// Best chance of removing `resistance` with `maps` action points, choosing
/// each attack after seeing the last result. Returns the chance and first attack.
pub fn beige(chances: [f64; 3], maps: u32, resistance: u32) -> (f64, u8) {
    let maps = (maps as usize).min(MAX_MAPS);
    let resistance = (resistance as usize).min(100);
    if resistance == 0 {
        return (1.0, NO_MOVE);
    }
    let odds = chances.map(|p| [0u8, 1, 2, 3].map(|w| outcome(p, w)));
    let mut value = vec![[0.0f64; 101]; maps + 1];
    let mut first = NO_MOVE;
    for m in 0..=maps {
        value[m][0] = 1.0;
        for r in 1..=resistance {
            let (mut best, mut pick) = (0.0, NO_MOVE);
            for kind in 0..3 {
                if COST[kind] > m {
                    continue;
                }
                let v: f64 = (0..4)
                    .map(|w| odds[kind][w] * value[m - COST[kind]][r.saturating_sub(DAMAGE[kind][w])])
                    .sum();
                if v > best + 1e-12 {
                    best = v;
                    pick = kind as u8;
                }
            }
            value[m][r] = best;
            if m == maps && r == resistance {
                first = pick;
            }
        }
    }
    (value[maps][resistance].clamp(0.0, 1.0), first)
}

/// The attack that removes `resistance` with the fewest MAPs on average, and
/// that average. `NO_MOVE` if no attack can win a single roll.
pub fn fastest(chances: [f64; 3], resistance: u32) -> (f64, u8) {
    let resistance = (resistance as usize).min(100);
    let odds = chances.map(|p| [0u8, 1, 2, 3].map(|w| outcome(p, w)));
    let mut cost = [0.0f64; 101];
    let mut first = NO_MOVE;
    for r in 1..=resistance {
        let (mut best, mut pick) = (f64::INFINITY, NO_MOVE);
        for kind in 0..3 {
            let miss = odds[kind][0];
            if miss >= 1.0 - 1e-9 {
                continue;
            }
            // A failed attack leaves the same resistance, so solve for E[r].
            let rest: f64 = (1..4)
                .map(|w| odds[kind][w] * cost[r.saturating_sub(DAMAGE[kind][w])])
                .sum();
            let expected = (COST[kind] as f64 + rest) / (1.0 - miss);
            if expected < best - 1e-9 {
                best = expected;
                pick = kind as u8;
            }
        }
        cost[r] = best;
        first = pick;
    }
    (cost[resistance], first)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn outcomes_sum_to_one() {
        let total: f64 = (0..4).map(|w| outcome(0.63, w)).sum();
        assert!((total - 1.0).abs() < 1e-12);
    }

    #[test]
    fn perfect_beige_needs_29_maps() {
        assert_eq!(beige([1.0; 3], 28, 100).0, 0.0);
        assert!((beige([1.0; 3], 29, 100).0 - 1.0).abs() < 1e-9);
    }

    #[test]
    fn fewest_maps() {
        assert_eq!(fastest([1.0; 3], 100), (29.0, fastest([1.0; 3], 100).1));
        assert_eq!(fastest([1.0; 3], 10), (3.0, 0));
        assert_eq!(fastest([0.0; 3], 100).1, NO_MOVE);
        assert!(fastest([0.6; 3], 100).0 > 29.0);
    }

    #[test]
    fn picks_the_only_useful_attack() {
        assert_eq!(beige([0.0, 0.0, 1.0], 4, 10), (1.0, 2));
        assert_eq!(beige([0.0; 3], 12, 100), (0.0, NO_MOVE));
    }
}
