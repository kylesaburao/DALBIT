//! The parity harness (brief 62 rules 2 and 3): runs studio/gates/which_suites.py and the `which_suites` binary on
//! the same cases in one scratch worktree at the current sha, and compares stdout, stderr and the exit code byte for
//! byte, timing each run. The binary runs through a link named like the Python script, so argparse's program name
//! (argv[0]'s basename) matches too.

pub mod cases;
pub mod compare;

use std::fs;
use std::io::Write;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::time::Instant;

use crate::error::Error;
use crate::git::Git;
use crate::py::text::splitlines;
use cases::{Case, Edit, commit_case, docs_only, edit_cases, fixed_cases};
use compare::{Outcome, Timing, first_difference};

/// The Python tool, from a worktree's root.
pub const PYTHON_TOOL: &str = "studio/gates/which_suites.py";
/// The Python interpreter.
const PYTHON: &str = "python3";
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
    /// The `which_suites` binary.
    pub rust_bin: PathBuf,
    /// Where the scratch worktree and the binary's link go (made and removed by the harness).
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
    /// The Python's run time in seconds.
    pub python_s: f64,
    /// The Rust's run time in seconds.
    pub rust_s: f64,
}

/// Runs `program args` in `dir`, timed.
fn timed(program: &Path, args: &[String], dir: &Path) -> Result<(Outcome, f64), Error> {
    let start = Instant::now();
    let output = Command::new(program)
        .args(args)
        .current_dir(dir)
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
        &read(crate::consts::PALETTE_FILE)?,
        &read("tools/rs/Cargo.toml")?,
        &read("docs/HANDOFF.md")?,
    ));
    cases.extend(commit_cases(git, commits)?);
    Ok(cases)
}

/// Puts a case's edits in place; returns what to restore (each path's old text, None for a new file).
/// Each edited path's old text, None for a new file.
type Restore = Vec<(PathBuf, Option<Vec<u8>>)>;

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

/// Runs one case on both tools.
fn run_case(case: &Case, scratch: &Path, link: &Path) -> Result<CaseResult, Error> {
    let restore = apply(scratch, &case.edits)?;
    let mut python_args = vec![PYTHON_TOOL.to_owned()];
    python_args.extend(case.args.iter().cloned());
    let python = timed(Path::new(PYTHON), &python_args, scratch);
    let rust = timed(link, &case.args, scratch);
    undo(restore)?;
    let ((python, python_s), (rust, rust_s)) = (python?, rust?);
    Ok(CaseResult {
        name: case.name.clone(),
        difference: first_difference(&python, &rust),
        python_s,
        rust_s,
    })
}

/// Runs every case, writing one line per case to `out`, then the summary; returns the results.
pub fn run(config: &Config, out: &mut dyn Write) -> Result<Vec<CaseResult>, Error> {
    let git = Git::new(&config.repo);
    let sha = crate::py::text::strip(&git.checked(&["rev-parse", "HEAD"])?).to_owned();
    let worktree = config.scratch.join("wt");
    let link_dir = config.scratch.join("bin");
    fs::create_dir_all(&link_dir).map_err(|source| Error::Io {
        what: link_dir.display().to_string(),
        source,
    })?;
    let link = link_dir.join(Path::new(PYTHON_TOOL).file_name().unwrap_or_default());
    std::os::unix::fs::symlink(&config.rust_bin, &link).map_err(|source| Error::Io {
        what: link.display().to_string(),
        source,
    })?;
    git.checked(&["worktree", "add", "--detach", &worktree.to_string_lossy(), &sha])?;
    let results = all_cases(&git, &worktree, config.commits).and_then(|cases| {
        let io = |source| Error::Io {
            what: "the report".to_owned(),
            source,
        };
        writeln!(out, "sha {sha}, {} cases", cases.len()).map_err(io)?;
        let mut results = Vec::new();
        for case in &cases {
            let result = run_case(case, &worktree, &link)?;
            let line = match &result.difference {
                None => format!(
                    "SAME {} (python {:.2}s, rust {:.2}s)",
                    result.name, result.python_s, result.rust_s
                ),
                Some(diff) => format!("DIFF {}: {diff}", result.name),
            };
            writeln!(out, "{line}").map_err(io)?;
            results.push(result);
        }
        Ok(results)
    });
    let removed = git.checked(&["worktree", "remove", "--force", &worktree.to_string_lossy()]);
    fs::remove_file(&link).map_err(|source| Error::Io {
        what: link.display().to_string(),
        source,
    })?;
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
