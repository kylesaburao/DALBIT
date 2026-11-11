//! When a flush is due: the last flush's time is a stamp file beside the flush lock (unix milliseconds as text),
//! written by every flush, the server's included. A self-flush runs only when the stamp is [`FLUSH_INTERVAL`] old or
//! more, and an mcheck call starts it as a detached child so the call returns at once.

use std::fs;
use std::io;
use std::os::unix::process::CommandExt;
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::{Duration, SystemTime, UNIX_EPOCH};

use crate::root::ROOT_ENV;

/// The most time between flushes while events arrive (the user, 2026-11-11: every event reaches git within 30 s).
pub const FLUSH_INTERVAL: Duration = Duration::from_secs(30);
/// The subcommand and flag a self-flush runs.
pub const FLUSH_ARGS: [&str; 2] = ["flush", "--if-due"];
/// The temp file a stamp is written to before it is renamed over the stamp.
const STAMP_TEMP_SUFFIX: &str = ".tmp";
/// The process group a detached child leads (0: a new group named by the child's pid).
const OWN_GROUP: i32 = 0;

/// Now, in unix milliseconds.
pub fn now_ms() -> u64 {
    let since = SystemTime::now().duration_since(UNIX_EPOCH).unwrap_or_default();
    u64::try_from(since.as_millis()).unwrap_or(u64::MAX)
}

/// The last flush's time from the stamp at `path`, when it holds one.
pub fn read_stamp(path: &Path) -> Option<u64> {
    fs::read_to_string(path).ok()?.trim().parse().ok()
}

/// Writes `ms` as the last flush's time (to a temp file renamed over the stamp, so a reader sees a whole stamp).
pub fn write_stamp(path: &Path, ms: u64) -> io::Result<()> {
    let mut temp = path.as_os_str().to_owned();
    temp.push(STAMP_TEMP_SUFFIX);
    fs::write(&temp, format!("{ms}\n"))?;
    fs::rename(&temp, path)
}

/// True when a flush is due at `now`: no stamp, a stamp [`FLUSH_INTERVAL`] old or more, or one in the future (the
/// clock went back).
pub fn is_due(last: Option<u64>, now: u64) -> bool {
    let interval = u64::try_from(FLUSH_INTERVAL.as_millis()).unwrap_or(u64::MAX);
    last.is_none_or(|last| last > now || now - last >= interval)
}

/// Starts `mcheck flush --if-due` for `root` as a detached child (its own process group, no stdin, stdout or
/// stderr) when the stamp at `stamp` says a flush is due, and returns at once: true when a child was started.
/// Every failure is ignored, as the notify's are.
pub fn spawn_if_due(root: &Path, stamp: &Path) -> bool {
    if !is_due(read_stamp(stamp), now_ms()) {
        return false;
    }
    let Ok(exe) = std::env::current_exe() else {
        return false;
    };
    // The child outlives this process, which exits at once; init reaps it.
    #[allow(clippy::zombie_processes)]
    let started = Command::new(exe)
        .args(FLUSH_ARGS)
        .env(ROOT_ENV, root)
        .current_dir(root)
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
        let interval = FLUSH_INTERVAL.as_millis() as u64;
        let now = 1_800_000_000_000;
        assert!(is_due(None, now));
        assert!(!is_due(Some(now - 1_000), now));
        assert!(!is_due(Some(now - interval + 1), now));
        assert!(is_due(Some(now - interval), now));
        assert!(is_due(Some(now - interval - 1_000), now));
        assert!(is_due(Some(now + 5_000), now));
    }
}
