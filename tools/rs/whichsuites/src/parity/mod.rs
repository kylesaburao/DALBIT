//! The parity harness (brief 62 rules 2 and 3): runs a reference build of `which_suites` and this one on the same
//! cases in one scratch worktree at the current sha, and compares stdout, stderr and the exit code byte for byte,
//! timing each run. A narrowing is proved with it: every case whose output changed is listed with the stdout lines
//! only one build printed. Both run through links named `which_suites`, so argparse's program name (`argv[0]`'s
//! basename) is the same.

pub mod cases;
pub mod compare;
pub mod holds;

use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::Instant;

use crate::error::Error;
use crate::git::Git;
use crate::hold::HOLD_FILE_ENV;
use crate::py::text::splitlines;
use cases::{Case, Edit, HoldFile, commit_case, docs_only, edit_cases, fixed_cases};
use compare::{Outcome, Timing, changed_lines, first_difference};

/// The name both builds run under.
pub const TOOL_NAME: &str = "which_suites";
/// The link folders' names under the scratch folder's `bin`.
const REFERENCE_DIR: &str = "reference";
/// This build's link folder.
const CURRENT_DIR: &str = "current";
/// The upstream branch whose history gives the commit cases.
const UPSTREAM: &str = "origin/main";
/// How far back the commit cases look (`git log -n`).
pub const LOG_DEPTH: usize = 300;
/// How many code commits make cases.
pub const COMMIT_CASES: usize = 150;

/// The harness's inputs.
pub struct Config {
    /// The repo to take the sha and history from.
    pub repo: PathBuf,
    /// The reference build of `which_suites`.
    pub reference: PathBuf,
    /// This build of `which_suites`.
    pub current: PathBuf,
    /// Where the scratch worktree and the builds' links go (made and removed by the harness).
    pub scratch: PathBuf,
    /// How many commit cases.
    pub commits: usize,
}

/// One case's result.
pub struct CaseResult {
    /// The case's name.
    pub name: String,
    /// The first difference, or None when byte-identical.
    pub difference: Option<String>,
    /// The stdout lines only one build printed (`- ` the reference's, `+ ` this build's), when they differ.
    pub changed_lines: Vec<String>,
    /// The reference's run time in seconds.
    pub reference_s: f64,
    /// This build's run time in seconds.
    pub current_s: f64,
}

/// The hold file every case's runs read, beside the scratch worktree so it is never an untracked file in it.
const HOLD_NAME: &str = "hold.json";

/// Runs `program args` in `dir` with the hold file at `hold`, timed.
fn timed(program: &Path, args: &[String], dir: &Path, hold: &Path) -> Result<(Outcome, f64), Error> {
    let start = Instant::now();
    let output = Command::new(program)
        .args(args)
        .current_dir(dir)
        .env(HOLD_FILE_ENV, hold)
        .stdin(Stdio::null())
        .output()
        .map_err(|source| Error::Io {
            what: program.display().to_string(),
            source,
        })?;
    let seconds = start.elapsed().as_secs_f64();
    Ok((
        Outcome {
            stdout: output.stdout,
            stderr: output.stderr,
            code: output.status.code(),
        },
        seconds,
    ))
}

/// The commit cases: `--files` with each recent code commit's changed paths (first parent).
fn commit_cases(git: &Git, count: usize) -> Result<Vec<Case>, Error> {
    let depth = LOG_DEPTH.to_string();
    let log = git.checked(&["log", "--format=%H", "-n", &depth, UPSTREAM])?;
    let mut cases = Vec::new();
    for sha in splitlines(&log) {
        if cases.len() >= count {
            break;
        }
        let parent = format!("{sha}^");
        let diff = git.run(&["diff", "--name-only", "--no-renames", &parent, sha])?;
        let paths: Vec<String> = splitlines(&diff.stdout).into_iter().map(str::to_owned).collect();
        if diff.ok && !paths.is_empty() && !docs_only(&paths) {
            cases.push(commit_case(sha, &paths));
        }
    }
    Ok(cases)
}

/// Every case, the edit cases built from the scratch worktree's files.
fn all_cases(git: &Git, scratch: &Path, commits: usize) -> Result<Vec<Case>, Error> {
    let read = |path: &str| {
        let full = scratch.join(path);
        fs::read_to_string(&full).map_err(|source| Error::Io {
            what: full.display().to_string(),
            source,
        })
    };
    let mut cases = fixed_cases();
    cases.extend(edit_cases(
        &read(crate::consts::KIT_ENTRY)?,
        &read(crate::consts::PALETTE_MODULE)?,
        &read("tools/rs/Cargo.toml")?,
        &read("docs/HANDOFF.md")?,
    ));
    cases.extend(holds::hold_cases());
    cases.extend(commit_cases(git, commits)?);
    Ok(cases)
}

/// Each edited path's old text, None for a new file.
type Restore = Vec<(PathBuf, Option<Vec<u8>>)>;

/// Puts a case's edits in place; returns what to restore.
fn apply(scratch: &Path, edits: &[Edit]) -> Result<Restore, Error> {
    let mut restore = Vec::new();
    for edit in edits {
        let full = scratch.join(&edit.path);
        let old = fs::read(&full).ok();
        fs::write(&full, &edit.text).map_err(|source| Error::Io {
            what: full.display().to_string(),
            source,
        })?;
        restore.push((full, old));
    }
    Ok(restore)
}

fn undo(restore: Restore) -> Result<(), Error> {
    for (full, old) in restore {
        let done = match old {
            Some(bytes) => fs::write(&full, bytes),
            None => fs::remove_file(&full),
        };
        done.map_err(|source| Error::Io {
            what: full.display().to_string(),
            source,
        })?;
    }
    Ok(())
}

fn io_error(path: &Path) -> impl FnOnce(std::io::Error) -> Error + '_ {
    move |source| Error::Io {
        what: path.display().to_string(),
        source,
    }
}

/// Puts the case's hold file (or folder) at `hold`.
fn place_hold(hold: &Path, file: Option<&HoldFile>) -> Result<(), Error> {
    match file {
        None => Ok(()),
        Some(HoldFile::Text(text)) => fs::write(hold, text).map_err(io_error(hold)),
        Some(HoldFile::Folder) => fs::create_dir(hold).map_err(io_error(hold)),
    }
}

/// Removes what `place_hold` put at `hold`.
fn clear_hold(hold: &Path, file: Option<&HoldFile>) -> Result<(), Error> {
    match file {
        None => Ok(()),
        Some(HoldFile::Text(_)) => fs::remove_file(hold).map_err(io_error(hold)),
        Some(HoldFile::Folder) => fs::remove_dir(hold).map_err(io_error(hold)),
    }
}

/// The two builds' links.
struct Links {
    reference: PathBuf,
    current: PathBuf,
}

impl Links {
    /// Links `config`'s builds under `scratch/bin`, each named TOOL_NAME.
    fn make(config: &Config) -> Result<Self, Error> {
        let bin = config.scratch.join("bin");
        let link = |dir: &str, target: &Path| -> Result<PathBuf, Error> {
            let folder = bin.join(dir);
            fs::create_dir_all(&folder).map_err(io_error(&folder))?;
            let path = folder.join(TOOL_NAME);
            std::os::unix::fs::symlink(target, &path).map_err(io_error(&path))?;
            Ok(path)
        };
        Ok(Self {
            reference: link(REFERENCE_DIR, &config.reference)?,
            current: link(CURRENT_DIR, &config.current)?,
        })
    }

    fn remove(&self) -> Result<(), Error> {
        for path in [&self.reference, &self.current] {
            fs::remove_file(path).map_err(io_error(path))?;
        }
        Ok(())
    }
}

/// Runs one case on both builds.
fn run_case(case: &Case, scratch: &Path, links: &Links, hold: &Path) -> Result<CaseResult, Error> {
    let restore = apply(scratch, &case.edits)?;
    place_hold(hold, case.hold.as_ref())?;
    let reference = timed(&links.reference, &case.args, scratch, hold);
    let current = timed(&links.current, &case.args, scratch, hold);
    clear_hold(hold, case.hold.as_ref())?;
    undo(restore)?;
    let ((reference, reference_s), (current, current_s)) = (reference?, current?);
    Ok(CaseResult {
        name: case.name.clone(),
        difference: first_difference(&reference, &current),
        changed_lines: changed_lines(&reference.stdout, &current.stdout),
        reference_s,
        current_s,
    })
}

/// Runs every case, writing one line per case to `out`, then the summary; returns the results.
pub fn run(config: &Config, out: &mut dyn Write) -> Result<Vec<CaseResult>, Error> {
    let git = Git::new(&config.repo);
    let sha = crate::py::text::strip(&git.checked(&["rev-parse", "HEAD"])?).to_owned();
    let worktree = config.scratch.join("wt");
    let links = Links::make(config)?;
    let hold = config.scratch.join(HOLD_NAME);
    git.checked(&["worktree", "add", "--detach", &worktree.to_string_lossy(), &sha])?;
    let results = all_cases(&git, &worktree, config.commits).and_then(|cases| {
        let io = |source| Error::Io {
            what: "the report".to_owned(),
            source,
        };
        writeln!(out, "sha {sha}, {} cases", cases.len()).map_err(io)?;
        let mut results = Vec::new();
        for case in &cases {
            let result = run_case(case, &worktree, &links, &hold)?;
            let line = match &result.difference {
                None => format!(
                    "SAME {} (reference {:.2}s, current {:.2}s)",
                    result.name, result.reference_s, result.current_s
                ),
                Some(diff) => format!("DIFF {}: {diff}", result.name),
            };
            writeln!(out, "{line}").map_err(io)?;
            for changed in &result.changed_lines {
                writeln!(out, "  {changed}").map_err(io)?;
            }
            results.push(result);
        }
        Ok(results)
    });
    let removed = git.checked(&["worktree", "remove", "--force", &worktree.to_string_lossy()]);
    links.remove()?;
    let results = results?;
    removed?;
    let timing = Timing::of(&results);
    for line in compare::summary(&results, &timing) {
        writeln!(out, "{line}").map_err(|source| Error::Io {
            what: "the report".to_owned(),
            source,
        })?;
    }
    Ok(results)
}
