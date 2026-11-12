//! `mjob`, a deterministic local job runner (brief 62 item 2, tools/rs/README.md "mjob"): runs a named check against
//! a sha in a worktree of its own on the machine pool, with a log that ends on its DONE line, a status file and a
//! grouped report, all in the job's folder under `common::jobs::JOBS_ROOT`.
//!
//! - [`checks`]: the named checks;
//! - [`runner`]: a run's setup and steps;
//! - [`report`]: the grouped report;
//! - [`stop`]: SIGTERM and SIGINT as a flag, and the end of the check's process group;
//! - [`workers`]: a slot count read from a source constant;
//! - [`git`]: the git calls;
//! - [`cli`]: the command line;
//! - [`wait`]: `mwait`, the crate's second binary, the one wait on a run (it reads mjob's job folders and groups
//!   FAIL lines as the report does, so it lives here);
//! - [`targets`]: `mtargets`, the crate's third binary, the cap on the machine's cargo targets (it lives here so the
//!   workspace's `Cargo.lock`, which every crate's code hash reads, gains no package).

pub mod checks;
pub mod cli;
pub mod git;
pub mod report;
pub mod runner;
pub mod stop;
pub mod targets;
pub mod wait;
pub mod workers;
