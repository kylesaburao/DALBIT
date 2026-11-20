//! The machine-wide pool of thread slots shared by the heavy offline processes of every worktree, a port of
//! `studio/gates/machine_lock.py` (its module docstring is the protocol): Python and Rust processes take slots from
//! one pool.
//!
//! The pool at a path is a queue file (the path itself), a gate file (path + [`GATE_SUFFIX`]) and one slot file per
//! slot ([`slot_path`]), each taken with flock(2) (std's `File::lock` family), so the OS frees a killed process's
//! slots. [`Pool::take`] follows Python's `_take_machine_slot` step for step, and prints [`LOCK_WAITING`] and
//! [`LOCK_TAKEN`] once per [`Pool`]. [`hold_full_suite`] takes the one full-suite lock and [`probe_full_suite`]
//! says who holds it.
//!
//! **A process that takes more than one slot takes them all in one [`Pool::take_many`] call**, never through repeated
//! [`Pool::take`] calls. Takers of several slots wait while holding some of them, so two such takers could each hold
//! part of the pool and wait on each other forever (hold and wait). [`Pool::take_many`] holds the multi-take lock
//! ([`multi_path`], beside the queue file) while it takes its slots, so multi-slot takers go one at a time, and only
//! one of them ever waits while holding slots. Every other holder takes one slot and never waits while holding it, so
//! the waiting taker always gets its slots. Python's users (machine_lock.py's callers) take one slot
//! per process and need no multi-take lock.
//!
//! Every constant of the port carries the Python name and value; the interop tests compare them with the Python
//! module. The multi-take constants ([`MULTI_SUFFIX`], [`MULTI_WAITING`]) are Rust only.
//!
//! Also Rust only: [`held_slots`] and [`LOCK_SLOTS_ENV`], how many slots a parent holds for its children, and
//! [`POOL_FILE_ENV`] (`held`); and the machine's landing lock and its queue ([`LandingQueue`], `landing`).

mod files;
mod full_suite;
mod held;
mod landing;
mod lines;
mod multi;
mod pool;
mod wait;

use std::ffi::OsString;
use std::io;
use std::path::{Path, PathBuf};
use std::process::Command;

pub use full_suite::{hold_full_suite, probe_full_suite};
pub use held::{HELD_SLOTS_UNSAID, LOCK_SLOTS_ENV, POOL_FILE_ENV, held_slots};
pub use landing::{
    LANDING_HOLDER, LANDING_LOCK, LANDING_LOCK_ENV, LANDING_POSITION, LANDING_QUEUE_SUFFIX, LandingQueue, Position,
    Ticket, landing_holder,
};
pub use lines::{Lock, LockLine, lock_line};
pub use multi::multi_path;
pub use pool::{Pool, Slot, SlotGuard};

use crate::template::fill;

/// Defines the full run lock's path once, so [`FULL_SUITE_LOCK`] can be built from it at compile time.
macro_rules! full_run_lock {
    () => {
        "/private/tmp/moonlight-full-suite.lock"
    };
}

/// The machine pool's queue file; its gate and slot files sit beside it.
pub const FULL_RUN_LOCK: &str = full_run_lock!();
/// A slot file's suffix before its index ([`slot_path`]).
pub const SLOT_SUFFIX: &str = ".slot";
/// The gate file's suffix, held only while grabbing slots without blocking.
pub const GATE_SUFFIX: &str = ".gate";
/// CPU cores the pool leaves free: "What I intended was MAX_CPU_CORES - 2 parallel "threads" could be happening at
/// the same time" (the user, 2026-11-01).
pub const ANALYZE_FREE_CORES: usize = 2;
/// Slots per counted core: "increase test slot cap to 48" (the user, 2026-11-19), which is 3 x (18 - 2) on an 18-core
/// machine. The frozen Python `studio/gates/machine_lock.py` stays at 2 per core: its users take only slots 0 to 31, a
/// subset of the same lock files, so the two share one pool.
pub const SLOTS_PER_CORE: usize = 3;
/// The mode lock files are created with.
pub const LOCK_FILE_MODE: u32 = 0o644;
/// A lock file's holder details (`holder_details`).
pub const LOCK_HOLDER: &str = "pid {pid} in {cwd} since {start}";
/// One holder of several slots in [`LOCK_WAITING`].
pub const LOCK_HOLDER_SLOTS: &str = "{holder} ({count} slots)";
/// Joins the holders in [`LOCK_WAITING`].
pub const LOCK_HOLDER_SEPARATOR: &str = "; ";
/// The queue file's holder in [`LOCK_WAITING`].
pub const LOCK_HOLDER_QUEUE: &str = "{holder} (holding the queue)";
/// A lock file whose holder has not written its details yet.
pub const LOCK_HOLDER_UNKNOWN: &str = "a run that has not written its details yet";
/// Printed once per [`Pool`] the first time it can't take a slot at once.
pub const LOCK_WAITING: &str = "waiting for lock {path} ({free} of {size} slots free; held by {holders})";
/// Printed once per [`Pool`] when a taker that waited has its slot.
pub const LOCK_TAKEN: &str = "lock taken";
/// The pid of the parent that holds the slot this process runs on ([`held_env`]).
pub const LOCK_HELD_ENV: &str = "MOONLIGHT_LOCK_HELD";
/// The machine's one full-suite lock: "At most one full suite runs on the machine at a time" (the user, 2026-11-09,
/// docs/BUILDER.md "Heavy runs" item 2).
pub const FULL_SUITE_LOCK: &str = concat!(full_run_lock!(), ".fullsuite");
/// The pid of the full run whose suites this process runs under.
pub const FULL_SUITE_HELD_ENV: &str = "MOONLIGHT_FULL_SUITE_HELD";
/// Printed once when [`hold_full_suite`] has to wait.
pub const FULL_SUITE_WAITING: &str =
    "waiting for the full-suite lock {path}: one full run_suites at a time on this machine; held by {holder}";
/// Printed once [`hold_full_suite`] has the lock after waiting.
pub const FULL_SUITE_TAKEN: &str = "full-suite lock taken";
/// The multi-take lock file's suffix ([`multi_path`]), held by [`Pool::take_many`] while it takes its slots.
pub const MULTI_SUFFIX: &str = ".multi";
/// Printed once per [`Pool`] when [`Pool::take_many`] waits on the multi-take lock.
pub const MULTI_WAITING: &str =
    "waiting for the multi-slot lock {path}: one multi-slot taker at a time; held by {holder}";

/// Python's `datetime.isoformat(timespec="seconds")` for an aware local time, e.g. `2026-11-11T14:03:22-08:00`.
const START_FORMAT: &str = "%Y-%m-%dT%H:%M:%S%:z";
/// The newline that ends holder details.
const HOLDER_END: &str = "\n";
/// CPUs counted when the OS can't say, like Python's `os.cpu_count() or 1`.
const UNKNOWN_CPUS: usize = 1;
/// The smallest pool.
const MIN_POOL_SIZE: usize = 1;

/// This process's holder line ([`LOCK_HOLDER`]) for a lock file, with a newline: its pid, working directory and the
/// local start time with its UTC offset.
pub fn holder_details() -> io::Result<String> {
    let start = chrono::Local::now().format(START_FORMAT).to_string();
    let cwd = std::env::current_dir()?;
    let pid = std::process::id().to_string();
    let cwd = cwd.to_string_lossy();
    Ok(fill(LOCK_HOLDER, &[("pid", &pid), ("cwd", &cwd), ("start", &start)]) + HOLDER_END)
}

/// The number of slots in the machine's pool: [`SLOTS_PER_CORE`] times the logical CPUs (Python's `os.cpu_count()`)
/// minus [`ANALYZE_FREE_CORES`], at least 1.
pub fn pool_size() -> usize {
    let cpus = std::thread::available_parallelism().map_or(UNKNOWN_CPUS, usize::from);
    MIN_POOL_SIZE.max(SLOTS_PER_CORE * cpus.saturating_sub(ANALYZE_FREE_CORES))
}

/// The slot file for slot `index` of the pool at `path`.
pub fn slot_path(path: &Path, index: usize) -> PathBuf {
    let mut name = path.as_os_str().to_owned();
    name.push(SLOT_SUFFIX);
    name.push(index.to_string());
    PathBuf::from(name)
}

/// True when the environment (`lookup`, e.g. `|name| std::env::var_os(name)`) carries [`LOCK_HELD_ENV`] with a pid,
/// a non-empty run of digits: a parent holds the slot this process runs on.
pub fn held_by_ancestor(lookup: impl Fn(&str) -> Option<OsString>) -> bool {
    lookup(LOCK_HELD_ENV)
        .and_then(|value| value.into_string().ok())
        .is_some_and(|value| !value.is_empty() && value.bytes().all(|byte| byte.is_ascii_digit()))
}

/// 1 when this process runs on a slot its parent holds ([`held_by_ancestor`]), else 0: the `inherited` count for
/// [`Pool::new`].
pub fn inherited_slots(lookup: impl Fn(&str) -> Option<OsString>) -> usize {
    usize::from(held_by_ancestor(lookup))
}

/// Sets [`LOCK_HELD_ENV`] to this process's pid on a heavy child's command, so the child inherits the slot this
/// process holds.
pub fn held_env(command: &mut Command) -> &mut Command {
    command.env(LOCK_HELD_ENV, std::process::id().to_string())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn env_with(value: Option<&str>) -> impl Fn(&str) -> Option<OsString> {
        let value = value.map(OsString::from);
        move |name| if name == LOCK_HELD_ENV { value.clone() } else { None }
    }

    #[test]
    fn held_by_ancestor_needs_a_pid() {
        assert!(held_by_ancestor(env_with(Some("4242"))));
        assert!(held_by_ancestor(env_with(Some("0"))));
        assert!(!held_by_ancestor(env_with(None)));
        assert!(!held_by_ancestor(env_with(Some(""))));
        assert!(!held_by_ancestor(env_with(Some("-1"))));
        assert!(!held_by_ancestor(env_with(Some(" 42"))));
        assert!(!held_by_ancestor(env_with(Some("4a"))));
        assert_eq!(inherited_slots(env_with(Some("17"))), 1);
        assert_eq!(inherited_slots(env_with(Some("x"))), 0);
    }

    #[test]
    fn held_env_sets_own_pid() {
        let mut command = Command::new("true");
        held_env(&mut command);
        let pid = OsString::from(std::process::id().to_string());
        let set: Vec<_> = command.get_envs().collect();
        assert_eq!(set, vec![(std::ffi::OsStr::new(LOCK_HELD_ENV), Some(pid.as_os_str()))]);
    }

    #[test]
    fn slot_path_appends_suffix_and_index() {
        assert_eq!(
            slot_path(Path::new("/x/pool.lock"), 3),
            PathBuf::from("/x/pool.lock.slot3")
        );
    }

    #[test]
    fn multi_path_appends_suffix() {
        assert_eq!(
            multi_path(Path::new("/x/pool.lock")),
            PathBuf::from("/x/pool.lock.multi")
        );
    }

    #[test]
    fn full_suite_lock_extends_the_run_lock() {
        assert_eq!(FULL_SUITE_LOCK, "/private/tmp/moonlight-full-suite.lock.fullsuite");
        assert!(FULL_SUITE_LOCK.starts_with(FULL_RUN_LOCK));
    }

    #[test]
    fn holder_details_shape() {
        let details = holder_details().unwrap();
        let prefix = format!("pid {} in ", std::process::id());
        assert!(details.starts_with(&prefix), "{details}");
        assert!(details.ends_with('\n'));
        let start = details.trim_end().rsplit(" since ").next().unwrap();
        // 2026-11-11T14:03:22-08:00: 19 characters of date and time, then a signed hh:mm offset.
        assert_eq!(start.len(), 25, "{start}");
        assert!(matches!(&start[19..20], "+" | "-"), "{start}");
        assert_eq!(&start[22..23], ":", "{start}");
    }
}
