//! The cache's proof (the director's condition (b), 2026-11-11): a replay over main commits, oldest first. At each
//! commit, in a detached worktree of its own:
//!
//! 1. a cached run (`--cache`), which reuses what earlier commits stored for an unchanged key and runs the rest;
//! 2. a fresh run (`--no-cache`) of the same suites.
//!
//! The two must print the same lines (after [`mask`]) and exit alike: every cached verdict equals a fresh run. Across
//! commits, a key the fresh runs met before must give the same printed lines (the lines' hash in the times file).
//! Only fast non-seoul suites are replayed; the suites are the caller's `--only` arguments.
//!
//! The replay starts cold: run it from a fresh clone (`git clone --no-checkout`), whose `cache/` is its own and empty
//! (the worktrees' shared cache is the clone's), and the first commit must have no hit, or the replay fails.

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;
use std::process::{Command, Stdio};

use super::mask::mask;
use crate::repo;
use crate::timing::{NO_KEY, SOURCE_HIT, TIMES_SUFFIX};

/// A replay worktree's name prefix.
const WORKTREE_PREFIX: &str = "replay-";
/// The hex digits of a sha in names and lines.
const SHORT: usize = 9;

/// One fresh result in a times file: key, lines hash.
type Fresh = BTreeMap<String, (String, String)>;

/// The times file's suites: name to (source, key, lines hash).
fn times(log: &Path) -> Result<BTreeMap<String, (String, String, String)>, String> {
    let path = format!("{}{TIMES_SUFFIX}", log.display());
    let text = fs::read_to_string(&path).map_err(|e| format!("{path}: {e}"))?;
    Ok(text
        .lines()
        .skip(1)
        .filter_map(|line| {
            let f: Vec<&str> = line.split('\t').collect();
            match f.as_slice() {
                [name, source, _, _, _, key, lines] => Some((
                    (*name).to_owned(),
                    ((*source).to_owned(), (*key).to_owned(), (*lines).to_owned()),
                )),
                _ => None,
            }
        })
        .collect())
}

fn run(rust: &Path, dir: &Path, args: &[String], extra: &[&str], log: &Path) -> Result<(String, i32), String> {
    let out = Command::new(rust)
        .args(args)
        .args(extra)
        .arg("--log")
        .arg(log)
        .current_dir(dir)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| e.to_string())?;
    Ok((
        String::from_utf8_lossy(&out.stdout).into_owned(),
        out.status.code().unwrap_or(-1),
    ))
}

/// One commit's replay: the line to print and whether it passed. `seen` holds every key the fresh runs met, with
/// its lines hash and commit.
fn replay_one(
    root: &Path,
    rust: &Path,
    scratch: &Path,
    sha: &str,
    args: &[String],
    seen: &mut Fresh,
    first: bool,
) -> Result<(String, bool), String> {
    let short = sha.get(..SHORT).unwrap_or(sha);
    let wt = scratch.join(format!("{WORKTREE_PREFIX}{short}"));
    let wt_text = wt.to_string_lossy().into_owned();
    repo::git(root, &["worktree", "add", "--detach", &wt_text, sha]).map_err(|e| e.to_string())?;
    let result = (|| {
        let cached_log = scratch.join(format!("{WORKTREE_PREFIX}{short}-cached.log"));
        let fresh_log = scratch.join(format!("{WORKTREE_PREFIX}{short}-fresh.log"));
        let (cached, cached_code) = run(rust, &wt, args, &["--cache"], &cached_log)?;
        let (fresh, fresh_code) = run(rust, &wt, args, &["--no-cache"], &fresh_log)?;
        let hits = times(&cached_log)?.values().filter(|(s, _, _)| s == SOURCE_HIT).count();
        let fresh_times = times(&fresh_log)?;
        let mut problems = Vec::new();
        if first && hits > 0 {
            problems.push(format!("not cold: {hits} hits at the first commit"));
        }
        if mask(&cached) != mask(&fresh) || cached_code != fresh_code {
            problems.push(format!("cached and fresh differ (exit {cached_code} and {fresh_code})"));
        }
        let mut again = 0;
        for (name, (_, key, lines)) in &fresh_times {
            if key == NO_KEY {
                continue;
            }
            match seen.get(key) {
                Some((before, at)) if before != lines => {
                    problems.push(format!("{name}'s key gave other lines at {at}"));
                }
                Some(_) => again += 1,
                None => {
                    seen.insert(key.clone(), (lines.clone(), short.to_owned()));
                }
            }
        }
        let keyed = fresh_times.values().filter(|(_, k, _)| k != NO_KEY).count();
        let summary = format!(
            "{short}: {} suites, {keyed} keyed, {hits} hits, {again} keys met at an earlier commit",
            fresh_times.len()
        );
        Ok(if problems.is_empty() {
            (format!("PASS replay {summary}"), true)
        } else {
            (format!("FAIL replay {summary}: {}", problems.join("; ")), false)
        })
    })();
    let removed = repo::git(root, &["worktree", "remove", "--force", &wt_text]);
    if let Err(error) = removed {
        eprintln!("run_suites_parity: the worktree {wt_text} wasn't removed: {error}");
    }
    result
}

/// Replays `shas` (oldest first) with the `--only` arguments `args`; prints one line per commit and a DONE line, and
/// returns the exit code (1 when a commit differs).
pub fn run_replay(root: &Path, rust: &Path, scratch: &Path, args: &[String], shas: &[String]) -> i32 {
    let mut seen = Fresh::new();
    let mut failed = 0;
    for (i, sha) in shas.iter().enumerate() {
        let line = match replay_one(root, rust, scratch, sha, args, &mut seen, i == 0) {
            Ok((line, passed)) => {
                failed += usize::from(!passed);
                line
            }
            Err(error) => {
                failed += 1;
                format!("FAIL replay {sha}: not run: {error}")
            }
        };
        println!("{line}");
    }
    println!("replay DONE {} commits, {failed} differ", shas.len());
    i32::from(failed > 0)
}
