//! The machine-wide jobs folder that `mjob` writes and `mstatus` reads: one folder per job under [`JOBS_ROOT`],
//! holding the job's [`META_FILE`], its log ([`LOG_FILE`], a [`crate::runlog::RunLog`]), the log's status file
//! ([`crate::status`]), the grouped [`REPORT_FILE`], and the job's worktree ([`WORKTREE_DIR`]) while it runs.
//!
//! The meta file holds one `<key> <value>` line per key, in [`JobMeta`]'s field order.

use std::fmt;
use std::io;
use std::path::{Path, PathBuf};

use chrono::{DateTime, Utc};

use crate::status::status_path;

/// Every job's folder sits here, beside the machine lock files, so every worktree's jobs are visible to one reader.
pub const JOBS_ROOT: &str = "/private/tmp/moonlight-jobs";
/// The job's description ([`JobMeta`]).
pub const META_FILE: &str = "job.meta";
/// The job's full log, ending on its DONE line.
pub const LOG_FILE: &str = "job.log";
/// The job's grouped report.
pub const REPORT_FILE: &str = "job.report";
/// The job's detached worktree at its sha.
pub const WORKTREE_DIR: &str = "wt";
/// Characters of a sha shown in job ids and tables.
pub const SHORT_SHA_LEN: usize = 9;
/// The sha piece of a job whose ref did not resolve.
pub const UNRESOLVED_SHA: &str = "unresolved";
/// The UTC start time at the front of a job id, e.g. `20261111-140322`.
pub const ID_TIME_FORMAT: &str = "%Y%m%d-%H%M%S";
/// Joins the pieces of a job id.
pub const ID_SEPARATOR: &str = "-";
/// Between a meta line's key and its value.
pub const META_SEPARATOR: char = ' ';
/// Joins a job's extra arguments in its meta line.
pub const ARGS_SEPARATOR: &str = " ";

/// The meta key of the job id.
pub const KEY_ID: &str = "id";
/// The job's full sha ([`UNRESOLVED_SHA`] when its ref did not resolve).
pub const KEY_SHA: &str = "sha";
/// The ref as given.
pub const KEY_REF: &str = "ref";
/// The check's name.
pub const KEY_CHECK: &str = "check";
/// The check's extra arguments, joined by [`ARGS_SEPARATOR`].
pub const KEY_ARGS: &str = "args";
/// The repo the job's worktree comes from.
pub const KEY_REPO: &str = "repo";
/// The directory mjob was started in.
pub const KEY_CWD: &str = "cwd";
/// mjob's process id.
pub const KEY_PID: &str = "pid";
/// The job's start, in unix seconds.
pub const KEY_STARTED: &str = "started";

/// The files of the job folder `dir`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct JobPaths {
    /// The job's folder.
    pub dir: PathBuf,
    /// [`META_FILE`].
    pub meta: PathBuf,
    /// [`LOG_FILE`].
    pub log: PathBuf,
    /// The log's status file.
    pub status: PathBuf,
    /// [`REPORT_FILE`].
    pub report: PathBuf,
    /// [`WORKTREE_DIR`].
    pub worktree: PathBuf,
}

impl JobPaths {
    /// The paths of the job folder `dir`.
    pub fn new(dir: &Path) -> Self {
        let log = dir.join(LOG_FILE);
        Self {
            dir: dir.to_owned(),
            meta: dir.join(META_FILE),
            status: status_path(&log),
            log,
            report: dir.join(REPORT_FILE),
            worktree: dir.join(WORKTREE_DIR),
        }
    }
}

/// A job id, `<UTC yyyymmdd-HHMMSS>-<short sha>-<check>`, for a job started at `started` (unix seconds). Fails only
/// on a time chrono can't represent.
pub fn job_id(started: u64, sha: &str, check: &str) -> io::Result<String> {
    let time = i64::try_from(started)
        .ok()
        .and_then(|seconds| DateTime::<Utc>::from_timestamp(seconds, 0))
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, format!("job id: bad start time {started}")))?;
    let time = time.format(ID_TIME_FORMAT);
    let short = short_sha(sha);
    Ok(format!("{time}{ID_SEPARATOR}{short}{ID_SEPARATOR}{check}"))
}

/// The first [`SHORT_SHA_LEN`] characters of a hex sha; anything else (e.g. [`UNRESOLVED_SHA`]) as is.
pub fn short_sha(sha: &str) -> &str {
    if sha.bytes().all(|byte| byte.is_ascii_hexdigit()) {
        sha.get(..SHORT_SHA_LEN).unwrap_or(sha)
    } else {
        sha
    }
}

/// A job's meta file.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct JobMeta {
    /// The job id ([`job_id`]).
    pub id: String,
    /// The full sha, or [`UNRESOLVED_SHA`].
    pub sha: String,
    /// The ref as given.
    pub reference: String,
    /// The check's name.
    pub check: String,
    /// The check's extra arguments.
    pub args: Vec<String>,
    /// The repo's top folder.
    pub repo: String,
    /// The directory mjob was started in.
    pub cwd: String,
    /// mjob's process id.
    pub pid: u32,
    /// The start, in unix seconds.
    pub started: u64,
}

impl fmt::Display for JobMeta {
    /// The meta file's text, one `<key> <value>` line per key, each ended by a newline.
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        let sep = META_SEPARATOR;
        let args = self.args.join(ARGS_SEPARATOR);
        let lines: [(&str, &dyn fmt::Display); 9] = [
            (KEY_ID, &self.id),
            (KEY_SHA, &self.sha),
            (KEY_REF, &self.reference),
            (KEY_CHECK, &self.check),
            (KEY_ARGS, &args),
            (KEY_REPO, &self.repo),
            (KEY_CWD, &self.cwd),
            (KEY_PID, &self.pid),
            (KEY_STARTED, &self.started),
        ];
        for (key, value) in lines {
            writeln!(f, "{key}{sep}{value}")?;
        }
        Ok(())
    }
}

/// Why a meta file didn't parse.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct MetaError(pub String);

impl fmt::Display for MetaError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "job meta: {}", self.0)
    }
}

impl std::error::Error for MetaError {}

/// Parses a meta file's text. Every key must be present; unknown keys are ignored. Arguments come back split on
/// whitespace (the file joins them with [`ARGS_SEPARATOR`]).
pub fn parse_meta(text: &str) -> Result<JobMeta, MetaError> {
    let value = |key: &str| {
        text.lines()
            .find_map(|line| match line.split_once(META_SEPARATOR) {
                Some((name, value)) if name == key => Some(value),
                _ if line == key => Some(""),
                _ => None,
            })
            .ok_or_else(|| MetaError(format!("no {key}")))
    };
    let number =
        |key: &str| -> Result<u64, MetaError> { value(key)?.parse().map_err(|_| MetaError(format!("bad {key}"))) };
    let pid = u32::try_from(number(KEY_PID)?).map_err(|_| MetaError(format!("bad {KEY_PID}")))?;
    Ok(JobMeta {
        id: value(KEY_ID)?.to_owned(),
        sha: value(KEY_SHA)?.to_owned(),
        reference: value(KEY_REF)?.to_owned(),
        check: value(KEY_CHECK)?.to_owned(),
        args: value(KEY_ARGS)?.split_whitespace().map(str::to_owned).collect(),
        repo: value(KEY_REPO)?.to_owned(),
        cwd: value(KEY_CWD)?.to_owned(),
        pid,
        started: number(KEY_STARTED)?,
    })
}

#[cfg(test)]
mod tests {
    use super::*;

    fn sample() -> JobMeta {
        JobMeta {
            id: "20261111-140322-c40071b26-suites".to_owned(),
            sha: "c40071b26aaaabbbbccccddddeeeeffff0000111".to_owned(),
            reference: "HEAD".to_owned(),
            check: "suites".to_owned(),
            args: vec!["npc".to_owned(), "lifts".to_owned()],
            repo: "/r".to_owned(),
            cwd: "/r/x".to_owned(),
            pid: 4242,
            started: 1_762_900_000,
        }
    }

    #[test]
    fn id_shape() {
        // 2026-11-11 14:03:22 UTC.
        let at = 1_794_405_802;
        assert_eq!(
            job_id(at, "c40071b26aaaabbbb", "full-suite").unwrap(),
            "20261111-140322-c40071b26-full-suite"
        );
        assert_eq!(
            job_id(at, UNRESOLVED_SHA, "gate").unwrap(),
            "20261111-140322-unresolved-gate"
        );
        assert!(job_id(u64::MAX, "abc", "gate").is_err());
    }

    #[test]
    fn meta_round_trip() {
        let text = sample().to_string();
        assert!(
            text.starts_with("id 20261111-140322-c40071b26-suites\nsha c40071b26"),
            "{text}"
        );
        assert!(text.contains("\nargs npc lifts\n"), "{text}");
        assert_eq!(parse_meta(&text), Ok(sample()));
        let none = JobMeta {
            args: Vec::new(),
            ..sample()
        };
        assert_eq!(parse_meta(&none.to_string()), Ok(none));
    }

    #[test]
    fn meta_needs_every_key() {
        let text = sample().to_string().replace("pid 4242\n", "");
        assert_eq!(parse_meta(&text), Err(MetaError("no pid".to_owned())));
        let text = sample().to_string().replace("pid 4242", "pid x");
        assert_eq!(parse_meta(&text), Err(MetaError("bad pid".to_owned())));
    }

    #[test]
    fn paths() {
        let paths = JobPaths::new(Path::new("/j/a"));
        assert_eq!(paths.status, PathBuf::from("/j/a/job.log.status"));
        assert_eq!(paths.worktree, PathBuf::from("/j/a/wt"));
        assert_eq!(short_sha("abc"), "abc");
    }
}
