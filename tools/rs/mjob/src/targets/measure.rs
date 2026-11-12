//! Disk use and activity: a target's bytes on disk (allocated blocks, each hard-linked file once, as `du` counts) and
//! newest file time in one walk that never follows a link, a worktree's newest tracked file (`git ls-files`), and a
//! small parallel map for running either over many folders.

use std::collections::HashSet;
use std::fs;
use std::io;
use std::os::unix::fs::MetadataExt;
use std::path::Path;
use std::process::Command;
use std::sync::atomic::{AtomicUsize, Ordering};
use std::thread;
use std::time::SystemTime;

/// The size of the unit `st_blocks` counts in.
pub const BLOCK_BYTES: u64 = 512;
/// The threads a parallel map uses: the walks are disk-bound, so more gain little.
pub const WALKERS: usize = 8;

/// A folder's disk use and the newest modified time of a file in it.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Usage {
    /// Bytes allocated on disk.
    pub bytes: u64,
    /// The newest file's modified time; `None` with no files.
    pub newest: Option<SystemTime>,
}

/// `dir`'s disk use and newest file, walked without following links; an entry that can't be read is skipped.
pub fn usage(dir: &Path) -> Usage {
    let mut usage = Usage { bytes: 0, newest: None };
    let mut seen = HashSet::new();
    let mut stack = vec![dir.to_path_buf()];
    while let Some(folder) = stack.pop() {
        let Ok(entries) = fs::read_dir(&folder) else {
            continue;
        };
        for entry in entries.flatten() {
            let Ok(meta) = entry.metadata() else {
                continue;
            };
            if meta.nlink() > 1 && !meta.is_dir() && !seen.insert((meta.dev(), meta.ino())) {
                continue;
            }
            usage.bytes += meta.blocks() * BLOCK_BYTES;
            if meta.is_dir() {
                stack.push(entry.path());
            } else if let Ok(time) = meta.modified() {
                usage.newest = usage.newest.max(Some(time));
            }
        }
    }
    usage
}

/// The newest modified time of `worktree`'s tracked files: `None` when the worktree is gone or tracks nothing, an
/// error when git can't list them.
pub fn tracked_newest(worktree: &Path) -> io::Result<Option<SystemTime>> {
    if !worktree.exists() {
        return Ok(None);
    }
    let out = Command::new("git")
        .arg("-C")
        .arg(worktree)
        .args(["ls-files", "-z"])
        .output()?;
    if !out.status.success() {
        return Err(io::Error::other(format!(
            "git ls-files failed in {}",
            worktree.display()
        )));
    }
    let text = String::from_utf8_lossy(&out.stdout);
    Ok(text
        .split('\0')
        .filter(|name| !name.is_empty())
        .filter_map(|name| {
            fs::symlink_metadata(worktree.join(name))
                .and_then(|m| m.modified())
                .ok()
        })
        .max())
}

/// `f` over `items` on [`WALKERS`] threads, the results in `items`' order; a panic in `f` panics here.
pub fn par_map<T: Sync, R: Send>(items: &[T], f: impl Fn(&T) -> R + Sync) -> Vec<R> {
    let next = AtomicUsize::new(0);
    let mut done: Vec<(usize, R)> = thread::scope(|scope| {
        let workers: Vec<_> = (0..WALKERS.min(items.len()))
            .map(|_| {
                scope.spawn(|| {
                    let mut part = Vec::new();
                    loop {
                        let i = next.fetch_add(1, Ordering::Relaxed);
                        let Some(item) = items.get(i) else {
                            break;
                        };
                        part.push((i, f(item)));
                    }
                    part
                })
            })
            .collect();
        workers
            .into_iter()
            .flat_map(|w| w.join().unwrap_or_else(|panic| std::panic::resume_unwind(panic)))
            .collect()
    });
    done.sort_by_key(|(i, _)| *i);
    done.into_iter().map(|(_, r)| r).collect()
}
