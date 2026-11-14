//! The `checkset` binary, run by `check.sh` from the workspace:
//!
//! ```text
//! checkset [--all]
//! checkset --touches <from> <to>
//! ```
//!
//! Prints the selection's line (`check.sh` puts `check.sh: ` before it), then, for a data-only change that runs the
//! towers check, one line of [`RUN_MARK`] and `cargo run`'s arguments, then the `cargo test` arguments one per line:
//! none when no crate changed, `--workspace` for everything, `-p` and the crate's name then `--test` and a program's name
//! per program for a data-only change, else `-p` and a crate's name per crate. The changed paths are the workspace's in
//! `git diff --name-only --no-renames <base>...HEAD`, its uncommitted changes against HEAD and its untracked files
//! (gitignored ones left out), and each of the data map's sources outside the workspace that any of those three show
//! changed. The base is `CHECK_BASE` when set, else the merge-base of HEAD and origin/main; with no merge-base it tests
//! everything. When the workspace's `Cargo.toml` or `Cargo.lock` changed, their base text is read with `git show` at the
//! merge-base of the base and HEAD (the point the change is diffed from) and their new text from the working tree.
//! `--all` tests everything.
//!
//! `--touches <from> <to>` says whether `git diff <from> <to>` has anything for `check.sh` to check: it prints one line
//! naming the workspace (its path from the repository's top) or the first changed outside source, or nothing. A stop is
//! one `checkset: error: <reason>` line on stderr, exit 1, or 2 for a bad command line.

use std::env;
use std::fs;
use std::io::{self, Write};
use std::path::Path;
use std::process::{self, Command};

use checkset::additive::Versions;
use checkset::data;
use checkset::error::Error;
use checkset::metadata::{self, Workspace};
use checkset::select::{ALL_REASON, RUN_MARK, RUN_SEPARATOR, Selection, select};

/// The flag asking whether a range has anything to check.
const TOUCHES_FLAG: &str = "--touches";
/// The environment variable naming the base to diff from.
const BASE_ENV: &str = "CHECK_BASE";
/// The base's default: HEAD's merge-base with it.
const UPSTREAM: &str = "origin/main";
/// The environment variable cargo sets to its own path for the programs it runs.
const CARGO_ENV: &str = "CARGO";
/// Cargo, when it isn't set.
const CARGO: &str = "cargo";
/// `cargo metadata`'s arguments: the workspace members only.
const METADATA_ARGS: [&str; 4] = ["metadata", "--format-version", "1", "--no-deps"];
/// The git program.
const GIT: &str = "git";
/// `git diff`'s arguments for changed names under the current folder, a rename counting as a delete and an add.
const DIFF_ARGS: [&str; 4] = ["diff", "--name-only", "--no-renames", "--relative"];
/// `git ls-files`'s arguments for the untracked files under the current folder that git doesn't ignore.
const UNTRACKED_ARGS: [&str; 3] = ["ls-files", "--others", "--exclude-standard"];
/// `git diff`'s arguments asking only whether paths changed (exit 0 no, 1 yes).
const DIFF_QUIET_ARGS: [&str; 2] = ["diff", "--quiet"];
/// `git diff --quiet`'s exit code when the paths changed.
const DIFF_CHANGED_EXIT: i32 = 1;
/// Separates git's revisions from its paths.
const PATHS: &str = "--";
/// The workspace's own folder as a git path.
const WORKSPACE_PATH: &str = ".";
/// `git rev-parse`'s arguments for the workspace's path from the repository's top.
const PREFIX_ARGS: [&str; 2] = ["rev-parse", "--show-prefix"];
/// git's subcommand for the merge-base.
const MERGE_BASE: &str = "merge-base";
/// git's subcommand for a file's text at a commit.
const SHOW: &str = "show";
/// Makes a `git show` path relative to the current folder (`<rev>:./<path>`).
const HERE: &str = "./";
/// The commit the uncommitted changes are diffed against.
const HEAD: &str = "HEAD";
/// The prefix of the reason when there is no merge-base.
const NO_BASE_REASON: &str = "no merge-base with";
/// The exit code of a printed selection.
const OK_EXIT: i32 = 0;
/// The exit code of a stop.
const ERROR_EXIT: i32 = 1;
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let code = match run(&args) {
        Ok(Output::Selection(selection)) => print(&selection),
        Ok(Output::Touches(line)) => print_lines(line.into_iter().collect()),
        Err(error) => {
            eprintln!("checkset: error: {error}");
            if matches!(error, Error::Usage(_)) {
                USAGE_EXIT
            } else {
                ERROR_EXIT
            }
        }
    };
    process::exit(code);
}

/// What the command line asks for.
enum Ask {
    /// The selection, everything when the flag is given.
    Select { all: bool },
    /// Whether `from`..`to` has anything to check.
    Touches { from: String, to: String },
}

fn parse_args(args: &[String]) -> Result<Ask, Error> {
    match args {
        [] => Ok(Ask::Select { all: false }),
        [flag] if flag == ALL_REASON => Ok(Ask::Select { all: true }),
        [flag, from, to] if flag == TOUCHES_FLAG => Ok(Ask::Touches {
            from: from.clone(),
            to: to.clone(),
        }),
        _ => Err(Error::Usage(format!(
            "usage: checkset [{ALL_REASON}] | checkset {TOUCHES_FLAG} <from> <to>"
        ))),
    }
}

fn run(args: &[String]) -> Result<Output, Error> {
    match parse_args(args)? {
        Ask::Select { all } => selection(all).map(Output::Selection),
        Ask::Touches { from, to } => touches(&from, &to).map(Output::Touches),
    }
}

/// What the binary prints.
enum Output {
    Selection(Selection),
    /// The `--touches` line, or None for nothing.
    Touches(Option<String>),
}

/// The workspace (its path from the repository's top) when `from`..`to` changes a path in it, else the first data map
/// source outside it that changed, or None.
fn touches(from: &str, to: &str) -> Result<Option<String>, Error> {
    let cargo = env::var(CARGO_ENV).unwrap_or_else(|_| CARGO.to_owned());
    let workspace = metadata::parse(&output(Command::new(cargo).args(METADATA_ARGS))?)?;
    let range = [from, to];
    if changed_paths(&workspace, &range, WORKSPACE_PATH)? {
        let prefix = output(git(&workspace).args(PREFIX_ARGS))?;
        return Ok(Some(prefix.trim().to_owned()));
    }
    for source in data::outside_sources() {
        if changed_paths(&workspace, &range, source)? {
            return Ok(Some(source.to_owned()));
        }
    }
    Ok(None)
}

/// Whether `git diff <revs> -- <path>` (path from the workspace root) shows a change.
fn changed_paths(workspace: &Workspace, revs: &[&str], path: &str) -> Result<bool, Error> {
    let mut command = git(workspace);
    command.args(DIFF_QUIET_ARGS).args(revs).arg(PATHS).arg(path);
    let name = format!("{command:?}");
    let out = command
        .output()
        .map_err(|error| Error::Command(name.clone(), error.to_string()))?;
    match out.status.code() {
        Some(0) => Ok(false),
        Some(DIFF_CHANGED_EXIT) => Ok(true),
        _ => Err(Error::Command(name, String::from_utf8_lossy(&out.stderr).into_owned())),
    }
}

fn selection(all: bool) -> Result<Selection, Error> {
    if all {
        return Ok(Selection::Everything {
            reason: ALL_REASON.to_owned(),
        });
    }
    let cargo = env::var(CARGO_ENV).unwrap_or_else(|_| CARGO.to_owned());
    let workspace = metadata::parse(&output(Command::new(cargo).args(METADATA_ARGS))?)?;
    let Some(base) = base(&workspace) else {
        return Ok(Selection::Everything {
            reason: format!("{NO_BASE_REASON} {UPSTREAM}"),
        });
    };
    let changed = changed(&workspace, &base)?;
    let root = Path::new(&workspace.root);
    Ok(select(
        &workspace,
        &changed,
        |path| fs::read_to_string(root.join(path)).ok(),
        |path| versions(&workspace, &base, path),
    ))
}

/// A workspace file's text at the merge-base of `base` and HEAD, and in the working tree; None when either is missing.
fn versions(workspace: &Workspace, base: &str, path: &str) -> Option<Versions> {
    let fork = output(git(workspace).args([MERGE_BASE, base, HEAD])).ok()?;
    let old = output(git(workspace).arg(SHOW).arg(format!("{}:{HERE}{path}", fork.trim()))).ok()?;
    let new = fs::read_to_string(Path::new(&workspace.root).join(path)).ok()?;
    Some(Versions { old, new })
}

/// `CHECK_BASE`, else HEAD's merge-base with origin/main, or None when there is none.
fn base(workspace: &Workspace) -> Option<String> {
    if let Ok(base) = env::var(BASE_ENV)
        && !base.is_empty()
    {
        return Some(base);
    }
    let found = output(git(workspace).args([MERGE_BASE, HEAD, UPSTREAM])).ok()?;
    let found = found.trim();
    (!found.is_empty()).then(|| found.to_owned())
}

/// The workspace's changed paths since `base`, committed or not, its untracked files and the data map's changed
/// sources outside it, sorted and distinct.
fn changed(workspace: &Workspace, base: &str) -> Result<Vec<String>, Error> {
    let committed = output(git(workspace).args(DIFF_ARGS).arg(format!("{base}...{HEAD}")))?;
    let uncommitted = output(git(workspace).args(DIFF_ARGS).arg(HEAD))?;
    let untracked = output(git(workspace).args(UNTRACKED_ARGS))?;
    let mut paths: Vec<String> = [committed, uncommitted, untracked]
        .iter()
        .flat_map(|text| text.lines())
        .map(str::to_owned)
        .collect();
    let range = format!("{base}...{HEAD}");
    for source in data::outside_sources() {
        let untracked = output(git(workspace).args(UNTRACKED_ARGS).arg(PATHS).arg(source))?;
        if changed_paths(workspace, &[&range], source)?
            || changed_paths(workspace, &[HEAD], source)?
            || !untracked.trim().is_empty()
        {
            paths.push(source.to_owned());
        }
    }
    paths.sort_unstable();
    paths.dedup();
    Ok(paths)
}

/// git, run in the workspace root.
fn git(workspace: &Workspace) -> Command {
    let mut command = Command::new(GIT);
    command.current_dir(&workspace.root);
    command
}

/// A command's stdout, or an error naming it with its stderr.
fn output(command: &mut Command) -> Result<String, Error> {
    let name = format!("{command:?}");
    let out = command
        .output()
        .map_err(|error| Error::Command(name.clone(), error.to_string()))?;
    if !out.status.success() {
        return Err(Error::Command(name, String::from_utf8_lossy(&out.stderr).into_owned()));
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}

fn print(selection: &Selection) -> i32 {
    let mut lines = vec![selection.line()];
    let run = selection.run_args();
    if !run.is_empty() {
        lines.push(format!("{RUN_MARK}{}", run.join(RUN_SEPARATOR)));
    }
    lines.extend(selection.test_args());
    print_lines(lines)
}

/// Writes each line with its newline; the exit code.
fn print_lines(lines: Vec<String>) -> i32 {
    let mut text = String::new();
    for line in lines {
        text.push_str(&line);
        text.push('\n');
    }
    match io::stdout().lock().write_all(text.as_bytes()) {
        Ok(()) => OK_EXIT,
        Err(error) => {
            eprintln!("checkset: error: write the selection: {error}");
            ERROR_EXIT
        }
    }
}
