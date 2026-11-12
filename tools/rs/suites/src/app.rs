//! A whole run (run_suites.py `main`): the command line, the late-command check, discovery and selection, the stop on
//! an `--only` name that matches no suite (before `--list` and the hold), `--list`, the first line and `--plan`
//! ([`crate::summary`]), the hold, the stop's trap, the full-suite lock, the parallel run and the DONE line.

use std::ffi::OsString;
use std::fs::File;
use std::io::{self, Write};
use std::path::Path;
use std::sync::Arc;

use common::machine_lock::{
    FULL_RUN_LOCK, FULL_SUITE_HELD_ENV, FULL_SUITE_LOCK, Pool, hold_full_suite, inherited_slots,
};

use whichsuites::hold::{self, HOLD_EXIT, HOLD_FILE_ENV, HoldError};

use crate::checkin::RunCheckIn;
use crate::cli::{self, Args, Parsed, USAGE_EXIT};
use crate::closure;
use crate::consts::{FAIL_EXIT, LIST_LINE};
use crate::error::Error;
use crate::hooks::{CacheHooks, Modes, done_extra};
use crate::outcome::{Outcome, done_line};
use crate::patterns::Patterns;
use crate::prepare;
use crate::printer::Printer;
use crate::procs::Processes;
use crate::repo;
use crate::runner::{ERROR_PREFIX, Run};
use crate::select::{self, Suite};
use crate::selftest::{self, FULL_TAKER_MODE, TAKER_MODE};
use crate::stop;
use crate::summary::plan_line;
use crate::template::fill;
use crate::timing::{STAGE_LOCK, Timing};

/// Overrides the machine pool's path (`FULL_RUN_LOCK`), so a test of this binary never touches the machine's pool; the
/// Python has no such override and never needs one.
pub const POOL_FILE_ENV: &str = "MOONLIGHT_POOL_FILE";
/// Why a hold file that isn't UTF-8 can't be read.
const NOT_UTF8: &str = "not UTF-8";

fn env(name: &str) -> Option<OsString> {
    std::env::var_os(name)
}

fn print_lines<S: AsRef<str>>(lines: &[S]) -> io::Result<()> {
    let mut out = io::stdout().lock();
    for line in lines {
        writeln!(out, "{}", line.as_ref())?;
    }
    out.flush()
}

/// Runs the tool on `argv` (the arguments after the program name); returns the exit code.
pub fn main_with(argv: &[String]) -> i32 {
    if let [mode, path] = argv
        && (mode == TAKER_MODE || mode == FULL_TAKER_MODE)
    {
        return selftest::taker_main(mode, Path::new(path));
    }
    let args = match cli::parse(argv) {
        Parsed::Run(args) => args,
        Parsed::Help(text) => {
            let _ = io::stdout().write_all(text.as_bytes());
            return 0;
        }
        Parsed::Error(text) => {
            let _ = io::stderr().write_all(text.as_bytes());
            return USAGE_EXIT;
        }
    };
    if args.self_test_lock {
        return selftest::self_test_lock();
    }
    match run(&args) {
        Ok(code) => code,
        Err(error) => {
            let _ = writeln!(io::stderr(), "{ERROR_PREFIX}{error}");
            FAIL_EXIT
        }
    }
}

/// The hold's refusal line for this run, or `None` to run. The reach is walked only under a hold that holds a suite,
/// for an `--only` run, as the Python asks which_suites for it only then.
/// A hold file that isn't UTF-8 stops the run with an error (the Python's `read_hold` raises there).
fn refusal(
    args: &Args,
    root: &Path,
    patterns: &Patterns,
    discovered: &[Suite],
    selected: &[&Suite],
) -> Result<Option<String>, Error> {
    let path = hold::hold_path(std::env::var(HOLD_FILE_ENV).ok());
    let held = match hold::read_hold(&path, std::fs::read(&path)) {
        Ok(None) => return Ok(None),
        Ok(Some(held)) => held,
        Err(HoldError::Unreadable(line)) => return Ok(Some(line)),
        Err(HoldError::NotUtf8) => return Err(Error::Read(path, NOT_UTF8.to_owned())),
    };
    let names: Vec<String> = selected.iter().map(|s| s.name.clone()).collect();
    Ok(hold::hold_refusal(&held, !args.only.is_empty(), &names, |names| {
        closure::hold_reach(root, patterns, discovered, names)
    }))
}

fn run(args: &Args) -> Result<i32, Error> {
    let cwd = std::env::current_dir().map_err(|e| Error::io("the current folder", e))?;
    let root = repo::root_of(&cwd)?;
    std::env::set_current_dir(&root).map_err(|e| Error::io("cd to the repo", e))?;
    let patterns = Patterns::new()?;
    let found = select::found(&root, &patterns)?;
    let late = select::late_command_problems(&root, &patterns, &found.tests)?;
    print_lines(&late).map_err(|e| Error::io("stdout", e))?;
    if !late.is_empty() {
        return Ok(FAIL_EXIT);
    }
    let discovered = found.suites;
    let unmatched = select::unmatched(&discovered, &args.only);
    if !unmatched.is_empty() {
        let mut err = io::stderr().lock();
        for name in unmatched {
            writeln!(err, "{}", fill(select::NO_SUITE, &[("name", name)])).map_err(|e| Error::io("stderr", e))?;
        }
        return Ok(FAIL_EXIT);
    }
    let selected = select::select(&discovered, &args.only, &args.skip);
    if args.list {
        let lines: Vec<String> = selected
            .iter()
            .map(|s| fill(LIST_LINE, &[("name", &s.name), ("cmd", &s.cmd)]))
            .collect();
        print_lines(&lines).map_err(|e| Error::io("stdout", e))?;
        return Ok(0);
    }
    let (results, times) = prepare::stores(&root);
    let measured = prepare::measured(selected.iter().copied(), times.as_ref());
    let first = [plan_line(&measured)];
    if args.plan {
        print_lines(&first).map_err(|e| Error::io("stdout", e))?;
        return Ok(0);
    }
    if let Some(line) = refusal(args, &root, &patterns, &discovered, &selected)? {
        print_lines(&[line]).map_err(|e| Error::io("stdout", e))?;
        return Ok(HOLD_EXIT);
    }
    print_lines(&first).map_err(|e| Error::io("stdout", e))?;
    let suites: Vec<Suite> = selected.into_iter().cloned().collect();
    let timing = Arc::new(timing_for(args, &root, suites.len()));
    let procs = Arc::new(Processes::new());
    let printer = Arc::new(Printer::new(suites.len()));
    let on_stop = Arc::clone(&timing);
    stop::trap(
        Arc::clone(&procs),
        Arc::clone(&printer),
        Box::new(move |code| on_stop.done(code)),
    )
    .map_err(|e| Error::io("trap the stop signals", e))?;
    timing.stage(STAGE_LOCK);
    let (_full_lock, env_added) = full_suite_lock(args)?;
    let pool_path = env(POOL_FILE_ENV).unwrap_or_else(|| FULL_RUN_LOCK.into());
    let pool = Pool::new(pool_path, None, inherited_slots(env)).map_err(|e| Error::io("the machine pool", e))?;
    let modes = Modes {
        cache: !args.no_cache,
        known_red: args.known_red,
    };
    let keys = prepare::keys(&root, &suites, &patterns, modes, args.log.is_some());
    let items = prepare::items(&suites, &measured, &patterns, &pool);
    let head = if modes.cache { head_state(&root) } else { None };
    let hooks = CacheHooks::new(&suites, keys, results, times, &timing, modes, &root, head);
    let run = Run {
        suites: &suites,
        pool: &pool,
        procs: &procs,
        printer: &printer,
        patterns: &patterns,
        env: env_added,
        hooks: &hooks,
    };
    let outcomes = run.run(items);
    let lines = [done_line(&outcomes, &done_extra(&outcomes))];
    print_lines(&lines).map_err(|e| Error::io("stdout", e))?;
    let code = if outcomes.contains(&Outcome::Fail) {
        FAIL_EXIT
    } else {
        0
    };
    timing.done(code);
    Ok(code)
}

/// The status and times files beside `--log`'s path, with the run's check-ins attached; none (with a warning when they
/// can't be written) otherwise.
fn timing_for(args: &Args, root: &Path, suites: usize) -> Timing {
    let Some(log) = &args.log else {
        return Timing::none();
    };
    let timing = Timing::beside(log, suites).unwrap_or_else(|error| {
        let _ = writeln!(
            io::stderr(),
            "{ERROR_PREFIX}no status or times file beside {}: {error}",
            log.display()
        );
        Timing::none()
    });
    if let Some((started, steps)) = timing.started_and_steps()
        && let Some(checkin) = RunCheckIn::begin(root, log, started, steps, repo::head(root).ok())
    {
        timing.check_in(checkin);
    }
    timing
}

/// The commit checked out and the paths that differ from it, for stored results' commit; `None` with a warning when
/// git can't say.
fn head_state(root: &Path) -> Option<(String, std::collections::BTreeSet<String>)> {
    match repo::head(root).and_then(|head| Ok((head, repo::dirty_paths(root)?))) {
        Ok(state) => Some(state),
        Err(error) => {
            let _ = writeln!(io::stderr(), "{ERROR_PREFIX}stored results name no commit: {error}");
            None
        }
    }
}

/// The full-suite lock a run holds, if any, and the variables it adds to the suites' environment.
type FullSuite = (Option<File>, Vec<(String, String)>);

/// A full run (no `--only`) takes the machine's one full-suite lock first and marks its suites with
/// [`FULL_SUITE_HELD_ENV`]; a full run under one already marked doesn't wait on its parent (`full_suite_environ`).
/// Returns the lock (held until dropped) and the variables to add to the suites' environment.
fn full_suite_lock(args: &Args) -> Result<FullSuite, Error> {
    if !args.only.is_empty() || env(FULL_SUITE_HELD_ENV).is_some() {
        return Ok((None, Vec::new()));
    }
    let file = hold_full_suite(Path::new(FULL_SUITE_LOCK)).map_err(|e| Error::io("the full-suite lock", e))?;
    Ok((
        Some(file),
        vec![(FULL_SUITE_HELD_ENV.to_owned(), std::process::id().to_string())],
    ))
}
