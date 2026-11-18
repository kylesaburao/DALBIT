//! Temp files for one run, as Python's `tempfile.mkstemp` and `mkdtemp` make them: in the system temp folder
//! (`$TMPDIR`), or beside the repo for the base's worktree ([`TempDir::beside`]), created exclusively, removed when
//! dropped. They hold the run's sourcemap, sentinels and the base's tree, never a computed result (those go to
//! `cache/`).

use std::fs::{self, OpenOptions};
use std::io;
use std::path::{Path, PathBuf};
use std::sync::atomic::{AtomicU64, Ordering};

use crate::error::GateError;

/// Starts every temp name.
const PREFIX: &str = "code-quality-";
/// Names tried before giving up.
const TRIES: u32 = 64;
/// Makes names unique within the process.
static COUNTER: AtomicU64 = AtomicU64::new(0);

fn candidate(suffix: &str) -> PathBuf {
    candidate_in(&std::env::temp_dir(), PREFIX, suffix)
}

/// A fresh name in `folder`: `prefix`, then the process, a counter and the clock, then `suffix`.
fn candidate_in(folder: &Path, prefix: &str, suffix: &str) -> PathBuf {
    let n = COUNTER.fetch_add(1, Ordering::Relaxed);
    let nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.subsec_nanos());
    folder.join(format!("{prefix}{}-{n}-{nanos}{suffix}", std::process::id()))
}

/// Tries `make` on fresh names until one is created.
fn create(suffix: &str, make: impl Fn(&Path) -> io::Result<()>) -> Result<PathBuf, GateError> {
    create_with(|| candidate(suffix), make)
}

/// Tries `make` on the names `name` gives until one is created.
fn create_with(name: impl Fn() -> PathBuf, make: impl Fn(&Path) -> io::Result<()>) -> Result<PathBuf, GateError> {
    let mut last = None;
    for _ in 0..TRIES {
        let path = name();
        match make(&path) {
            Ok(()) => return Ok(path),
            Err(e) if e.kind() == io::ErrorKind::AlreadyExists => last = Some((path, e)),
            Err(e) => return Err(GateError::io("create", &path, e)),
        }
    }
    let (path, e) = last.unwrap_or_else(|| (std::env::temp_dir(), io::Error::other("no name tried")));
    Err(GateError::io("create", &path, e))
}

/// An empty temp file, removed on drop.
#[derive(Debug)]
pub struct TempFile(PathBuf);

impl TempFile {
    /// A new empty file named with `suffix`.
    pub fn new(suffix: &str) -> Result<Self, GateError> {
        create(suffix, |p| {
            OpenOptions::new().write(true).create_new(true).open(p).map(drop)
        })
        .map(Self)
    }

    /// Its path.
    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for TempFile {
    fn drop(&mut self) {
        let _ = fs::remove_file(&self.0);
    }
}

/// A temp folder, removed with its contents on drop (Python's `shutil.rmtree(..., ignore_errors=True)`).
#[derive(Debug)]
pub struct TempDir(PathBuf);

impl TempDir {
    /// A new empty folder.
    pub fn new() -> Result<Self, GateError> {
        create("", |p| fs::create_dir(p)).map(Self)
    }

    /// A new empty folder beside `path`, in its parent folder, named `.<path's name>-<tag>-...`: its ancestors are
    /// `path`'s, so a key that names the folders above a tree by their path from it is the same for both.
    pub fn beside(path: &Path, tag: &str) -> Result<Self, GateError> {
        let parent = path.parent().unwrap_or(path);
        let name = path
            .file_name()
            .map_or_else(String::new, |n| n.to_string_lossy().into_owned());
        let prefix = format!(".{name}-{tag}-");
        create_with(|| candidate_in(parent, &prefix, ""), |p| fs::create_dir(p)).map(Self)
    }

    /// Its path.
    pub fn path(&self) -> &Path {
        &self.0
    }
}

impl Drop for TempDir {
    fn drop(&mut self) {
        let _ = fs::remove_dir_all(&self.0);
    }
}
