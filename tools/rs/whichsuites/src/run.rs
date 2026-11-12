//! A whole run (`main`): the command line, the repo's tree, the diff or `--files`, discovery, the analysis and the
//! printed lines; or, for `--reach`, each named suite's reach.

use std::collections::BTreeSet;
use std::fs;
use std::io::Write;
use std::path::Path;

use crate::analyze::analyze;
use crate::cli::{self, Action};
use crate::consts::{BASE_PLACEHOLDER, UPSTREAM, is_kit_file};
use crate::diffs::{KitDiff, changed_between, default_base};
use crate::discover::{STUDIO, SuiteFiles, discover, test_files};
use crate::disk::Disk;
use crate::error::Error;
use crate::git::{Git, toplevel};
use crate::hold::{HoldError, UNREADABLE_EXIT, read_hold};
use crate::holdreport::{hold_report, suite_reach};
use crate::kitmap::KitChange;
use crate::numerics::read_numerics;
use crate::patterns::Patterns;
use crate::py::path::{join, normpath};
use crate::py::text::{decode, splitlines};
use crate::report::{dash_lines, full_lines, numerics_lines, proof_lines, report_lines, rust_lines};
use crate::tree::Tree;

/// The exit code of a run that printed its answer, or the help.
pub const EXIT_OK: i32 = 0;
/// The exit code of a run stopped by an error.
pub const EXIT_CRASH: i32 = 1;
/// argparse's exit code for a bad command line.
pub const EXIT_USAGE: i32 = 2;
/// How many characters of the merge-base's sha label the reminders.
const SHORT_SHA: usize = 8;
/// The prefix of the tool's own error line.
const ERROR_PREFIX: &str = "which_suites: error: ";
/// What separates a `--reach` line's names.
pub const REACH_SEPARATOR: &str = "\t";

/// Where a run happens: its folder and its hold file (`hold.hold_path()`).
pub struct Place<'a> {
    /// The current folder.
    pub cwd: &'a Path,
    /// The hold file's path.
    pub hold_file: &'a str,
}

/// Runs the tool with `args` (after argv[0]) at `place`, writing to `out` and `err`; returns the exit code.
pub fn main_with(prog: &str, args: &[String], place: &Place<'_>, out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let written = match cli::parse(args) {
        Action::Help => out.write_all(cli::help(prog).as_bytes()).map(|()| EXIT_OK),
        Action::Error(message) => err
            .write_all(cli::error_text(prog, &message).as_bytes())
            .map(|()| EXIT_USAGE),
        Action::Run(parsed) => match run_parsed(place, &parsed) {
            Ok((lines, code)) => out
                .write_all(lines.iter().map(|l| format!("{l}\n")).collect::<String>().as_bytes())
                .map(|()| code),
            Err(error) => err
                .write_all(format!("{ERROR_PREFIX}{error}\n").as_bytes())
                .map(|()| EXIT_CRASH),
        },
    };
    let flushed = out.flush().and_then(|()| err.flush());
    match (written, flushed) {
        (Ok(code), Ok(())) => code,
        _ => EXIT_CRASH,
    }
}

/// The lines to print and the exit code for parsed arguments: a `--reach` answer, or the suites for a diff.
fn run_parsed(place: &Place<'_>, parsed: &cli::Args) -> Result<(Vec<String>, i32), Error> {
    match &parsed.reach {
        Some(names) => reach_lines(place, names).map(|lines| (lines, EXIT_OK)),
        None => answer(place, parsed.base.as_deref(), parsed.files.as_deref()),
    }
}

/// The test files on disk, read as run_suites.py reads them.
struct RepoFiles<'a> {
    repo: &'a str,
}

impl SuiteFiles for RepoFiles<'_> {
    fn read(&self, path: &str) -> Result<String, Error> {
        let full = join(self.repo, path);
        fs::read(&full)
            .map(|bytes| decode(&bytes))
            .map_err(|source| Error::Io { what: full, source })
    }

    fn exists(&self, path: &str) -> bool {
        Path::new(&join(self.repo, path)).exists()
    }
}

/// The repo a run reads: its root, git, and its files (tracked, and untracked but not ignored).
struct Repo {
    path: std::path::PathBuf,
    root: String,
    git: Git,
    files: Vec<String>,
}

impl Repo {
    fn at(place: &Place<'_>) -> Result<Self, Error> {
        let path = toplevel(place.cwd)?;
        let root = path.to_string_lossy().into_owned();
        let git = Git::new(&path);
        let listed = git.run(&["ls-files", "--cached", "--others", "--exclude-standard"])?;
        let files = splitlines(&listed.stdout).into_iter().map(str::to_owned).collect();
        Ok(Self { path, root, git, files })
    }

    /// The suites, as run_suites.py discovers them.
    fn suites(&self, p: &Patterns) -> Result<Vec<(String, String)>, Error> {
        let studio = self.git.checked(&["ls-files", "--", STUDIO])?;
        discover(p, &test_files(&splitlines(&studio)), &RepoFiles { repo: &self.root })
    }
}

/// For `--reach`: one line per named suite that discovery finds, in discovery order, holding its name and then each
/// suite its closure reaches (whose own script it reads), sorted, joined by REACH_SEPARATOR. run_suites.py reads it
/// to refuse a run that reaches a held suite.
fn reach_lines(place: &Place<'_>, names: &[String]) -> Result<Vec<String>, Error> {
    let repo = Repo::at(place)?;
    let p = Patterns::new()?;
    let disk = Disk::new(&repo.root);
    let tree = Tree::new(&disk, &repo.files);
    let suites = repo.suites(&p)?;
    let wanted: BTreeSet<String> = names.iter().cloned().collect();
    let reach = suite_reach(&tree, &p, &suites, &wanted);
    Ok(suites
        .iter()
        .filter_map(|(name, _)| reach.get(name).map(|reached| (name, reached)))
        .map(|(name, reached)| {
            std::iter::once(name.as_str())
                .chain(reached.iter().map(String::as_str))
                .collect::<Vec<_>>()
                .join(REACH_SEPARATOR)
        })
        .collect())
}

/// The lines to print and the exit code.
fn answer(place: &Place<'_>, base_arg: Option<&str>, files: Option<&[String]>) -> Result<(Vec<String>, i32), Error> {
    let repo = Repo::at(place)?;
    let (repo_path, git, tree_files) = (&repo.path, &repo.git, &repo.files);
    let p = Patterns::new()?;
    let disk = Disk::new(&repo.root);
    let tree = Tree::new(&disk, tree_files);
    let mut kit_change: Option<KitChange> = None;
    let (changed, base_label): (BTreeSet<String>, String) = match files {
        Some(files) => (files.iter().map(|f| normpath(f)).collect(), BASE_PLACEHOLDER.to_owned()),
        None => {
            let base = match base_arg {
                Some(base) => base.to_owned(),
                None => match default_base(git)? {
                    Some(base) => base,
                    None => {
                        return Ok((
                            full_lines(&format!("no merge-base with {UPSTREAM} to diff against")),
                            EXIT_OK,
                        ));
                    }
                },
            };
            let Some(changed) = changed_between(git, &base)? else {
                return Ok((full_lines(&format!("git can't diff against {base}")), EXIT_OK));
            };
            let label = base_arg.map_or_else(|| base.chars().take(SHORT_SHA).collect(), str::to_owned);
            if changed.iter().any(|c| is_kit_file(&tree.real(c))) {
                kit_change = Some(
                    KitDiff {
                        git,
                        repo: repo_path,
                        p: &p,
                    }
                    .kit_change_between(&base)?,
                );
            }
            (changed, label)
        }
    };
    let suites = repo.suites(&p)?;
    let changed: Vec<String> = changed.into_iter().collect();
    let result = analyze(&tree, &p, &suites, &changed, kit_change.as_ref());
    let real_changed: BTreeSet<String> = changed.iter().map(|c| tree.real(c)).collect();
    let hold = match read_hold(place.hold_file, fs::read(place.hold_file)) {
        Ok(hold) => hold,
        Err(HoldError::Unreadable(line)) => return Ok((vec![line], UNREADABLE_EXIT)),
        Err(HoldError::NotUtf8) => return Err(Error::Decode(place.hold_file.to_owned())),
    };
    let (result, hold_lines) = hold_report(&tree, &p, &suites, result, &real_changed, hold.as_ref())?;
    let mut lines = report_lines(&result);
    lines.extend(hold_lines);
    lines.extend(numerics_lines(&read_numerics(&tree, &p)?, &real_changed));
    lines.extend(proof_lines(&tree, &p, &changed, kit_change.as_ref(), &base_label));
    lines.extend(rust_lines(&real_changed));
    lines.extend(dash_lines(&real_changed));
    Ok((lines, EXIT_OK))
}
