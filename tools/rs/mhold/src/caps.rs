//! How many slots a hold takes and what its command's environment says (pure: the pool's size and the environment
//! are passed in).

use std::ffi::OsString;

use common::machine_lock::{LOCK_HELD_ENV, LOCK_SLOTS_ENV};

/// The slots `check.sh` holds for its fmt, clippy and tests: a quarter of this machine's 32-slot pool (18 cores). The
/// cost audit of 2026-11-11 (cause 1) found four cargo runs live at once, each at cargo's default of one job and one
/// test thread per core and none of them on the pool, with the load at 53 to 72 on 18 cores; at 8 slots each, four
/// such runs fill the pool and later ones queue.
pub const CHECK_SLOTS: usize = 8;
/// The slots a `tools/rs/bin` wrapper holds for its release build of one crate: half of [`CHECK_SLOTS`], since a warm
/// build is a no-op check that should queue for little, and a cold one (a new worktree, as every mjob job is) builds
/// one crate's tree.
pub const BUILD_SLOTS: usize = 4;
/// The variables a hold caps at its thread count: cargo's parallel jobs and the test harness's threads.
pub const CAPPED_ENVS: [&str; 2] = ["CARGO_BUILD_JOBS", "RUST_TEST_THREADS"];

/// What a hold is for, which names its slot count.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Profile {
    /// `check.sh` ([`CHECK_SLOTS`]).
    Check,
    /// A wrapper's build ([`BUILD_SLOTS`]).
    Build,
}

/// The check profile's name on the command line.
pub const PROFILE_CHECK: &str = "check";
/// The build profile's name on the command line.
pub const PROFILE_BUILD: &str = "build";

impl Profile {
    /// The profile named `name`, if any.
    pub fn named(name: &str) -> Option<Self> {
        match name {
            PROFILE_CHECK => Some(Self::Check),
            PROFILE_BUILD => Some(Self::Build),
            _ => None,
        }
    }

    /// The slots it asks for.
    pub fn slots(self) -> usize {
        match self {
            Self::Check => CHECK_SLOTS,
            Self::Build => BUILD_SLOTS,
        }
    }
}

/// A hold's slots and threads.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Plan {
    /// Machine slots to take (in one `take_many` call).
    pub take: usize,
    /// The thread count its command is capped at.
    pub threads: usize,
}

/// The plan for `wanted` slots from a pool of `pool_size` when an ancestor holds `held` slots for this process
/// (`machine_lock::held_slots`). Under an ancestor's slots it takes none, since a taker that holds slots and waits for
/// more could wait on its own ancestors' peers forever (the multi-slot rule), and runs at most `held` threads.
/// Otherwise it takes `wanted`, held at the pool's size, and runs that many threads.
pub fn plan(wanted: usize, pool_size: usize, held: usize) -> Plan {
    if held > 0 {
        return Plan {
            take: 0,
            threads: wanted.min(held),
        };
    }
    let take = wanted.min(pool_size);
    Plan { take, threads: take }
}

/// `current` (a capped variable's value, when set) capped at `threads`: the smaller of the two when `current` is a
/// positive count, else `threads`, so a caller's lower cap (`CARGO_BUILD_JOBS=2`) stands.
pub fn capped(current: Option<OsString>, threads: usize) -> String {
    current
        .and_then(|value| value.into_string().ok())
        .and_then(|value| value.parse::<usize>().ok())
        .filter(|count| *count > 0)
        .map_or(threads, |count| count.min(threads))
        .to_string()
}

/// The variables the hold's command gets: each of [`CAPPED_ENVS`] capped ([`capped`]), and when the hold took slots,
/// [`LOCK_HELD_ENV`] (this process's `pid`) and [`LOCK_SLOTS_ENV`] (the count), so its children inherit them.
pub fn child_env(plan: Plan, pid: u32, lookup: impl Fn(&str) -> Option<OsString>) -> Vec<(String, String)> {
    let threads = plan.threads.max(1);
    let mut env: Vec<(String, String)> = CAPPED_ENVS
        .iter()
        .map(|name| ((*name).to_owned(), capped(lookup(name), threads)))
        .collect();
    if plan.take > 0 {
        env.push((LOCK_HELD_ENV.to_owned(), pid.to_string()));
        env.push((LOCK_SLOTS_ENV.to_owned(), plan.take.to_string()));
    }
    env
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn plan_takes_none_under_an_ancestor() {
        assert_eq!(plan(8, 32, 0), Plan { take: 8, threads: 8 });
        assert_eq!(plan(8, 3, 0), Plan { take: 3, threads: 3 });
        assert_eq!(plan(8, 32, 1), Plan { take: 0, threads: 1 });
        assert_eq!(plan(4, 32, 6), Plan { take: 0, threads: 4 });
    }

    #[test]
    fn capped_keeps_a_lower_cap() {
        assert_eq!(capped(None, 8), "8");
        assert_eq!(capped(Some("2".into()), 8), "2");
        assert_eq!(capped(Some("18".into()), 8), "8");
        assert_eq!(capped(Some("0".into()), 8), "8");
        assert_eq!(capped(Some("many".into()), 8), "8");
    }

    #[test]
    fn child_env_marks_slots_only_when_taken() {
        let env = child_env(Plan { take: 4, threads: 4 }, 77, |name| {
            (name == CAPPED_ENVS[0]).then(|| OsString::from("2"))
        });
        assert_eq!(
            env,
            [
                (CAPPED_ENVS[0].to_owned(), "2".to_owned()),
                (CAPPED_ENVS[1].to_owned(), "4".to_owned()),
                (LOCK_HELD_ENV.to_owned(), "77".to_owned()),
                (LOCK_SLOTS_ENV.to_owned(), "4".to_owned()),
            ]
        );
        let env = child_env(Plan { take: 0, threads: 1 }, 77, |_| None);
        assert_eq!(env.len(), CAPPED_ENVS.len());
        assert!(env.iter().all(|(_, value)| value == "1"));
    }

    #[test]
    fn profiles_by_name() {
        assert_eq!(Profile::named(PROFILE_CHECK).map(Profile::slots), Some(CHECK_SLOTS));
        assert_eq!(Profile::named(PROFILE_BUILD).map(Profile::slots), Some(BUILD_SLOTS));
        assert_eq!(Profile::named("other"), None);
    }
}
