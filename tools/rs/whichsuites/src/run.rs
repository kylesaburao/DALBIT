//! A whole run (which_suites.py `main`): the command line, the repo's tree, the diff or `--files`, discovery, the
//! analysis and the printed lines, with the same output, stderr and exit code as the Python.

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
use crate::holdreport::hold_report;
use crate::kitmap::KitChange;
use crate::numerics::read_numerics;
use crate::patterns::Patterns;
use crate::py::path::{join, normpath};
use crate::py::text::{decode, splitlines};
use crate::report::{full_lines, numerics_lines, proof_lines, report_lines, rust_lines};
use crate::tree::Tree;

/// The exit code of a run that printed its answer, or the help.
pub const EXIT_OK: i32 = 0;
/// The exit code of a run Python would stop with a traceback.
pub const EXIT_CRASH: i32 = 1;
/// argparse's exit code for a bad command line.
pub const EXIT_USAGE: i32 = 2;
/// How many characters of the merge-base's sha label the reminders.
const SHORT_SHA: usize = 8;
/// The prefix of the Rust tool's own error line, for a stop the Python would show as a traceback.
const ERROR_PREFIX: &str = "which_suites: error: ";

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
        Action::Run(parsed) => match answer(place, parsed.base.as_deref(), parsed.files.as_deref()) {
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

/// The lines to print and the exit code.
fn answer(place: &Place<'_>, base_arg: Option<&str>, files: Option<&[String]>) -> Result<(Vec<String>, i32), Error> {
    let repo_path = toplevel(place.cwd)?;
    let repo = repo_path.to_string_lossy().into_owned();
    let p = Patterns::new()?;
    let git = Git::new(&repo_path);
    let listed = git.run(&["ls-files", "--cached", "--others", "--exclude-standard"])?;
    let tree_files: Vec<String> = splitlines(&listed.stdout).into_iter().map(str::to_owned).collect();
    let disk = Disk::new(&repo);
    let tree = Tree::new(&disk, &tree_files);
    let mut kit_change: Option<KitChange> = None;
    let (changed, base_label): (BTreeSet<String>, String) = match files {
        Some(files) => (files.iter().map(|f| normpath(f)).collect(), BASE_PLACEHOLDER.to_owned()),
        None => {
            let base = match base_arg {
                Some(base) => base.to_owned(),
                None => match default_base(&git)? {
                    Some(base) => base,
                    None => {
                        return Ok((
                            full_lines(&format!("no merge-base with {UPSTREAM} to diff against")),
                            EXIT_OK,
                        ));
                    }
                },
            };
            let Some(changed) = changed_between(&git, &base)? else {
                return Ok((full_lines(&format!("git can't diff against {base}")), EXIT_OK));
            };
            let label = base_arg.map_or_else(|| base.chars().take(SHORT_SHA).collect(), str::to_owned);
            if changed.iter().any(|c| is_kit_file(&tree.real(c))) {
                kit_change = Some(
                    KitDiff {
                        git: &git,
                        repo: &repo_path,
                        p: &p,
                    }
                    .kit_change_between(&base)?,
                );
            }
            (changed, label)
        }
    };
    let studio = git.checked(&["ls-files", "--", STUDIO])?;
    let suites = discover(&p, &test_files(&splitlines(&studio)), &RepoFiles { repo: &repo })?;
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
    Ok((lines, EXIT_OK))
}
