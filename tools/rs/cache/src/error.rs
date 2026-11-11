//! The cache's errors ([`CacheError`]) and the warnings it returns instead of failing ([`CacheWarning`]).

use std::fmt;
use std::io;
use std::path::PathBuf;

/// What a cache call couldn't do.
#[derive(Debug)]
pub enum CacheError {
    /// A file system call failed: what was being done, on which path, and the OS error.
    Io {
        /// The step, for example `"write"` or `"rename"`.
        op: &'static str,
        /// The path it was done on.
        path: PathBuf,
        /// The error.
        source: io::Error,
    },
    /// A tool name outside [`crate::TOOL_CHARS`] (or empty).
    BadTool(String),
    /// An empty item name.
    EmptyItem,
    /// An item whose encoded name is longer than [`crate::MAX_ITEM_BYTES`].
    ItemTooLong(String),
    /// Text that isn't a full lowercase hex fingerprint.
    BadHex(String),
    /// A path under a code-hash folder that isn't UTF-8, so it can't be hashed the same on every machine.
    NonUtf8Path(PathBuf),
    /// [`crate::shared_root`] found no git repo holding the folder: the folder and why.
    NoRepo {
        /// The folder searched from.
        start: PathBuf,
        /// What git said.
        why: String,
    },
    /// A `Cargo.toml` the code-hash closure ([`crate::code_closure_of`]) can't read with certainty, or a dependency
    /// in it that it can't resolve.
    Manifest {
        /// The manifest.
        path: PathBuf,
        /// The 1-based line, when one line is at fault.
        line: Option<usize>,
        /// What it couldn't read.
        reason: &'static str,
    },
}

impl CacheError {
    /// An [`CacheError::Io`] for `op` on `path`.
    pub fn io(op: &'static str, path: impl Into<PathBuf>, source: io::Error) -> Self {
        Self::Io {
            op,
            path: path.into(),
            source,
        }
    }

    /// A [`CacheError::Manifest`] for `path`, at `line` when one line is at fault.
    pub fn manifest(path: impl Into<PathBuf>, line: Option<usize>, reason: &'static str) -> Self {
        Self::Manifest {
            path: path.into(),
            line,
            reason,
        }
    }
}

impl fmt::Display for CacheError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Io { op, path, source } => write!(f, "cache: {op} {}: {source}", path.display()),
            Self::BadTool(tool) => write!(f, "cache: bad tool name {tool:?}"),
            Self::EmptyItem => write!(f, "cache: empty item name"),
            Self::ItemTooLong(item) => write!(f, "cache: item name too long: {item:?}"),
            Self::BadHex(text) => write!(f, "cache: not a fingerprint: {text:?}"),
            Self::NonUtf8Path(path) => write!(f, "cache: path is not UTF-8: {}", path.display()),
            Self::NoRepo { start, why } => write!(f, "cache: no repo holds {}: {why}", start.display()),
            Self::Manifest { path, line, reason } => match line {
                Some(line) => write!(f, "cache: {}:{line}: {reason}", path.display()),
                None => write!(f, "cache: {}: {reason}", path.display()),
            },
        }
    }
}

impl std::error::Error for CacheError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Io { source, .. } => Some(source),
            _ => None,
        }
    }
}

/// An entry the cache found but would not use: a corrupt file is a miss, reported through this value, never used and
/// never silent.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct CacheWarning {
    /// The entry's file.
    pub path: PathBuf,
    /// Why it was not used.
    pub reason: CorruptReason,
}

/// Why an entry was corrupt.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CorruptReason {
    /// Shorter than its header.
    Truncated,
    /// The header doesn't start with [`crate::ENTRY_MAGIC`].
    BadMagic,
    /// The header's payload length isn't the payload's.
    BadLength,
    /// The payload's sha256 isn't the header's.
    BadDigest,
}

impl fmt::Display for CorruptReason {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(match self {
            Self::Truncated => "shorter than its header",
            Self::BadMagic => "bad magic",
            Self::BadLength => "payload length differs from its header",
            Self::BadDigest => "payload sha256 differs from its header",
        })
    }
}

impl fmt::Display for CacheWarning {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(
            f,
            "cache: corrupt entry {} ({}), not used",
            self.path.display(),
            self.reason
        )
    }
}
