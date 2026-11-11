//! Temp files for one run, as Python's `tempfile.mkstemp` and `mkdtemp` make them: in the system temp folder
//! (`$TMPDIR`), created exclusively, removed when dropped. They hold the run's sourcemap and sentinels, never a
//! computed result (those go to `cache/`).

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
    let n = COUNTER.fetch_add(1, Ordering::Relaxed);
    let nanos = std::time::SystemTime::now()
        .duration_since(std::time::UNIX_EPOCH)
        .map_or(0, |d| d.subsec_nanos());
    std::env::temp_dir().join(format!("{PREFIX}{}-{n}-{nanos}{suffix}", std::process::id()))
}

/// Tries `make` on fresh names until one is created.
fn create(suffix: &str, make: impl Fn(&Path) -> io::Result<()>) -> Result<PathBuf, GateError> {
    let mut last = None;
    for _ in 0..TRIES {
        let path = candidate(suffix);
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
