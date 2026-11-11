//! `mjob`, a deterministic local job runner (brief 62 item 2, tools/rs/README.md "mjob"): runs a named check against
//! a sha in a worktree of its own on the machine pool, with a log that ends on its DONE line, a status file and a
//! grouped report, all in the job's folder under `common::jobs::JOBS_ROOT`.
//!
//! - [`checks`]: the named checks;
//! - [`runner`]: a run's setup and steps;
//! - [`report`]: the grouped report;
//! - [`workers`]: a slot count read from a source constant;
//! - [`git`]: the git calls;
//! - [`cli`]: the command line.

pub mod checks;
pub mod cli;
pub mod git;
pub mod report;
pub mod runner;
pub mod workers;
