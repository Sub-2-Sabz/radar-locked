//! Loot estimate: what a plain raid would have taken in the target's last defeat,
//! re-scaled to your own loot bonuses.

pub const WAR_ORDINARY: u8 = 0;
pub const WAR_ATTRITION: u8 = 1;
pub const WAR_RAID: u8 = 2;
pub const POLICY_OTHER: u8 = 0;
pub const POLICY_ATTRITION: u8 = 1;
pub const POLICY_PIRATE: u8 = 2;

/// Market value of looted amounts. `prices[i]` is the price of `amounts[i]`
/// (money has price 1).
pub fn market_value(amounts: &[f64], prices: &[f64]) -> f64 {
    amounts.iter().zip(prices).map(|(a, p)| a * p).sum()
}

fn war_share(war_type: u8, winner_is_attacker: bool) -> f64 {
    match war_type {
        WAR_RAID => 1.0,
        WAR_ORDINARY => 0.5,
        WAR_ATTRITION if winner_is_attacker => 0.25,
        WAR_ATTRITION => 0.5,
        _ => 1.0,
    }
}

fn bonus(policy: u8, advanced_pirate_economy: bool) -> f64 {
    let p = match policy {
        POLICY_ATTRITION => 0.8,
        POLICY_PIRATE => 1.4,
        _ => 1.0,
    };
    p * if advanced_pirate_economy { 1.1 } else { 1.0 }
}

/// Undo the previous winner's bonuses, giving a "plain raid" baseline.
pub fn baseline(value: f64, policy: u8, ape: bool, war_type: u8, winner_is_attacker: bool) -> f64 {
    value.max(0.0) / bonus(policy, ape) / war_share(war_type, winner_is_attacker)
}

/// Apply your own war type and bonuses to a baseline.
pub fn project(base: f64, policy: u8, ape: bool, war_type: u8) -> f64 {
    base * bonus(policy, ape) * war_share(war_type, true)
}

/// Share of holdings left after a defeat (a raid beige takes about 10%).
const KEPT: f64 = 0.9;

/// Expected plain-raid loot now. `last` and `prev` are baselines from the two
/// latest defeats (`prev` <= 0 if unknown). Stock left after the last defeat is
/// assumed to keep growing at the net rate seen between the two, for 30 days at
/// most and never past three times the larger defeat.
pub fn predict(last: f64, prev: f64, days_between: f64, days_since: f64) -> f64 {
    let last = last.max(0.0);
    let growth = if prev > 0.0 && days_between >= 0.5 {
        (last - prev * KEPT).max(0.0) / days_between
    } else {
        0.0
    };
    (last * KEPT + growth * days_since.clamp(0.0, 30.0)).min(last.max(prev) * 3.0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn prediction() {
        assert_eq!(predict(100.0, 0.0, 0.0, 10.0), 90.0);
        // Grew from 90 to 200 in 10 days: 11 a day.
        assert!((predict(200.0, 100.0, 10.0, 5.0) - 235.0).abs() < 1e-9);
        assert_eq!(predict(200.0, 10.0, 1.0, 30.0), 600.0);
        assert_eq!(predict(50.0, 100.0, 10.0, 9.0), 45.0);
    }

    #[test]
    fn value_and_roundtrip() {
        assert_eq!(market_value(&[100.0, 2.0], &[1.0, 50.0]), 200.0);
        let taken = project(10_000_000.0, POLICY_PIRATE, true, WAR_RAID);
        let back = baseline(taken, POLICY_PIRATE, true, WAR_RAID, true);
        assert!((back - 10_000_000.0).abs() < 1e-6);
        assert_eq!(baseline(100.0, POLICY_OTHER, false, WAR_ORDINARY, true), 200.0);
        assert_eq!(baseline(100.0, POLICY_OTHER, false, WAR_ATTRITION, true), 400.0);
        assert_eq!(baseline(100.0, POLICY_OTHER, false, WAR_ATTRITION, false), 200.0);
    }
}
