//! A whole run (which_suites.py `main`): the command line, the repo's tree, the diff or `--files`, discovery, the
//! analysis and the printed lines, with the same output, stderr and exit code as the Python.

use std::collections::BTreeSet;
use std::fs;
use std::io::Write;
use std::path::Path;

use serde_json::Value;

use crate::analyze::analyze;
use crate::cli::{self, Action};
use crate::consts::{
    BASE_PLACEHOLDER, NUMERICS_DEPENDENCIES, NUMERICS_MANIFEST, NUMERICS_README, UPSTREAM, is_kit_file,
};
use crate::diffs::{KitDiff, changed_between, default_base};
use crate::discover::{STUDIO, SuiteFiles, discover, test_files};
use crate::disk::{Disk, os_error_repr, py_str_repr, read_strict};
use crate::error::Error;
use crate::git::{Git, toplevel};
use crate::kitmap::KitChange;
use crate::patterns::Patterns;
use crate::py::path::{join, normpath};
use crate::py::re::findall0;
use crate::py::text::{decode, splitlines};
use crate::report::{NumericsInputs, full_lines, numerics_lines, proof_lines, report_lines, rust_lines};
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

/// Runs the tool with `args` (after argv[0]) from `cwd`, writing to `out` and `err`; returns the exit code.
pub fn main_with(prog: &str, args: &[String], cwd: &Path, out: &mut dyn Write, err: &mut dyn Write) -> i32 {
    let written = match cli::parse(args) {
        Action::Help => out.write_all(cli::help(prog).as_bytes()).map(|()| EXIT_OK),
        Action::Error(message) => err
            .write_all(cli::error_text(prog, &message).as_bytes())
            .map(|()| EXIT_USAGE),
        Action::Run(parsed) => match answer(cwd, parsed.base.as_deref(), parsed.files.as_deref()) {
            Ok(lines) => out
                .write_all(lines.iter().map(|l| format!("{l}\n")).collect::<String>().as_bytes())
                .map(|()| EXIT_OK),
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

/// The lines to print.
fn answer(cwd: &Path, base_arg: Option<&str>, files: Option<&[String]>) -> Result<Vec<String>, Error> {
    let repo_path = toplevel(cwd)?;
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
                    None => return Ok(full_lines(&format!("no merge-base with {UPSTREAM} to diff against"))),
                },
            };
            let Some(changed) = changed_between(&git, &base)? else {
                return Ok(full_lines(&format!("git can't diff against {base}")));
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
    let mut lines = report_lines(&result);
    lines.extend(numerics_lines(&read_numerics(&p, &repo)?, &real_changed));
    lines.extend(proof_lines(&tree, &p, &changed, kit_change.as_ref(), &base_label));
    lines.extend(rust_lines(&real_changed));
    Ok(lines)
}

/// The numerics manifest's inputs and the README's commands (`numerics_lines`' reads); an error Python catches is
/// its repr, one it doesn't stops the run.
pub fn read_numerics(p: &Patterns, repo: &str) -> Result<NumericsInputs, Error> {
    let manifest = match read_text(&join(repo, NUMERICS_MANIFEST)) {
        Ok(text) => text,
        Err(repr) => return Ok(Err(repr)),
    };
    let value: Value = match serde_json::from_str(&manifest) {
        Ok(value) => value,
        Err(error) => return Ok(Err(format!("JSONDecodeError({})", py_str_repr(&error.to_string())))),
    };
    let Value::Object(top) = value else {
        return Err(Error::ManifestType("the manifest is not an object".to_owned()));
    };
    let Some(dependencies) = top.get(NUMERICS_DEPENDENCIES) else {
        return Ok(Err(format!("KeyError({})", py_str_repr(NUMERICS_DEPENDENCIES))));
    };
    let inputs: BTreeSet<String> = match dependencies {
        Value::Object(map) => map.keys().cloned().collect(),
        Value::Array(items) => items.iter().filter_map(|v| v.as_str().map(str::to_owned)).collect(),
        Value::String(text) => text.chars().map(String::from).collect(),
        other => return Err(Error::ManifestType(other.to_string())),
    };
    let readme = match read_text(&join(repo, NUMERICS_README)) {
        Ok(text) => text,
        Err(repr) => return Ok(Err(repr)),
    };
    let commands = findall0(&p.numerics_command, &readme)
        .into_iter()
        .map(str::to_owned)
        .collect();
    Ok(Ok((inputs, commands)))
}

/// A strict UTF-8 read, or the repr of Python's error.
fn read_text(path: &str) -> Result<String, String> {
    match read_strict(path) {
        Ok(Some(text)) => Ok(text),
        Ok(None) => Err(format!("UnicodeDecodeError('utf-8', {})", py_str_repr(path))),
        Err(error) => Err(os_error_repr(&error)),
    }
}
