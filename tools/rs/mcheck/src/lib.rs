//! `mcheck`, the check-in tool of brief 63 (`docs/prompts/63-status-dashboard.md`). Each call appends one JSON line
//! to its writer's journal `<root>/status/journal/<writer>.jsonl` under an exclusive flock (one `write`, then fsync),
//! then tries one `POST /notify` to the dashboard server with a 200 ms total budget and ignores every failure, so a
//! call never blocks or fails on the server. The journal line and the notify are the interface the server
//! (`tools/dash/server.py`) reads.
//!
//! - [`call`]: one event call, from the root and the writer to the written line;
//! - [`checkin`]: the delivery after the journal (notify, then the self-flush), and check-ins from inside another
//!   tool (run_suites, mjob) with the parent-task scheme;
//! - [`cli`]: the command line, parsed into a [`cli::Command`];
//! - [`names`]: what a writer, a task, a text and the other values may hold;
//! - [`root`]: the shared root (the main checkout) and the caller's branch;
//! - [`discover`]: the repository read from its files, without starting git;
//! - [`event`]: one event's JSON line, keys in the contract's order;
//! - [`json`]: JSON string escaping and the small reads of a line's fields;
//! - [`journal`]: the locked append with its per-writer sequence number, and the task's start owner;
//! - [`notify`]: the dashboard notify;
//! - [`error`]: the typed error and its exit code;
//! - [`flush`]: `mcheck flush`, the journals to the `progress` branch (brief 63 items 7 and 8), and the detached
//!   self-flush a call starts when the server is down.

pub mod call;
pub mod checkin;
pub mod cli;
pub mod discover;
pub mod error;
pub mod event;
pub mod flush;
pub mod journal;
pub mod json;
pub mod names;
pub mod notify;
pub mod root;
