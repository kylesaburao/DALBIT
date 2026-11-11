//! Shared pieces of the Moonlight tools (brief 62, `tools/rs/README.md`):
//! - [`machine_lock`]: the machine-wide pool of heavy-process slots, a port of `studio/gates/machine_lock.py` that
//!   shares one pool with the Python tools;
//! - [`runlog`]: a run's log, which ends on its `DONE exit <code>` line;
//! - [`status`]: the one-line `<log>.status` file beside a run's log;
//! - [`jobs`]: the machine-wide jobs folder that `mjob` writes and `mstatus` reads;
//! - [`deadline`]: a wait's deadline, in the text form `mwait` takes and [`runlog::wait_command`] prints;
//! - [`process`]: whether a process is alive (`kill -0`).

pub mod deadline;
pub mod jobs;
pub mod machine_lock;
pub mod process;
pub mod runlog;
pub mod status;
mod template;
