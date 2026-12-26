//! Turns change on even UTC hours; 00:00 UTC is the (longer) day change.

pub const TURN_SECS: i64 = 2 * 3600;
pub const DAY_SECS: i64 = 24 * 3600;
/// A regular turn finishes processing 30 s after the hour.
pub const TURN_END_MS: i64 = 30_000;
/// Day change finishes 10 minutes after the hour.
pub const DAY_END_MS: i64 = 10 * 60_000;
/// The new turn starts a fraction of a second after the clock reaches the mark.
pub const SETTLE_MS: i64 = 500;

/// Unix time (s) of the turn boundary at which protection with `turns` left ends.
/// Returns 0 when there is no protection.
pub fn exit_unix(now: i64, turns: u32) -> i64 {
    if turns == 0 {
        0
    } else {
        (now.div_euclid(TURN_SECS) + i64::from(turns)) * TURN_SECS
    }
}

pub fn is_day_change(boundary: i64) -> bool {
    boundary.rem_euclid(DAY_SECS) == 0
}

/// The moment (unix ms) at which to click "Declare".
pub fn declare_ms(boundary: i64) -> i64 {
    let end = if is_day_change(boundary) { DAY_END_MS } else { TURN_END_MS };
    boundary * 1000 + end + SETTLE_MS
}

/// Just after a turn change the API may still report the previous turn counts.
pub fn is_provisional(now: i64) -> bool {
    let boundary = now.div_euclid(TURN_SECS) * TURN_SECS;
    let window = if is_day_change(boundary) { 15 * 60 } else { 10 * 60 };
    now - boundary < window
}

#[cfg(test)]
mod tests {
    use super::*;

    const MIDNIGHT: i64 = 1_798_243_200; // 2026-12-26 00:00:00 UTC

    #[test]
    fn exit_is_the_nth_boundary() {
        assert_eq!(MIDNIGHT % DAY_SECS, 0);
        let now = MIDNIGHT + 5 * 3600 + 17; // 05:00:17
        assert_eq!(exit_unix(now, 1), MIDNIGHT + 6 * 3600);
        assert_eq!(exit_unix(now, 3), MIDNIGHT + 10 * 3600);
        assert_eq!(exit_unix(now, 0), 0);
        // exactly on a boundary the next one is two hours later
        assert_eq!(exit_unix(MIDNIGHT, 1), MIDNIGHT + TURN_SECS);
    }

    #[test]
    fn declare_time_regular_and_day_change() {
        let six = MIDNIGHT + 6 * 3600;
        assert_eq!(declare_ms(six), six * 1000 + 30_500);
        assert_eq!(declare_ms(MIDNIGHT), MIDNIGHT * 1000 + 600_500);
    }

    #[test]
    fn provisional_window() {
        assert!(is_provisional(MIDNIGHT + 14 * 60));
        assert!(!is_provisional(MIDNIGHT + 16 * 60));
        assert!(is_provisional(MIDNIGHT + 2 * 3600 + 9 * 60));
        assert!(!is_provisional(MIDNIGHT + 2 * 3600 + 11 * 60));
    }
}
