//! The `checkset` binary, run by `check.sh` from the workspace:
//!
//! ```text
//! checkset [--all | --meet <base> <main tip> <branch tip>]
//! ```
//!
//! Prints the selection's line (`check.sh` puts `check.sh: ` before it), then the `cargo test` arguments one per line:
//! none when no crate changed, `--workspace` for everything, `-p` and the crate's name then `--test` and a program's name
//! per program for a data-only change, else `-p` and a crate's name per crate. The changed paths are the workspace's in
//! `git diff --name-only --no-renames <base>...HEAD`, its uncommitted changes against HEAD and its untracked files
//! (gitignored ones left out), and each line of the data map's `outside.txt` that any of those three show changed, as
//! `:/<path>` (`checkset::data::TOP`). The base is `CHECK_BASE` when set, else the merge-base of HEAD and
//! origin/main; with no merge-base it tests everything. When the workspace's `Cargo.toml` or `Cargo.lock` changed, their
//! base text is read with `git show` at the merge-base of the base and HEAD (the point the change is diffed from) and
//! their new text from the working tree. `--all` tests everything. `--meet` selects, after a rebase onto a moved main,
//! the crates both sides' changes reach (`checkset::select::meet`): main's changes are `git diff <base> <main tip>`, the
//! branch's `git diff <main tip>...<branch tip>`, each with its outside sources as `:/<path>` and its wrappers and
//! manifests read at its own tip; nothing in the working tree counts. A stop is one
//! `checkset: error: <reason>` line on stderr, exit 1, or 2 for a bad command line.

use std::env;
use std::fs;
use std::io::{self, Write};
use std::path::Path;
use std::process::{self, Command};

use checkset::additive::Versions;
use checkset::data::{self, TOP};
use checkset::error::Error;
use checkset::metadata::{self, Workspace};
use checkset::select::{ALL_REASON, Selection, meet, select};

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
/// The option that selects the crates both main's changes and the branch's reach.
const MEET_FLAG: &str = "--meet";
/// Joins two revisions into the changes from the first to the second.
const TWO_DOTS: &str = "..";
/// Joins two revisions into the second's changes since their merge-base.
const THREE_DOTS: &str = "...";
/// The exit code of a printed selection.
const OK_EXIT: i32 = 0;
/// The exit code of a stop.
const ERROR_EXIT: i32 = 1;
/// The exit code of a bad command line.
const USAGE_EXIT: i32 = 2;

fn main() {
    let args: Vec<String> = env::args().skip(1).collect();
    let code = match run(&args) {
        Ok(selection) => print(&selection),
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

fn run(args: &[String]) -> Result<Selection, Error> {
    let all = match args {
        [] => false,
        [flag] if flag == ALL_REASON => true,
        [flag, base, main, branch] if flag == MEET_FLAG => return run_meet(base, main, branch),
        _ => {
            return Err(Error::Usage(format!(
                "usage: checkset [{ALL_REASON} | {MEET_FLAG} <base> <main tip> <branch tip>]"
            )));
        }
    };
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

/// The selection for main's changes from `base` to `main`, the branch's from their merge-base to `branch`, and the
/// crates both reach.
fn run_meet(base: &str, main: &str, branch: &str) -> Result<Selection, Error> {
    let cargo = env::var(CARGO_ENV).unwrap_or_else(|_| CARGO.to_owned());
    let workspace = metadata::parse(&output(Command::new(cargo).args(METADATA_ARGS))?)?;
    let fork = output(git(&workspace).args([MERGE_BASE, main, branch]))?;
    let side = |from: &str, to: &str, revs: String| -> Result<Selection, Error> {
        let changed = changed_between(&workspace, &revs)?;
        Ok(select(
            &workspace,
            &changed,
            |path| show(&workspace, to, path),
            |path| {
                Some(Versions {
                    old: show(&workspace, from, path)?,
                    new: show(&workspace, to, path)?,
                })
            },
        ))
    };
    let main_side = side(base, main, format!("{base}{TWO_DOTS}{main}"))?;
    let branch_side = side(fork.trim(), branch, format!("{main}{THREE_DOTS}{branch}"))?;
    Ok(meet(&main_side, &branch_side))
}

/// A workspace file's text at `rev`, None when it isn't there.
fn show(workspace: &Workspace, rev: &str, path: &str) -> Option<String> {
    output(git(workspace).arg(SHOW).arg(format!("{rev}:{HERE}{path}"))).ok()
}

/// The workspace's paths changed in `revs` (a git revision range), and its changed outside sources (as `:/<path>`),
/// sorted and distinct.
fn changed_between(workspace: &Workspace, revs: &str) -> Result<Vec<String>, Error> {
    let mut paths: Vec<String> = output(git(workspace).args(DIFF_ARGS).arg(revs))?
        .lines()
        .map(str::to_owned)
        .collect();
    for source in data::outside_sources() {
        let spec = format!("{TOP}{source}");
        if shows_change(workspace, revs, &spec)? {
            paths.push(spec);
        }
    }
    paths.sort_unstable();
    paths.dedup();
    Ok(paths)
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

/// The workspace's changed paths since `base`, committed or not, its untracked files and the changed outside sources
/// (as `:/<path>`), sorted and distinct.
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
        let spec = format!("{TOP}{source}");
        let untracked = output(git(workspace).args(UNTRACKED_ARGS).arg(PATHS).arg(&spec))?;
        if shows_change(workspace, &range, &spec)?
            || shows_change(workspace, HEAD, &spec)?
            || !untracked.trim().is_empty()
        {
            paths.push(spec);
        }
    }
    paths.sort_unstable();
    paths.dedup();
    Ok(paths)
}

/// Whether `git diff <revs> -- <spec>` shows a change.
fn shows_change(workspace: &Workspace, revs: &str, spec: &str) -> Result<bool, Error> {
    let mut command = git(workspace);
    command.args(DIFF_QUIET_ARGS).arg(revs).arg(PATHS).arg(spec);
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
    let mut text = selection.line();
    for arg in selection.test_args() {
        text.push('\n');
        text.push_str(&arg);
    }
    text.push('\n');
    match io::stdout().lock().write_all(text.as_bytes()) {
        Ok(()) => OK_EXIT,
        Err(error) => {
            eprintln!("checkset: error: write the selection: {error}");
            ERROR_EXIT
        }
    }
}
