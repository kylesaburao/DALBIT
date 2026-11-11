//! What a run is doing when a wait's deadline passes, from its log's lock lines and its status file: queued for a
//! lock (the machine pool, the full-suite lock or the multi-slot lock), or running (at a stage and step when the
//! status file says).

use std::fmt;

use common::machine_lock::Lock;
use common::status::Status;

use crate::runner::STAGE_SLOTS;

/// The state of a run queued for a slot of the machine pool.
pub const STATE_QUEUED_MACHINE: &str = "queued for the machine lock";
/// Queued for the one full-suite lock.
pub const STATE_QUEUED_FULL_SUITE: &str = "queued for the full-suite lock";
/// Queued for the multi-slot lock.
pub const STATE_QUEUED_MULTI: &str = "queued for the multi-slot lock";
/// The state of a run that is going.
pub const STATE_RUNNING: &str = "running";
/// Between [`STATE_RUNNING`] and the stage, as `running: stage run, step 3 of 5`.
const STAGE_INTRO: &str = ": stage ";
/// Before the step.
const STEP_INTRO: &str = ", step ";
/// Between the step and the step count.
const STEP_OF: &str = " of ";

/// A run's state at a deadline.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum RunState {
    /// Waiting for a lock.
    Queued(Lock),
    /// Going; with its stage, step and step count when its status file says.
    Running(Option<(String, u32, u32)>),
}

/// The state of a run queued for `queued` by its log's lock lines ([`super::tail::LogTail::queued`]), whose status
/// file reads `status` when it has one:
/// - queued for the machine pool or the full-suite lock while its log says so;
/// - queued for the multi-slot lock while its log says so, until its status moves past mjob's slots stage (a
///   multi-slot taker whose slots were free prints no taken line);
/// - else queued for the machine pool while its status is at mjob's slots stage;
/// - else running.
pub fn run_state(queued: Option<Lock>, status: Option<&Status>) -> RunState {
    let at_slots = status.map(|status| status.stage == STAGE_SLOTS);
    match queued {
        Some(Lock::Multi) if at_slots == Some(false) => running(status),
        Some(lock) => RunState::Queued(lock),
        None if at_slots == Some(true) => RunState::Queued(Lock::Machine),
        None => running(status),
    }
}

fn running(status: Option<&Status>) -> RunState {
    RunState::Running(status.map(|status| (status.stage.clone(), status.step, status.steps)))
}

impl fmt::Display for RunState {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Queued(Lock::Machine) => f.write_str(STATE_QUEUED_MACHINE),
            Self::Queued(Lock::FullSuite) => f.write_str(STATE_QUEUED_FULL_SUITE),
            Self::Queued(Lock::Multi) => f.write_str(STATE_QUEUED_MULTI),
            Self::Running(None) => f.write_str(STATE_RUNNING),
            Self::Running(Some((stage, step, steps))) => {
                write!(
                    f,
                    "{STATE_RUNNING}{STAGE_INTRO}{stage}{STEP_INTRO}{step}{STEP_OF}{steps}"
                )
            }
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn status(stage: &str) -> Status {
        Status {
            pid: 1,
            stage: stage.to_owned(),
            step: 3,
            steps: 5,
            started: 0,
            elapsed: 0,
            sources_loaded: false,
            done: None,
        }
    }

    #[test]
    fn queued_by_the_log() {
        for lock in [Lock::Machine, Lock::FullSuite] {
            assert_eq!(run_state(Some(lock), None), RunState::Queued(lock));
            assert_eq!(run_state(Some(lock), Some(&status("run"))), RunState::Queued(lock));
        }
        assert_eq!(run_state(Some(Lock::Multi), None), RunState::Queued(Lock::Multi));
        assert_eq!(
            run_state(Some(Lock::Multi), Some(&status(STAGE_SLOTS))),
            RunState::Queued(Lock::Multi)
        );
    }

    #[test]
    fn a_multi_slot_wait_ends_at_the_next_stage() {
        assert_eq!(
            run_state(Some(Lock::Multi), Some(&status("run"))).to_string(),
            "running: stage run, step 3 of 5"
        );
    }

    #[test]
    fn queued_by_the_slots_stage() {
        assert_eq!(
            run_state(None, Some(&status(STAGE_SLOTS))),
            RunState::Queued(Lock::Machine)
        );
    }

    #[test]
    fn names_the_lock() {
        assert_eq!(
            RunState::Queued(Lock::Machine).to_string(),
            "queued for the machine lock"
        );
        assert_eq!(
            RunState::Queued(Lock::FullSuite).to_string(),
            "queued for the full-suite lock"
        );
        assert_eq!(
            RunState::Queued(Lock::Multi).to_string(),
            "queued for the multi-slot lock"
        );
    }

    #[test]
    fn running_with_and_without_a_status() {
        assert_eq!(run_state(None, None).to_string(), "running");
        assert_eq!(
            run_state(None, Some(&status("run"))).to_string(),
            "running: stage run, step 3 of 5"
        );
    }
}
