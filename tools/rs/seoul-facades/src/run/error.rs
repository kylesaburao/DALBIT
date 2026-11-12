//! [`RunError`]: what the run, the checks, the pages and the binary can fail on, each wrapping the error of the crate that failed.

use std::fmt;
use std::path::PathBuf;

use crate::FacadeError;

/// What went wrong in the run (stage 1, stage 2, the cache), the pages, the facts or the diff.
#[derive(Debug)]
pub enum RunError {
    /// The study's port, the lowering or a game package.
    Facade(FacadeError),
    /// The row writer, page assembly or the page decoder.
    Seoul(seoul_core::SeoulError),
    /// The towers' placed forms.
    Towers(seoul_towers::TowersError),
    /// A Kit value read by path.
    Kit(kit::KitError),
    /// A `context_plan` value.
    Datum(datum::DatumError),
    /// The shared cache.
    Cache(cache::CacheError),
    /// A cache entry's payload codec.
    Codec(graph::CodecError),
    /// A page's text.
    Luau(luaupage::Error),
    /// The diff report.
    Diff(plandiff::PlanDiffError),
    /// The facts' JSON.
    Json(serde_json::Error),
    /// The Towers checks' keep-outs and checks.
    Keep(crate::keep::KeepError),
    /// The checks' tier table and report.
    Check(::checks::Error),
    /// The rig envelopes (`seoul-production`).
    Production(seoul_production::ProductionError),
    /// The interface band (G2).
    Interface(crate::ground::interface::InterfaceError),
    /// A file the run reads or writes.
    Io {
        /// The file or folder.
        path: PathBuf,
        /// What failed.
        source: std::io::Error,
    },
    /// A git command (the repo's root, a ref's pages for `--diff`).
    Git(String),
    /// A value the run needs that its source doesn't hold as the run reads it.
    Value(String),
}

/// The run's result.
pub type Result<T> = std::result::Result<T, RunError>;

impl RunError {
    /// An I/O error on `path`.
    pub fn io(path: impl Into<PathBuf>, source: std::io::Error) -> Self {
        Self::Io {
            path: path.into(),
            source,
        }
    }
}

impl fmt::Display for RunError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Facade(e) => write!(f, "{e}"),
            Self::Seoul(e) => write!(f, "rows: {e}"),
            Self::Towers(e) => write!(f, "the towers' forms: {e}"),
            Self::Kit(e) => write!(f, "Kit: {e}"),
            Self::Datum(e) => write!(f, "context_plan: {e}"),
            Self::Cache(e) => write!(f, "the cache: {e}"),
            Self::Codec(e) => write!(f, "a cache entry: {e}"),
            Self::Luau(e) => write!(f, "a page: {e}"),
            Self::Diff(e) => write!(f, "the diff: {e}"),
            Self::Json(e) => write!(f, "the facts: {e}"),
            Self::Keep(e) => write!(f, "the checks: {e}"),
            Self::Check(e) => write!(f, "the check report: {e}"),
            Self::Production(e) => write!(f, "the rig envelopes: {e}"),
            Self::Interface(e) => write!(f, "the interface band: {e}"),
            Self::Io { path, source } => write!(f, "{}: {source}", path.display()),
            Self::Git(e) => write!(f, "git: {e}"),
            Self::Value(e) => write!(f, "{e}"),
        }
    }
}

impl std::error::Error for RunError {
    fn source(&self) -> Option<&(dyn std::error::Error + 'static)> {
        match self {
            Self::Facade(e) => Some(e),
            Self::Seoul(e) => Some(e),
            Self::Towers(e) => Some(e),
            Self::Kit(e) => Some(e),
            Self::Datum(e) => Some(e),
            Self::Cache(e) => Some(e),
            Self::Codec(e) => Some(e),
            Self::Luau(e) => Some(e),
            Self::Diff(e) => Some(e),
            Self::Json(e) => Some(e),
            Self::Keep(e) => Some(e),
            Self::Check(e) => Some(e),
            Self::Production(e) => Some(e),
            Self::Interface(e) => Some(e),
            Self::Io { source, .. } => Some(source),
            Self::Git(_) | Self::Value(_) => None,
        }
    }
}

/// `From` for each wrapped error.
macro_rules! wraps {
    ($($variant:ident($ty:ty)),+ $(,)?) => {
        $(impl From<$ty> for RunError {
            fn from(e: $ty) -> Self {
                Self::$variant(e)
            }
        })+
    };
}

wraps!(
    Facade(FacadeError),
    Seoul(seoul_core::SeoulError),
    Towers(seoul_towers::TowersError),
    Kit(kit::KitError),
    Datum(datum::DatumError),
    Cache(cache::CacheError),
    Codec(graph::CodecError),
    Luau(luaupage::Error),
    Diff(plandiff::PlanDiffError),
    Json(serde_json::Error),
    Keep(crate::keep::KeepError),
    Check(::checks::Error),
    Production(seoul_production::ProductionError),
    Interface(crate::ground::interface::InterfaceError),
);

impl From<crate::lower::LowerError> for RunError {
    fn from(e: crate::lower::LowerError) -> Self {
        Self::Facade(e.into())
    }
}

impl From<crate::game::elements::ElementError> for RunError {
    fn from(e: crate::game::elements::ElementError) -> Self {
        Self::Facade(e.into())
    }
}
