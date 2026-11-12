//! What a holder of several slots tells the processes it runs (Rust only; Python's users take one slot per process):
//! how many slots it holds ([`LOCK_SLOTS_ENV`], beside [`super::LOCK_HELD_ENV`]), so a child under them takes none of
//! its own and sizes its threads to them ([`held_slots`]); and the override of the pool's path ([`POOL_FILE_ENV`]) that
//! keeps a test's runs off the machine's pool.

use std::ffi::OsString;

use super::held_by_ancestor;

/// The number of slots the parent named by [`super::LOCK_HELD_ENV`] holds for this process. A parent that sets
/// [`super::LOCK_HELD_ENV`] without it holds one slot ([`HELD_SLOTS_UNSAID`]).
pub const LOCK_SLOTS_ENV: &str = "MOONLIGHT_LOCK_SLOTS";
/// Overrides the machine pool's path ([`super::FULL_RUN_LOCK`]), so a test of a binary that takes slots never
/// touches the machine's pool; the Python has no such override and never needs one.
pub const POOL_FILE_ENV: &str = "MOONLIGHT_POOL_FILE";
/// The slots a parent holds when it sets [`super::LOCK_HELD_ENV`] but no readable [`LOCK_SLOTS_ENV`]: the one slot
/// [`super::inherited_slots`] counts.
pub const HELD_SLOTS_UNSAID: usize = 1;

/// The slots an ancestor holds for this process: 0 when [`held_by_ancestor`] is false, else [`LOCK_SLOTS_ENV`]'s
/// positive count, or [`HELD_SLOTS_UNSAID`] when it is missing, zero or not a number.
pub fn held_slots(lookup: impl Fn(&str) -> Option<OsString>) -> usize {
    if !held_by_ancestor(&lookup) {
        return 0;
    }
    lookup(LOCK_SLOTS_ENV)
        .and_then(|value| value.into_string().ok())
        .and_then(|value| value.parse::<usize>().ok())
        .filter(|count| *count > 0)
        .unwrap_or(HELD_SLOTS_UNSAID)
}

#[cfg(test)]
mod tests {
    use super::super::LOCK_HELD_ENV;
    use super::*;

    fn env_with(held: Option<&str>, slots: Option<&str>) -> impl Fn(&str) -> Option<OsString> {
        let held = held.map(OsString::from);
        let slots = slots.map(OsString::from);
        move |name| match name {
            LOCK_HELD_ENV => held.clone(),
            LOCK_SLOTS_ENV => slots.clone(),
            _ => None,
        }
    }

    #[test]
    fn held_slots_reads_the_count_under_a_holder_only() {
        assert_eq!(held_slots(env_with(None, Some("8"))), 0);
        assert_eq!(held_slots(env_with(Some("x"), Some("8"))), 0);
        assert_eq!(held_slots(env_with(Some("42"), Some("8"))), 8);
        assert_eq!(held_slots(env_with(Some("42"), None)), HELD_SLOTS_UNSAID);
        assert_eq!(held_slots(env_with(Some("42"), Some("0"))), HELD_SLOTS_UNSAID);
        assert_eq!(held_slots(env_with(Some("42"), Some("-3"))), HELD_SLOTS_UNSAID);
    }
}
