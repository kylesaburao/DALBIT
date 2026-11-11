//! mcheck's command line (brief 63 item 1), parsed into a [`Command`]. `--writer <name>` is taken by every event
//! subcommand; `--` ends the options, so a text may start with `--`.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};

use common::deadline::Deadline;

use crate::error::McheckError;
use crate::flush::Mode;
use crate::names;

/// The subcommands.
pub const START: &str = "start";
pub const STEP: &str = "step";
pub const BLOCK: &str = "block";
pub const DONE: &str = "done";
pub const NOTE: &str = "note";
pub const NEEDS_USER: &str = "needs-user";
pub const FLUSH: &str = "flush";
/// The help flags.
const HELP: [&str; 2] = ["--help", "-h"];
/// The options.
const WRITER: &str = "--writer";
const OWNER: &str = "--owner";
const TITLE: &str = "--title";
const PID: &str = "--pid";
const LOG: &str = "--log";
const EXPECT: &str = "--expect";
const SHA: &str = "--sha";
const ID: &str = "--id";
const CLEAR: &str = "--clear";
/// `flush`'s flags.
const IF_DUE: &str = "--if-due";
const WHEN_DUE: &str = "--when-due";
/// Ends the options.
const END_OF_OPTIONS: &str = "--";
/// What starts an option.
const OPTION_PREFIX: &str = "-";
/// The step's `n/N` separator.
const STEP_SEPARATOR: char = '/';
/// `done`'s two results.
const PASS: &str = "pass";
const FAIL: &str = "fail";

/// The help text.
pub const USAGE: &str = "\
mcheck: check in a task's status to the writer's journal (brief 63); never blocks on the dashboard.

  mcheck start <task> --owner <name> --title <text> [--pid N] [--log path] [--expect 40m]
  mcheck step <task> <stage> <n>/<N>
  mcheck block <task> <reason>
  mcheck done <task> pass|fail [--sha X]
  mcheck note <task> <text>
  mcheck needs-user <text> [--id X]
  mcheck needs-user --clear <id>
  mcheck flush [--if-due | --when-due]

flush copies new journal lines to the progress branch, commits and pushes (--if-due: only when none is running
and the last one is due, else exit 0 silently; --when-due: the self-flush a call starts when the server is down,
which waits for the flush interval's end when not due, one waiter at a time).
Every event subcommand takes --writer <name> (else MCHECK_WRITER, else the task's start owner, else anon).
Exit 0 written, 1 the journal couldn't be written, 2 usage.
";

/// What the caller is: its working folder and its process (mcheck's parent).
#[derive(Clone, Debug)]
pub struct Caller {
    /// The caller's working folder.
    pub cwd: PathBuf,
    /// mcheck's parent process id.
    pub host_pid: u32,
}

/// A parsed command line.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Command {
    /// Print the help.
    Help,
    /// Write one event.
    Event(Request),
    /// Flush the journals to the progress branch, in `mode`.
    Flush {
        /// No flag, `--if-due` or `--when-due`.
        mode: Mode,
    },
}

/// One event to write.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Request {
    /// `--writer`, when given.
    pub writer: Option<String>,
    /// The task, absent for the needs-user kinds.
    pub task: Option<String>,
    /// The kind and its fields.
    pub kind: Kind,
}

/// An event's kind and fields (the contract's "kinds and fields").
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Kind {
    /// A task starts.
    Start(Start),
    /// A task reaches stage `n` of `total`.
    Step { stage: String, n: u64, total: u64 },
    /// A task is blocked.
    Block { reason: String },
    /// A task ended.
    Done { result: Outcome, sha: Option<String> },
    /// A note on a task.
    Note { text: String },
    /// An item for the user; `id` is `--id`, else the line's own id.
    NeedsUser { id: Option<String>, text: String },
    /// A needs-user item is cleared.
    NeedsUserClear { nid: String },
}

/// A start's fields.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Start {
    /// `--owner`.
    pub owner: String,
    /// `--title`.
    pub title: String,
    /// `--pid`.
    pub pid: Option<u32>,
    /// `--log`, made absolute against the caller's folder.
    pub log: Option<String>,
    /// `--expect`, in seconds.
    pub expect_s: Option<u64>,
    /// The caller's folder.
    pub cwd: String,
    /// The caller's branch, filled in once the repository is read.
    pub branch: Option<String>,
    /// mcheck's parent process id.
    pub host_pid: u32,
}

/// A done's result.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Outcome {
    /// `pass`.
    Pass,
    /// `fail`.
    Fail,
}

impl Outcome {
    /// Its text in the line.
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Pass => PASS,
            Self::Fail => FAIL,
        }
    }
}

/// The arguments after the subcommand: positionals in order and options by name.
struct Split {
    positionals: Vec<String>,
    options: BTreeMap<&'static str, String>,
}

fn usage(reason: impl Into<String>) -> McheckError {
    McheckError::Usage(reason.into())
}

/// Splits `args` into positionals and the value options in `allowed` (plus `--writer`), each at most once.
fn split(args: &[String], allowed: &[&'static str]) -> Result<Split, McheckError> {
    let mut positionals = Vec::new();
    let mut options = BTreeMap::new();
    let mut rest = args.iter();
    while let Some(arg) = rest.next() {
        if arg == END_OF_OPTIONS {
            positionals.extend(rest.by_ref().cloned());
            break;
        }
        if !arg.starts_with(OPTION_PREFIX) || arg == OPTION_PREFIX {
            positionals.push(arg.clone());
            continue;
        }
        let Some(name) = allowed.iter().chain([WRITER].iter()).find(|name| **name == arg) else {
            return Err(usage(format!("unknown option {arg}")));
        };
        let value = rest.next().ok_or_else(|| usage(format!("{name} needs a value")))?;
        if options.insert(*name, value.clone()).is_some() {
            return Err(usage(format!("{name} given twice")));
        }
    }
    Ok(Split { positionals, options })
}

/// The positionals when there are exactly `names.len()` of them.
fn positionals<'a>(split: &'a Split, command: &str, names: &[&str]) -> Result<&'a [String], McheckError> {
    if split.positionals.len() == names.len() {
        Ok(&split.positionals)
    } else {
        Err(usage(format!(
            "{command} takes {} ({} given)",
            names.join(" "),
            split.positionals.len()
        )))
    }
}

/// Parses mcheck's arguments (without the program name) for a call from `caller`.
pub fn parse(argv: &[String], caller: &Caller) -> Result<Command, McheckError> {
    let Some((command, args)) = argv.split_first() else {
        return Err(usage("no subcommand (mcheck --help lists them)"));
    };
    if HELP.contains(&command.as_str()) {
        return Ok(Command::Help);
    }
    if command == FLUSH {
        return match args {
            [] => Ok(Command::Flush { mode: Mode::Now }),
            [flag] if flag == IF_DUE => Ok(Command::Flush { mode: Mode::IfDue }),
            [flag] if flag == WHEN_DUE => Ok(Command::Flush { mode: Mode::WhenDue }),
            _ => Err(usage(format!("{FLUSH} takes at most one of {IF_DUE} and {WHEN_DUE}"))),
        };
    }
    let (split, task, kind) = match command.as_str() {
        START => start(args, caller)?,
        STEP => step(args)?,
        BLOCK => one_text(args, BLOCK, "<reason>", |reason| Kind::Block { reason })?,
        NOTE => one_text(args, NOTE, "<text>", |text| Kind::Note { text })?,
        DONE => done(args)?,
        NEEDS_USER => needs_user(args)?,
        other => {
            return Err(usage(format!(
                "unknown subcommand {other:?} (mcheck --help lists them)"
            )));
        }
    };
    let writer = match split.options.get(WRITER) {
        Some(name) => Some(names::writer(name, WRITER)?),
        None => None,
    };
    Ok(Command::Event(Request { writer, task, kind }))
}

type Parsed = (Split, Option<String>, Kind);

fn start(args: &[String], caller: &Caller) -> Result<Parsed, McheckError> {
    let split = split(args, &[OWNER, TITLE, PID, LOG, EXPECT])?;
    let task = names::task(&positionals(&split, START, &["<task>"])?[0], "task")?;
    let required = |name: &str| {
        split
            .options
            .get(name)
            .ok_or_else(|| usage(format!("{START} needs {name}")))
    };
    let owner = names::text(required(OWNER)?, OWNER)?;
    let title = names::text(required(TITLE)?, TITLE)?;
    let pid = match split.options.get(PID) {
        Some(text) => Some(
            text.parse::<u32>()
                .ok()
                .filter(|pid| *pid > 0)
                .ok_or_else(|| usage(format!("{PID} {text:?} is not a process id")))?,
        ),
        None => None,
    };
    let log = match split.options.get(LOG) {
        Some(text) => Some(absolute(&caller.cwd, &names::text(text, LOG)?)),
        None => None,
    };
    let expect_s = match split.options.get(EXPECT) {
        Some(text) => Some(
            text.parse::<Deadline>()
                .map_err(|error| usage(format!("{EXPECT}: {error}")))?
                .seconds(),
        ),
        None => None,
    };
    let kind = Kind::Start(Start {
        owner,
        title,
        pid,
        log,
        expect_s,
        cwd: caller.cwd.to_string_lossy().into_owned(),
        branch: None,
        host_pid: caller.host_pid,
    });
    Ok((split, Some(task), kind))
}

/// `path` made absolute against `cwd` (joined, not resolved: the run may not have made the file yet).
fn absolute(cwd: &Path, path: &str) -> String {
    cwd.join(path).to_string_lossy().into_owned()
}

fn step(args: &[String]) -> Result<Parsed, McheckError> {
    let split = split(args, &[])?;
    let given = positionals(&split, STEP, &["<task>", "<stage>", "<n>/<N>"])?;
    let task = names::task(&given[0], "task")?;
    let stage = names::text(&given[1], "stage")?;
    let bad = || usage(format!("step {:?} is not n/N with 0 <= n <= N and N > 0", given[2]));
    let (n, total) = given[2].split_once(STEP_SEPARATOR).ok_or_else(bad)?;
    let n: u64 = n.parse().map_err(|_| bad())?;
    let total: u64 = total.parse().map_err(|_| bad())?;
    if total == 0 || n > total {
        return Err(bad());
    }
    Ok((split, Some(task), Kind::Step { stage, n, total }))
}

fn one_text(args: &[String], command: &str, name: &str, kind: impl Fn(String) -> Kind) -> Result<Parsed, McheckError> {
    let split = split(args, &[])?;
    let given = positionals(&split, command, &["<task>", name])?;
    let task = names::task(&given[0], "task")?;
    let text = names::text(&given[1], name)?;
    Ok((split, Some(task), kind(text)))
}

fn done(args: &[String]) -> Result<Parsed, McheckError> {
    let split = split(args, &[SHA])?;
    let given = positionals(&split, DONE, &["<task>", "pass|fail"])?;
    let task = names::task(&given[0], "task")?;
    let result = match given[1].as_str() {
        PASS => Outcome::Pass,
        FAIL => Outcome::Fail,
        other => return Err(usage(format!("{DONE} result {other:?} is not {PASS} or {FAIL}"))),
    };
    let sha = match split.options.get(SHA) {
        Some(text) => Some(names::sha(text)?),
        None => None,
    };
    Ok((split, Some(task), Kind::Done { result, sha }))
}

fn needs_user(args: &[String]) -> Result<Parsed, McheckError> {
    let split = split(args, &[ID, CLEAR])?;
    if let Some(nid) = split.options.get(CLEAR) {
        if split.options.contains_key(ID) || !split.positionals.is_empty() {
            return Err(usage(format!("{NEEDS_USER} {CLEAR} <id> takes nothing else")));
        }
        let nid = names::task(nid, CLEAR)?;
        return Ok((split, None, Kind::NeedsUserClear { nid }));
    }
    let given = positionals(&split, NEEDS_USER, &["<text>"])?;
    let text = names::text(&given[0], "text")?;
    let id = match split.options.get(ID) {
        Some(id) => Some(names::task(id, ID)?),
        None => None,
    };
    Ok((split, None, Kind::NeedsUser { id, text }))
}
