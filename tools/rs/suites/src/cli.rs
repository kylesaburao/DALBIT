//! The command line, parsed as run_suites.py's argparse parser parsed it: the same options, long-option prefixes,
//! `--opt=value`, and argparse's usage, help and error text for the program name [`PROG`] (at argparse's default
//! 80-column width; `COLUMNS` is not read). The options this tool adds ([`EXTRA_OPTIONS`]) are left out of the usage
//! line and match only when written in full, so every command line the Python took parses and errs as it did; they are
//! listed after the Python's help.

use std::path::PathBuf;

use crate::template::fill;

/// The program name the usage and error lines print: the binary's and its wrapper's (tools/rs/bin/run_suites).
pub const PROG: &str = "run_suites";
/// argparse's usage line for run_suites.py's parser (studio/gates/run_suites.py:473-477) with [`PROG`] as its program
/// name, at its default width (one line).
pub const USAGE: &str = "usage: run_suites [-h] [--only NAME] [--skip NAME] [--list] [--self-test-lock]\n";
/// The help text after the usage line: the parser's description and its four options' help
/// (studio/gates/run_suites.py:473-477).
pub const HELP_BODY: &str = "\nRun every offline suite (see the module docstring).\n\noptional arguments:\n  -h, --help        show this help message and exit\n  --only NAME       run only suites matching NAME\n  --skip NAME       skip suites matching NAME\n  --list            print the suites' names and commands\n  --self-test-lock  check the machine pool of thread slots and exit\n";
/// The help lines of the options this tool adds.
pub const EXTRA_HELP: &str = "\nrun_suites (Rust) options, not in the usage line:\n  --cache           accepted with no effect: the shared per-suite result cache is on unless --no-cache\n  --no-cache        neither reuse nor store results\n  --log PATH        the run's log: progress to PATH.status, per-suite times to PATH.times\n  --known-red       a FAIL whose fingerprint matches a FAIL cached at a commit on main prints KNOWN RED\n  --plan            print the run's first line (its suites and their last measured seconds) and exit\n";
/// argparse's error line.
const ERROR_LINE: &str = "{prog}: error: {message}\n";
/// The exit code of a bad command line (argparse's).
pub const USAGE_EXIT: i32 = 2;
/// argparse's messages.
const UNRECOGNIZED: &str = "unrecognized arguments: {args}";
const AMBIGUOUS: &str = "ambiguous option: {arg} could match {matches}";
const EXPECTED_ONE: &str = "argument {option}: expected one argument";
const IGNORED_EXPLICIT: &str = "argument {option}: ignored explicit argument {value}";
/// Ends the options: every later argument is positional.
const END_OF_OPTIONS: &str = "--";
/// The prefix of a long option.
const LONG_PREFIX: &str = "--";
/// The prefix of an option.
const OPTION_PREFIX: char = '-';
/// Splits a long option from its explicit value.
const EXPLICIT_VALUE: char = '=';
/// Joins argparse's lists in its messages.
const LIST_JOIN: &str = ", ";
/// Joins an action's option strings in its messages (`-h/--help`).
const OPTION_JOIN: &str = "/";
/// Python's quote around a str's repr.
const REPR_QUOTE: char = '\'';

/// Which option an argument names.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum Opt {
    Help,
    Only,
    Skip,
    List,
    SelfTestLock,
    Cache,
    NoCache,
    Log,
    KnownRed,
    Plan,
}

/// An option's strings, whether it takes a value, and the option.
type OptionSpec = (&'static [&'static str], bool, Opt);

/// Each option's spec.
const OPTIONS: [OptionSpec; 10] = [
    (&["-h", "--help"], false, Opt::Help),
    (&["--only"], true, Opt::Only),
    (&["--skip"], true, Opt::Skip),
    (&["--list"], false, Opt::List),
    (&["--self-test-lock"], false, Opt::SelfTestLock),
    (&["--cache"], false, Opt::Cache),
    (&["--no-cache"], false, Opt::NoCache),
    (&["--log"], true, Opt::Log),
    (&["--known-red"], false, Opt::KnownRed),
    (&["--plan"], false, Opt::Plan),
];
/// The options this tool adds to the Python's.
pub const EXTRA_OPTIONS: [&str; 5] = ["--cache", "--no-cache", "--log", "--known-red", "--plan"];

/// A parsed command line.
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct Args {
    /// `--only` picks.
    pub only: Vec<String>,
    /// `--skip` picks.
    pub skip: Vec<String>,
    /// `--list`.
    pub list: bool,
    /// `--self-test-lock`.
    pub self_test_lock: bool,
    /// `--no-cache` (`--cache` is accepted and sets nothing: the cache is on by default).
    pub no_cache: bool,
    /// `--log`.
    pub log: Option<PathBuf>,
    /// `--known-red`.
    pub known_red: bool,
    /// `--plan`.
    pub plan: bool,
}

/// What the command line asks for.
#[derive(Debug, PartialEq, Eq)]
pub enum Parsed {
    /// Run with these arguments.
    Run(Args),
    /// Print this to stdout and exit 0 (`-h`).
    Help(String),
    /// Print this to stderr and exit [`USAGE_EXIT`].
    Error(String),
}

/// The full help text.
pub fn help() -> String {
    format!("{USAGE}{HELP_BODY}{EXTRA_HELP}")
}

fn error(message: &str) -> Parsed {
    Parsed::Error(format!(
        "{USAGE}{}",
        fill(ERROR_LINE, &[("prog", PROG), ("message", message)])
    ))
}

fn repr(value: &str) -> String {
    format!("{REPR_QUOTE}{value}{REPR_QUOTE}")
}

/// Whether argparse would read `arg` as an option string rather than a value (it reads `-` and negative numbers as
/// values).
fn looks_like_option(arg: &str) -> bool {
    let Some(rest) = arg.strip_prefix(OPTION_PREFIX) else {
        return false;
    };
    !(rest.is_empty() || is_number(rest))
}

fn is_number(text: &str) -> bool {
    let (whole, fraction) = text.split_once('.').unwrap_or((text, ""));
    let digits = |s: &str| s.bytes().all(|b| b.is_ascii_digit());
    !text.is_empty() && digits(whole) && digits(fraction) && (text.contains('.') || !whole.is_empty())
}

/// The option an option string names: exact, else a unique long-option prefix.
fn lookup(name: &str) -> Result<Option<OptionSpec>, Parsed> {
    if let Some(found) = OPTIONS.iter().find(|(names, _, _)| names.contains(&name)) {
        return Ok(Some(*found));
    }
    if !name.starts_with(LONG_PREFIX) {
        return Ok(None);
    }
    let matches: Vec<_> = OPTIONS
        .iter()
        .flat_map(|(names, takes, opt)| names.iter().map(move |n| (*n, *names, *takes, *opt)))
        .filter(|(n, _, _, _)| n.starts_with(name) && !EXTRA_OPTIONS.contains(n))
        .collect();
    match matches.as_slice() {
        [] => Ok(None),
        [(_, names, takes, opt)] => Ok(Some((names, *takes, *opt))),
        many => {
            let names: Vec<&str> = many.iter().map(|(n, _, _, _)| *n).collect();
            let message = fill(AMBIGUOUS, &[("arg", name), ("matches", &names.join(LIST_JOIN))]);
            Err(error(&message))
        }
    }
}

/// Parses the arguments after the program name.
pub fn parse(argv: &[String]) -> Parsed {
    let mut args = Args::default();
    let mut extras: Vec<&str> = Vec::new();
    let mut i = 0;
    while i < argv.len() {
        let arg = argv[i].as_str();
        i += 1;
        if arg == END_OF_OPTIONS {
            extras.extend(argv[i..].iter().map(String::as_str));
            break;
        }
        if !looks_like_option(arg) {
            extras.push(arg);
            continue;
        }
        let (name, explicit) = match arg.split_once(EXPLICIT_VALUE) {
            Some((name, value)) if name.starts_with(LONG_PREFIX) => (name, Some(value)),
            _ => (arg, None),
        };
        let (name, explicit) = match short_with_value(name, explicit) {
            Some(split) => split,
            None => (name, explicit),
        };
        let found = match lookup(name) {
            Ok(found) => found,
            Err(parsed) => return parsed,
        };
        let Some((names, takes, opt)) = found else {
            extras.push(arg);
            continue;
        };
        let option = names.join(OPTION_JOIN);
        let value = if takes {
            match explicit {
                Some(value) => Some(value.to_owned()),
                None if i < argv.len() && !looks_like_option(&argv[i]) => {
                    i += 1;
                    Some(argv[i - 1].clone())
                }
                None => return error(&fill(EXPECTED_ONE, &[("option", &option)])),
            }
        } else if let Some(value) = explicit {
            return error(&fill(IGNORED_EXPLICIT, &[("option", &option), ("value", &repr(value))]));
        } else {
            None
        };
        if apply(&mut args, opt, value) {
            return Parsed::Help(help());
        }
    }
    if !extras.is_empty() {
        return error(&fill(UNRECOGNIZED, &[("args", &extras.join(" "))]));
    }
    Parsed::Run(args)
}

/// A single-dash option with its value run on (`-hx`): the option and the value.
fn short_with_value<'a>(name: &'a str, explicit: Option<&'a str>) -> Option<(&'a str, Option<&'a str>)> {
    if name.starts_with(LONG_PREFIX) || explicit.is_some() || name.len() <= 2 {
        return None;
    }
    let short = name.get(..2)?;
    OPTIONS
        .iter()
        .any(|(names, _, _)| names.contains(&short))
        .then(|| (short, name.get(2..)))
}

/// Sets one option; true for help.
fn apply(args: &mut Args, opt: Opt, value: Option<String>) -> bool {
    match (opt, value) {
        (Opt::Help, _) => return true,
        (Opt::Only, Some(v)) => args.only.push(v),
        (Opt::Skip, Some(v)) => args.skip.push(v),
        (Opt::Log, Some(v)) => args.log = Some(PathBuf::from(v)),
        (Opt::Cache, _) => {}
        (Opt::List, _) => args.list = true,
        (Opt::SelfTestLock, _) => args.self_test_lock = true,
        (Opt::NoCache, _) => args.no_cache = true,
        (Opt::KnownRed, _) => args.known_red = true,
        (Opt::Plan, _) => args.plan = true,
        (Opt::Only | Opt::Skip | Opt::Log, None) => {}
    }
    false
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(args: &[&str]) -> Parsed {
        parse(&args.iter().map(|a| (*a).to_owned()).collect::<Vec<_>>())
    }

    fn err_line(parsed: Parsed) -> String {
        match parsed {
            Parsed::Error(text) => text.lines().last().unwrap().to_owned(),
            other => panic!("{other:?}"),
        }
    }

    /// Lines from Python 3.9's argparse on run_suites.py's parser, with [`PROG`] as its program name.
    #[test]
    fn errors_match_argparse() {
        assert_eq!(
            err_line(run(&["--bogus", "x"])),
            "run_suites: error: unrecognized arguments: --bogus x"
        );
        assert_eq!(
            err_line(run(&["--only"])),
            "run_suites: error: argument --only: expected one argument"
        );
        assert_eq!(
            err_line(run(&["--on"])),
            "run_suites: error: argument --only: expected one argument"
        );
        assert_eq!(
            err_line(run(&["--list=3"])),
            "run_suites: error: argument --list: ignored explicit argument '3'"
        );
        assert_eq!(
            err_line(run(&["x", "y", "--list"])),
            "run_suites: error: unrecognized arguments: x y"
        );
        assert_eq!(
            err_line(run(&["--sk"])),
            "run_suites: error: argument --skip: expected one argument"
        );
        assert!(matches!(run(&["-h"]), Parsed::Help(_)));
        assert_eq!(
            err_line(run(&["--no"])),
            "run_suites: error: unrecognized arguments: --no"
        );
    }

    #[test]
    fn values_and_prefixes() {
        let Parsed::Run(args) = run(&["--only", "a", "--only=b", "--sk", "-1", "--li", "--no-cache"]) else {
            panic!()
        };
        assert_eq!(args.only, ["a", "b"]);
        assert_eq!(args.skip, ["-1"]);
        assert!(args.list && args.no_cache);
    }

    /// Catches: `--cache` (still in callers' command lines) rejected or changing the run, now that the cache is on
    /// by default.
    #[test]
    fn cache_is_accepted_with_no_effect() {
        assert_eq!(run(&["--cache"]), Parsed::Run(Args::default()));
        let Parsed::Run(args) = run(&["--cache", "--no-cache"]) else {
            panic!()
        };
        assert!(args.no_cache);
    }

    /// Catches: `--plan` not parsed, or matched by a prefix the Python's parser would have rejected.
    #[test]
    fn plan_matches_only_in_full() {
        let Parsed::Run(args) = run(&["--plan"]) else { panic!() };
        assert!(args.plan);
        assert_eq!(
            err_line(run(&["--pl"])),
            "run_suites: error: unrecognized arguments: --pl"
        );
    }
}
