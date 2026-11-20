//! Which commits a pass checks (pure: the last sha, the tip and the merge-base git found are passed in).

/// What a pass does about main's tip.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Pick {
    /// Nothing to compare with (no last sha, one git no longer has, or one sharing no history with the tip): the state
    /// starts at the tip and nothing runs.
    Start,
    /// The tip is the last sha: nothing new.
    Idle,
    /// The tip is an ancestor of the last sha (main moved back): nothing new, and the state follows it.
    Rewound,
    /// The commits after `base` up to the tip. `base` is the last sha when main only advanced, else the merge-base of
    /// the last sha and the tip (main moved to a different line).
    Check {
        /// The commit the range starts after.
        base: String,
    },
}

/// The pick for `tip` given the `last` sha checked and `merge_base`, the merge-base of `last` and `tip` (None when git
/// has none, or doesn't know `last`).
pub fn pick(last: Option<&str>, tip: &str, merge_base: Option<&str>) -> Pick {
    let Some(last) = last else {
        return Pick::Start;
    };
    if last == tip {
        return Pick::Idle;
    }
    match merge_base {
        None => Pick::Start,
        Some(base) if base == tip => Pick::Rewound,
        Some(base) => Pick::Check { base: base.to_owned() },
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn no_state_or_no_common_history_starts_at_the_tip() {
        assert_eq!(pick(None, "tip", None), Pick::Start);
        assert_eq!(pick(None, "tip", Some("x")), Pick::Start);
        assert_eq!(pick(Some("last"), "tip", None), Pick::Start);
    }

    #[test]
    fn an_unmoved_tip_is_idle() {
        assert_eq!(pick(Some("tip"), "tip", Some("tip")), Pick::Idle);
    }

    #[test]
    fn an_advanced_tip_checks_from_the_last_sha() {
        // main only advanced: the merge-base of an ancestor and its descendant is the ancestor.
        assert_eq!(
            pick(Some("last"), "tip", Some("last")),
            Pick::Check { base: "last".into() }
        );
    }

    #[test]
    fn a_main_moved_to_another_line_checks_from_the_fork() {
        assert_eq!(
            pick(Some("last"), "tip", Some("fork")),
            Pick::Check { base: "fork".into() }
        );
    }

    #[test]
    fn a_main_moved_back_has_nothing_new() {
        assert_eq!(pick(Some("last"), "tip", Some("tip")), Pick::Rewound);
    }
}
