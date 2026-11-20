//! StyLua formatting of the generated modules (generate.py `format_luau_batch`): the same bytes as formatting each
//! module alone, with the modules split into batches that run side by side.
//!
//! A batch writes its modules into a private folder, runs one StyLua process (one thread) over the named files, then
//! runs it again over the modules the last pass changed, up to [`MAX_FORMAT_PASSES`] more times: a module is done when a
//! pass leaves it unchanged, and fails when it is still changing after the last. Each file is named (a folder argument
//! would let an ignore file in a parent skip every module with exit status 0). Each batch is one pool slot
//! ([`crate::jobs`]). A rejected module fails the run with `StyLua rejected generated modules [names]: <stderr>` and the
//! folder its unformatted modules are kept in.

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Stdio};
use std::sync::mpsc;
use std::thread;
use std::time::Duration;

use luaubundle::TempDir;

use crate::error::{self, Error, Result};
use crate::jobs::Workers;
use crate::py;

/// StyLua's binary, its config file in the repo and the flags every run takes.
const STYLUA: &str = "stylua";
const CONFIG_FLAG: &str = "--config-path";
const CONFIG_FILE: &str = "stylua.toml";
/// StyLua's own thread pool costs more CPU than a batch saves.
const THREADS_FLAGS: [&str; 2] = ["--num-threads", "1"];
/// The passes after the first that look for a module still changing.
const MAX_FORMAT_PASSES: usize = 3;
/// One StyLua run's budget per module in it.
const FORMAT_TIMEOUT: Duration = Duration::from_secs(60);
/// The temporary folders' names: a batch's working files and the kept inputs of a failure.
const BATCH_PREFIX: &str = "moonlight-format-batch-";
const KEPT_PREFIX: &str = "moonlight-prepared-format-";
/// The process of a kill.
const KILL: &str = "kill";

/// The formatted modules, in `sources`' order, formatted in batches of about `per_batch` bytes of source side by side
/// on `workers`.
pub fn format_batch(repo: &Path, sources: &[(String, String)], workers: &Workers) -> Result<Vec<(String, Vec<u8>)>> {
    let batches = split(sources, workers.count());
    let results = workers.run(batches.len(), |index| format_one_batch(repo, sources, &batches[index]));
    let mut formatted: BTreeMap<usize, Vec<u8>> = BTreeMap::new();
    for result in results {
        formatted.extend(result?);
    }
    Ok(sources
        .iter()
        .enumerate()
        .map(|(i, (name, _))| (name.clone(), formatted.remove(&i).unwrap_or_default()))
        .collect())
}

/// The indexes of `sources` in `count` batches, the largest modules first onto the lightest batch.
fn split(sources: &[(String, String)], count: usize) -> Vec<Vec<usize>> {
    let count = count.clamp(1, sources.len().max(1));
    let mut order: Vec<usize> = (0..sources.len()).collect();
    order.sort_by_key(|&i| std::cmp::Reverse(sources[i].1.len()));
    let mut batches: Vec<(usize, Vec<usize>)> = vec![(0, Vec::new()); count];
    for i in order {
        if let Some(lightest) = batches.iter_mut().min_by_key(|(weight, _)| *weight) {
            lightest.0 += sources[i].1.len();
            lightest.1.push(i);
        }
    }
    batches
        .into_iter()
        .map(|(_, items)| items)
        .filter(|items| !items.is_empty())
        .collect()
}

/// One batch's modules formatted to a fixed point: `(index in sources, formatted bytes)`.
fn format_one_batch(repo: &Path, sources: &[(String, String)], batch: &[usize]) -> Result<Vec<(usize, Vec<u8>)>> {
    let temp = TempDir::new(BATCH_PREFIX)?;
    let mut paths: Vec<(usize, PathBuf)> = Vec::with_capacity(batch.len());
    for &i in batch {
        let path = temp.path().join(&sources[i].0);
        fs::write(&path, sources[i].1.as_bytes()).map_err(|e| error::os(&e, Some(&path)))?;
        paths.push((i, path));
    }
    let outcome = settle(repo, &paths, sources);
    outcome.map_err(|e| match e {
        Error::Value(message) => Error::Value(format!(
            "{message}; inputs preserved at {}",
            preserve(sources).display()
        )),
        other => other,
    })
}

/// The first pass over every module, then passes over the ones that still change.
fn settle(repo: &Path, paths: &[(usize, PathBuf)], sources: &[(String, String)]) -> Result<Vec<(usize, Vec<u8>)>> {
    run_stylua(repo, paths, sources)?;
    let mut formatted: BTreeMap<usize, Vec<u8>> = read_all(paths)?;
    let mut pending: Vec<(usize, PathBuf)> = paths.to_vec();
    for _ in 0..MAX_FORMAT_PASSES {
        run_stylua(repo, &pending, sources)?;
        let current = read_all(&pending)?;
        pending.retain(|(i, _)| current.get(i) != formatted.get(i));
        formatted.extend(current);
        if pending.is_empty() {
            return Ok(formatted.into_iter().collect());
        }
    }
    let names: Vec<&str> = pending.iter().map(|(i, _)| sources[*i].0.as_str()).collect();
    error::value(format!("StyLua output did not stabilize for {}", py::repr_strs(&names)))
}

fn read_all(paths: &[(usize, PathBuf)]) -> Result<BTreeMap<usize, Vec<u8>>> {
    paths
        .iter()
        .map(|(i, path)| {
            fs::read(path)
                .map(|bytes| (*i, bytes))
                .map_err(|e| error::os(&e, Some(path)))
        })
        .collect()
}

/// One StyLua process over the files, with its time limit; a nonzero exit names the modules whose path is in its stderr.
fn run_stylua(repo: &Path, paths: &[(usize, PathBuf)], sources: &[(String, String)]) -> Result<()> {
    let timeout = FORMAT_TIMEOUT * u32::try_from(paths.len()).unwrap_or(u32::MAX);
    let child = Command::new(STYLUA)
        .arg(CONFIG_FLAG)
        .arg(repo.join(CONFIG_FILE))
        .args(THREADS_FLAGS)
        .args(paths.iter().map(|(_, p)| p))
        .stdout(Stdio::null())
        .stderr(Stdio::piped())
        .spawn()
        .map_err(|e| Error::Os(format!("{STYLUA}: {e}")))?;
    let pid = child.id();
    let (tx, rx) = mpsc::channel();
    thread::spawn(move || {
        let _ = tx.send(child.wait_with_output());
    });
    let output = match rx.recv_timeout(timeout) {
        Ok(output) => output.map_err(|e| error::os(&e, None))?,
        Err(_) => {
            let _ = Command::new(KILL).arg(pid.to_string()).status();
            return error::value(format!(
                "formatter exceeded {} seconds for {} modules",
                timeout.as_secs(),
                paths.len()
            ));
        }
    };
    if output.status.success() {
        return Ok(());
    }
    let stderr = String::from_utf8_lossy(&output.stderr);
    let rejected: Vec<&str> = paths
        .iter()
        .filter(|(_, path)| stderr.contains(&format!("{}:", path.display())))
        .map(|(i, _)| sources[*i].0.as_str())
        .collect();
    error::value(format!(
        "StyLua rejected generated modules {}: {stderr}",
        py::repr_strs(&rejected)
    ))
}

/// Keeps a failed batch's unformatted modules for diagnosis, in a folder of their own that outlives the run.
fn preserve(sources: &[(String, String)]) -> PathBuf {
    let kept = std::env::temp_dir().join(format!("{KEPT_PREFIX}{}", std::process::id()));
    let _ = fs::create_dir_all(&kept);
    for (name, source) in sources {
        let _ = fs::write(kept.join(name), source.as_bytes());
    }
    kept
}
