//! msizes's errors: what it couldn't read or make, each naming the file or instance.

use std::fmt;
use std::io;
use std::path::PathBuf;

/// What msizes couldn't do.
#[derive(Debug)]
pub enum Error {
    /// A file system call failed: the step, the path and the OS error.
    Io {
        /// The step, for example `"read"`.
        op: &'static str,
        /// The path it was done on.
        path: PathBuf,
        /// The error.
        source: io::Error,
    },
    /// A file that isn't the JSON it should be (a project, a sourcemap or a `.model.json`).
    Json {
        /// The file.
        path: String,
        /// What is wrong.
        reason: String,
    },
    /// `rojo sourcemap` didn't start or failed.
    Rojo(String),
    /// A script instance with no file Rojo reads its Source from.
    NoSourceFile(String),
    /// A script instance whose Source comes from a file kind msizes doesn't size (`.json`, `.toml`, a model file).
    UnsupportedSource {
        /// The instance's full name.
        path: String,
        /// The file.
        file: String,
    },
    /// A script file that isn't UTF-8, which Rojo refuses too.
    NotUtf8(String),
    /// An instance name holding a tab or a line break, which a TSV row can't hold.
    BadName(String),
    /// A TSV line that isn't a row: the file, the line's number (from 1) and why.
    Tsv {
        /// The file.
        file: String,
        /// The line's number, from 1.
        line: usize,
        /// What is wrong.
        reason: String,
    },
    /// A place row outside every mapped root: the place TSV came from other roots than the disk TSV's.
    OutsideRoots(String),
    /// A `--folder` that names no folder of the disk TSV (empty when none was given).
    Folder(String),
    /// A disk TSV path that doesn't end in [`crate::tsv::EXTENSION`].
    OutPath(String),
    /// A snippet page outside the disk TSV's pages.
    Page {
        /// The page asked for.
        page: usize,
        /// The last page.
        pages: usize,
    },
}

impl Error {
    /// An [`Error::Io`] for `op` on `path`.
    pub fn io(op: &'static str, path: impl Into<PathBuf>, source: io::Error) -> Self {
        Self::Io {
            op,
            path: path.into(),
            source,
        }
    }

    /// An [`Error::Json`] for `path`.
    pub fn json(path: impl Into<String>, reason: impl Into<String>) -> Self {
        Self::Json {
            path: path.into(),
            reason: reason.into(),
        }
    }
}

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { op, path, source } => write!(f, "{op} {}: {source}", path.display()),
            Self::Json { path, reason } => write!(f, "{path}: {reason}"),
            Self::Rojo(reason) => write!(f, "rojo sourcemap: {reason}"),
            Self::NoSourceFile(path) => write!(f, "{path}: no .lua, .luau or .model.json file holds its Source"),
            Self::UnsupportedSource { path, file } => {
                write!(f, "{path}: its Source comes from {file}, a kind msizes doesn't size")
            }
            Self::NotUtf8(file) => write!(f, "{file}: not UTF-8 (Rojo refuses it too)"),
            Self::BadName(name) => write!(f, "instance name {name:?} holds a tab or a line break"),
            Self::Tsv { file, line, reason } => write!(f, "{file}:{line}: {reason}"),
            Self::OutsideRoots(path) => {
                write!(
                    f,
                    "place row {path} is under none of the disk TSV's roots: rerun the snippet with them"
                )
            }
            Self::Page { page, pages } => write!(f, "page {page} is past the last page, {pages}"),
            Self::Folder(name) if name.is_empty() => write!(f, "snippet --folder needs a folder name"),
            Self::Folder(name) => write!(f, "--folder {name}: no script of the disk TSV is in that folder"),
            Self::OutPath(path) => write!(f, "--out {path}: must end in {}", crate::tsv::EXTENSION),
        }
    }
}

impl std::error::Error for Error {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Io { source, .. } => Some(source),
            _ => None,
        }
    }
}
