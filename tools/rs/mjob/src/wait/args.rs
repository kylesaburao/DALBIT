//! `mwait`'s command line, `mwait <log> <target> <deadline>`, parsed ([`parse`]) and resolved to the log and pid to
//! wait on ([`resolve`]) without waiting.

use std::path::{Path, PathBuf};

use common::deadline::Deadline;
use common::jobs::{JobPaths, parse_meta};

use super::WaitError;

/// The command line's shape, given with a wrong argument count (tools/rs/README.md "mwait" explains it).
pub const USAGE: &str = "usage: mwait <log> <pid|job id|job folder> <deadline: 90s, 20m, 2h or seconds>";
/// The `<log>` that stands for a job's own log.
pub const JOB_LOG: &str = "-";
/// The number of arguments.
const ARG_COUNT: usize = 3;
/// The separator that makes a target a path to a job folder rather than a job id.
const PATH_SEPARATOR: char = '/';

/// What the run is.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Target {
    /// A process id.
    Pid(u32),
    /// An mjob job: its id under the jobs root, or its folder.
    Job(String),
}

/// A parsed command line.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Request {
    /// The log, or `None` for the job's own log ([`JOB_LOG`]).
    pub log: Option<PathBuf>,
    /// The run.
    pub target: Target,
    /// When the wait gives up.
    pub deadline: Deadline,
}

/// The log and pid a wait watches.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Resolved {
    /// The run's log.
    pub log: PathBuf,
    /// The run's process id.
    pub pid: u32,
}

/// Parses `mwait`'s arguments (without the program name).
pub fn parse(args: &[String]) -> Result<Request, WaitError> {
    let [log, target, deadline] = args else {
        return Err(usage(&format!(
            "{ARG_COUNT} arguments expected, {} given; {USAGE}",
            args.len()
        )));
    };
    let deadline: Deadline = deadline.parse().map_err(|error| usage(&format!("{error}")))?;
    let target = if !target.is_empty() && target.bytes().all(|byte| byte.is_ascii_digit()) {
        match target.parse::<u32>() {
            Ok(0) => return Err(usage("pid 0 is not a run")),
            Ok(pid) => Target::Pid(pid),
            Err(_) => return Err(usage(&format!("pid {target} is out of range"))),
        }
    } else if target.is_empty() {
        return Err(usage("empty target"));
    } else {
        Target::Job(target.clone())
    };
    let log = if log == JOB_LOG {
        if let Target::Pid(_) = target {
            return Err(usage("the log `-` needs a job target"));
        }
        None
    } else {
        Some(PathBuf::from(log))
    };
    Ok(Request { log, target, deadline })
}

/// The log and pid of `request`: a job's pid from its meta file, and its log when the request gives `-`. A job is a
/// folder path when it holds a `/`, else an id under `jobs_root`. A log whose folder doesn't exist, or a job whose
/// meta can't be read, is a usage error.
pub fn resolve(request: &Request, jobs_root: &Path) -> Result<Resolved, WaitError> {
    let (pid, job_log) = match &request.target {
        Target::Pid(pid) => (*pid, None),
        Target::Job(job) => {
            let dir = if job.contains(PATH_SEPARATOR) {
                PathBuf::from(job)
            } else {
                jobs_root.join(job)
            };
            let paths = JobPaths::new(&dir);
            let text = std::fs::read_to_string(&paths.meta)
                .map_err(|error| usage(&format!("job {job}: {}: {error}", paths.meta.display())))?;
            let meta = parse_meta(&text).map_err(|error| usage(&format!("job {job}: {error}")))?;
            (meta.pid, Some(paths.log))
        }
    };
    let log = match (&request.log, job_log) {
        (Some(log), _) => log.clone(),
        (None, Some(log)) => log,
        (None, None) => return Err(usage("the log `-` needs a job target")),
    };
    let folder = log.parent().unwrap_or(Path::new(""));
    if !folder.as_os_str().is_empty() && !folder.is_dir() {
        return Err(usage(&format!("the log's folder {} doesn't exist", folder.display())));
    }
    if pid == 0 {
        return Err(usage("pid 0 is not a run"));
    }
    Ok(Resolved { log, pid })
}

fn usage(reason: &str) -> WaitError {
    WaitError::Usage(reason.to_owned())
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(list: &[&str]) -> Vec<String> {
        list.iter().map(|&arg| arg.to_owned()).collect()
    }

    #[test]
    fn parses_pid_and_job_targets() {
        let request = parse(&args(&["/x/run.log", "4242", "90s"])).unwrap();
        assert_eq!(request.log, Some(PathBuf::from("/x/run.log")));
        assert_eq!(request.target, Target::Pid(4242));
        assert_eq!(request.deadline.seconds(), 90);
        let request = parse(&args(&["-", "20261111-140322-abc-gate", "2h"])).unwrap();
        assert_eq!(
            (request.log, request.target),
            (None, Target::Job("20261111-140322-abc-gate".to_owned()))
        );
    }

    #[test]
    fn rejects_bad_command_lines() {
        for list in [
            &["a", "1"][..],
            &["a", "1", "5s", "x"],
            &["a", "1", "0"],
            &["a", "1", "soon"],
            &["a", "0", "5s"],
            &["a", "99999999999", "5s"],
            &["-", "42", "5s"],
            &["a", "", "5s"],
        ] {
            assert!(matches!(parse(&args(list)), Err(WaitError::Usage(_))), "{list:?}");
        }
    }

    #[test]
    fn a_log_in_a_missing_folder_is_a_usage_error() {
        let request = parse(&args(&["/no/such/folder/run.log", "42", "5s"])).unwrap();
        assert!(matches!(
            resolve(&request, Path::new("/none")),
            Err(WaitError::Usage(_))
        ));
        let request = parse(&args(&["run.log", "42", "5s"])).unwrap();
        assert_eq!(
            resolve(&request, Path::new("/none")).unwrap(),
            Resolved {
                log: PathBuf::from("run.log"),
                pid: 42
            }
        );
    }
}
