//! One event call: finds the root and the writer, then appends the event's line to the writer's journal.

use std::ffi::OsString;
use std::path::PathBuf;

use crate::cli::{Caller, Kind, Request};
use crate::error::McheckError;
use crate::{event, journal, names, root};

/// The environment variable naming the writer when `--writer` isn't given.
pub const WRITER_ENV: &str = "MCHECK_WRITER";
/// The writer of a call that names none and whose task has no start owner found.
pub const ANON_WRITER: &str = "anon";

/// The environment a call reads.
#[derive(Clone, Debug, Default)]
pub struct Env {
    /// [`root::ROOT_ENV`].
    pub root: Option<OsString>,
    /// [`WRITER_ENV`].
    pub writer: Option<String>,
}

impl Env {
    /// The process's environment.
    pub fn from_process() -> Self {
        Self {
            root: std::env::var_os(root::ROOT_ENV),
            writer: std::env::var(WRITER_ENV).ok(),
        }
    }
}

/// A written event.
#[derive(Clone, Debug)]
pub struct Written {
    /// The root it was written under.
    pub root: PathBuf,
    /// Its journal.
    pub journal: PathBuf,
    /// Its line, with the newline.
    pub line: String,
}

/// The writer: `--writer`, else [`WRITER_ENV`], else a start's `--owner` or the owner of the task's latest start,
/// else [`ANON_WRITER`].
fn writer(request: &Request, env: &Env, root: &std::path::Path) -> Result<String, McheckError> {
    if let Some(writer) = &request.writer {
        return Ok(writer.clone());
    }
    if let Some(writer) = env.writer.as_deref().filter(|writer| !writer.is_empty()) {
        return names::writer(writer, WRITER_ENV);
    }
    if let Kind::Start(start) = &request.kind {
        return names::writer(&start.owner, "--owner (the writer when no --writer is given)");
    }
    let owner = request
        .task
        .as_deref()
        .and_then(|task| journal::start_owner(root, task));
    Ok(owner.unwrap_or_else(|| ANON_WRITER.to_owned()))
}

/// Writes `request`'s event from `caller` with `env`.
pub fn write(mut request: Request, caller: &Caller, env: &Env) -> Result<Written, McheckError> {
    let root = root::locate(&caller.cwd, env.root.clone())?;
    if let Kind::Start(start) = &mut request.kind {
        start.branch = root::branch(&caller.cwd);
    }
    let writer = writer(&request, env, &root)?;
    let journal = journal::path(&root, &writer);
    let task = request.task.as_deref();
    let line = journal::append(&journal, |seq| {
        event::render(&writer, seq, &event::now(), task, &request.kind)
    })
    .map_err(|source| McheckError::Journal {
        path: journal.clone(),
        source,
    })?;
    Ok(Written { root, journal, line })
}
