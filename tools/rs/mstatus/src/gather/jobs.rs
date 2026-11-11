//! The jobs block: every job folder under the jobs root, from its meta file and status file. A job's pid is checked
//! with `kill -0` as a child process. A missing jobs root is an empty block and is never created.

use std::io;
use std::path::Path;
use std::process::{Command, Stdio};
use std::time::UNIX_EPOCH;

use common::jobs::{JobPaths, parse_meta, short_sha};
use common::status::{self, Status};

use crate::model::{JobRow, JobState, Jobs};
use crate::select::{ROW_LIMIT, jobs as select_jobs, window_start};

/// The program and argument that test a pid without signalling it.
const KILL: &str = "kill";
const KILL_PROBE: &str = "-0";
/// The check and sha cells of a job whose meta can't be read.
const UNKNOWN: &str = "?";

/// True when the process `pid` is alive (`kill -0 <pid>` succeeds).
pub fn pid_alive(pid: u32) -> bool {
    Command::new(KILL)
        .arg(KILL_PROBE)
        .arg(pid.to_string())
        .stdin(Stdio::null())
        .stdout(Stdio::null())
        .stderr(Stdio::null())
        .status()
        .is_ok_and(|status| status.success())
}

/// A job's state from its status (when read) and whether its pid is alive: done once the status says so, else
/// running while the pid lives, else dead.
pub fn state(status: Option<&Status>, alive: impl FnOnce() -> bool) -> JobState {
    match status.and_then(|status| status.done) {
        Some(code) => JobState::Done(code),
        None if alive() => JobState::Running,
        None => JobState::Dead,
    }
}

/// The row of the job folder `dir` at `now`.
pub fn row(dir: &Path, now: u64, alive: impl Fn(u32) -> bool) -> JobRow {
    let paths = JobPaths::new(dir);
    let name = dir
        .file_name()
        .map(|name| name.to_string_lossy().into_owned())
        .unwrap_or_default();
    let status = status::read(&paths.log).map_err(|error| error.to_string());
    let stage = status
        .as_ref()
        .map(|status| (status.stage.clone(), status.step, status.steps))
        .map_err(Clone::clone);
    let meta = std::fs::read_to_string(&paths.meta)
        .map_err(|error| error.to_string())
        .and_then(|text| parse_meta(&text).map_err(|error| error.to_string()));
    match meta {
        Ok(meta) => {
            let status = status.ok();
            let started = status.as_ref().map_or(meta.started, |status| status.started);
            let state = state(status.as_ref(), || alive(meta.pid));
            let elapsed = match (&state, &status) {
                (JobState::Running, _) => now.saturating_sub(started),
                (_, Some(status)) => status.elapsed,
                (_, None) => 0,
            };
            JobRow {
                id: meta.id,
                check: meta.check,
                short: short_sha(&meta.sha).to_owned(),
                state,
                stage,
                started,
                elapsed,
            }
        }
        Err(reason) => JobRow {
            id: name,
            check: UNKNOWN.to_owned(),
            short: UNKNOWN.to_owned(),
            state: JobState::Unreadable(reason),
            stage,
            started: modified(dir).unwrap_or(now),
            elapsed: 0,
        },
    }
}

/// A folder's modified time in unix seconds.
fn modified(dir: &Path) -> Option<u64> {
    let time = std::fs::metadata(dir).and_then(|meta| meta.modified()).ok()?;
    time.duration_since(UNIX_EPOCH).ok().map(|since| since.as_secs())
}

/// The jobs under `root` at `now`: running first, then those finished within `hours`, at most [`ROW_LIMIT`].
pub fn gather(root: &Path, now: u64, hours: u64, alive: impl Fn(u32) -> bool) -> Result<Jobs, String> {
    let entries = match std::fs::read_dir(root) {
        Ok(entries) => entries,
        Err(error) if error.kind() == io::ErrorKind::NotFound => {
            return Ok(Jobs {
                rows: Vec::new(),
                more: 0,
            });
        }
        Err(error) => return Err(format!("{}: {error}", root.display())),
    };
    let mut rows = Vec::new();
    for entry in entries {
        let entry = entry.map_err(|error| format!("{}: {error}", root.display()))?;
        if entry.file_type().is_ok_and(|kind| kind.is_dir()) {
            rows.push(row(&entry.path(), now, &alive));
        }
    }
    let (rows, more) = select_jobs(rows, window_start(now, hours), ROW_LIMIT);
    Ok(Jobs { rows, more })
}
