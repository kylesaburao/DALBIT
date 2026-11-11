//! `mjob`'s command line, parsed without running anything.

use crate::runner::{Request, STEP_FAILED_EXIT};

/// The help text; [`EXIT_FIELD`] stands for [`STEP_FAILED_EXIT`] ([`usage`]).
const USAGE: &str = "\
mjob: runs a named check against a sha in its own worktree on the machine pool (tools/rs/README.md \"mjob\").

usage:
  mjob run [--keep] <ref> <check> [args...]
      Resolve <ref> to a sha, add a detached worktree at it under the job's folder, hold the check's slots, run the
      check there with its output in the job's log, write the grouped report, remove the worktree (--keep keeps it),
      then end the log on `DONE exit <code>`. Prints the job id, log, status file, pid and wait command at once, and
      the report at the end. Exits with the check's code ({exit} when an mjob step failed). Run it as its own
      background job.
  mjob checks
      List the checks.
  mjob --help
      This text.
";
/// Where [`USAGE`] names the exit code of a failed mjob step.
const EXIT_FIELD: &str = "{exit}";

/// The help text.
pub fn usage() -> String {
    USAGE.replace(EXIT_FIELD, &STEP_FAILED_EXIT.to_string())
}

/// The run command.
pub const RUN: &str = "run";
/// The checks command.
pub const CHECKS: &str = "checks";
/// Keeps the job's worktree.
pub const KEEP: &str = "--keep";
/// Ask for the help text.
pub const HELP: [&str; 3] = ["--help", "-h", "help"];

/// What the command line asks for.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Action {
    /// Print the help text ([`usage`]).
    Help,
    /// List the checks.
    Checks,
    /// Run a job.
    Run {
        /// Keep the worktree.
        keep: bool,
        /// The job.
        request: Request,
    },
}

/// Parses the arguments after the program name; the error is a one-line reason.
pub fn parse(args: &[String]) -> Result<Action, String> {
    let Some((command, rest)) = args.split_first() else {
        return Ok(Action::Help);
    };
    match command.as_str() {
        name if HELP.contains(&name) => Ok(Action::Help),
        CHECKS if rest.is_empty() => Ok(Action::Checks),
        RUN => parse_run(rest),
        other => Err(format!("unknown command {other:?}")),
    }
}

fn parse_run(args: &[String]) -> Result<Action, String> {
    let (keep, args) = match args.split_first() {
        Some((first, rest)) if first == KEEP => (true, rest),
        _ => (false, args),
    };
    match args {
        [reference, check, extra @ ..] => Ok(Action::Run {
            keep,
            request: Request {
                reference: reference.clone(),
                check: check.clone(),
                args: extra.to_vec(),
            },
        }),
        _ => Err(format!("{RUN} needs <ref> and <check>")),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn args(parts: &[&str]) -> Vec<String> {
        parts.iter().map(|part| (*part).to_owned()).collect()
    }

    #[test]
    fn parses_run_with_keep_and_extra_args() {
        assert_eq!(
            parse(&args(&["run", "--keep", "HEAD", "suites", "npc", "--keep"])),
            Ok(Action::Run {
                keep: true,
                request: Request {
                    reference: "HEAD".to_owned(),
                    check: "suites".to_owned(),
                    args: args(&["npc", "--keep"]),
                },
            })
        );
        assert!(matches!(
            parse(&args(&["run", "main", "gate"])),
            Ok(Action::Run { keep: false, .. })
        ));
    }

    #[test]
    fn usage_names_the_step_exit() {
        assert!(usage().contains(&format!("({STEP_FAILED_EXIT} when an mjob step failed)")));
    }

    #[test]
    fn help_checks_and_errors() {
        assert_eq!(parse(&[]), Ok(Action::Help));
        assert_eq!(parse(&args(&["--help"])), Ok(Action::Help));
        assert_eq!(parse(&args(&["checks"])), Ok(Action::Checks));
        assert!(parse(&args(&["checks", "x"])).is_err());
        assert!(parse(&args(&["run", "HEAD"])).is_err());
        assert!(parse(&args(&["go"])).is_err());
    }
}
