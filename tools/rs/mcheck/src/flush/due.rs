//! When a flush is due: the last flush's time is a stamp file beside the flush lock (unix milliseconds as text),
//! written by every flush, the server's included. A flush is due when the stamp is the flush interval old or more
//! ([`FLUSH_INTERVAL`], or [`FLUSH_INTERVAL_ENV`]'s milliseconds, which tests set). A call whose notify failed
//! starts `mcheck flush --when-due` as a detached child, so the call returns at once.

use std::ffi::OsStr;
use std::fs;
use std::io;
use std::os::unix::process::CommandExt;
use std::process::{Command, Stdio};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use super::{FLUSH_LOCK_ENV, FlushPaths, lock};
use crate::root::ROOT_ENV;

/// The most time between flushes while events arrive (the user, 2026-11-11: every event reaches git within 30 s).
pub const FLUSH_INTERVAL: Duration = Duration::from_secs(30);
/// The environment variable that overrides [`FLUSH_INTERVAL`] in milliseconds (tests set their own).
pub const FLUSH_INTERVAL_ENV: &str = "MCHECK_FLUSH_INTERVAL_MS";
/// The subcommand and flag a self-flush runs.
pub const SELF_FLUSH_ARGS: [&str; 2] = ["flush", "--when-due"];
/// The temp file a stamp is written to before it is renamed over the stamp.
const STAMP_TEMP_SUFFIX: &str = ".tmp";
/// The process group a detached child leads (0: a new group named by the child's pid).
const OWN_GROUP: i32 = 0;

/// `duration` in whole milliseconds.
pub fn millis(duration: Duration) -> u64 {
    u64::try_from(duration.as_millis()).unwrap_or(u64::MAX)
}

/// The flush interval: [`FLUSH_INTERVAL_ENV`] when it holds a positive number of milliseconds, else
/// [`FLUSH_INTERVAL`].
pub fn interval() -> Duration {
    std::env::var(FLUSH_INTERVAL_ENV)
        .ok()
        .and_then(|text| text.trim().parse::<u64>().ok())
        .filter(|ms| *ms > 0)
        .map_or(FLUSH_INTERVAL, Duration::from_millis)
}

/// Now, in unix milliseconds.
pub fn now_ms() -> u64 {
    millis(SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default())
}

/// The last flush's time from the stamp at `path`, when it holds one.
pub fn read_stamp(path: &std::path::Path) -> Option<u64> {
    fs::read_to_string(path).ok()?.trim().parse().ok()
}

/// Writes `ms` as the last flush's time (to a temp file renamed over the stamp, so a reader sees a whole stamp).
pub fn write_stamp(path: &std::path::Path, ms: u64) -> io::Result<()> {
    let mut temp = path.as_os_str().to_owned();
    temp.push(STAMP_TEMP_SUFFIX);
    fs::write(&temp, format!("{ms}\n"))?;
    fs::rename(&temp, path)
}

/// True when a flush is due at `now`: no stamp, a stamp `interval` old or more, or one in the future (the clock went
/// back).
pub fn is_due(last: Option<u64>, now: u64, interval: Duration) -> bool {
    last.is_none_or(|last| last > now || now - last >= millis(interval))
}

/// Starts `program` (the mcheck binary: the binary's own executable, or mcheck on PATH for a tool that checks in from
/// its own process through [`crate::checkin`]) as `mcheck flush --when-due` for `paths.root`, a detached child (its own
/// process group, no stdin, stdout or stderr, the flush lock's path in [`FLUSH_LOCK_ENV`]), and returns at once,
/// unless no flush is due and a waiter already holds the pending lock: true when a child was started. Every failure is
/// ignored, as the notify's are.
pub fn spawn_self_flush(paths: &FlushPaths, program: &OsStr) -> bool {
    let due = is_due(read_stamp(&paths.stamp), now_ms(), interval());
    if !due && lock::held(&paths.pending) {
        return false;
    }
    // The child outlives this process, which may exit at once; init reaps it.
    #[allow(clippy::zombie_processes)]
    let started = Command::new(program)
        .args(SELF_FLUSH_ARGS)
        .env(ROOT_ENV, &paths.root)
        .env(FLUSH_LOCK_ENV, &paths.lock)
        .current_dir(&paths.root)
        .process_group(OWN_GROUP)
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .spawn()
        .is_ok();
    started
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_flush_is_due_after_the_interval_or_without_a_stamp() {
        let interval = millis(FLUSH_INTERVAL);
        let now = 1_800_000_000_000;
        let due = |last| is_due(last, now, FLUSH_INTERVAL);
        assert!(due(None));
        assert!(!due(Some(now - 1_000)));
        assert!(!due(Some(now - interval + 1)));
        assert!(due(Some(now - interval)));
        assert!(due(Some(now - interval - 1_000)));
        assert!(due(Some(now + 5_000)));
    }
}
