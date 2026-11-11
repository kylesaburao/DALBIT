//! A worker thread: holds one machine-pool slot for its life, runs the jobs it takes from the shared queue, and
//! answers each with one [`Reply`].

use std::any::Any;
use std::io;
use std::panic::{AssertUnwindSafe, catch_unwind};
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{Receiver, Sender};
use std::sync::{Arc, Mutex};
use std::time::Instant;

use common::machine_lock::{Pool, Slot};

use super::state::{Job, Reply};
use crate::node::BuildError;

/// The message of a panic whose payload isn't text.
const OPAQUE_PANIC: &str = "a panic without a message";

/// Runs jobs until the queue closes (or its lock or the reply channel breaks), then releases `slot`. A failed build
/// sets `stop`; a job taken once `stop` is set is answered [`Reply::Skipped`] without running.
pub(crate) fn work(
    pool: &Pool,
    slot: Slot,
    jobs: &Mutex<Receiver<Job>>,
    replies: Sender<Reply>,
    stop: &AtomicBool,
) -> io::Result<()> {
    loop {
        let job = match jobs.lock() {
            Ok(queue) => queue.recv(),
            Err(_) => break,
        };
        let Ok(job) = job else { break };
        let reply = if stop.load(Ordering::SeqCst) {
            Reply::Skipped
        } else {
            run(job)
        };
        if matches!(reply, Reply::Ran { result: Err(_), .. }) {
            // Set here, before the reply, so no worker starts a queued job after a failure.
            stop.store(true, Ordering::SeqCst);
        }
        if replies.send(reply).is_err() {
            break;
        }
    }
    pool.release(slot)
}

/// Runs one job's build, a panic becoming [`BuildError::Panicked`].
fn run(job: Job) -> Reply {
    let start = Instant::now();
    let result = catch_unwind(AssertUnwindSafe(|| (job.build)(&job.inputs)))
        .unwrap_or_else(|payload| Err(BuildError::Panicked(panic_message(payload.as_ref()))));
    Reply::Ran {
        id: job.id,
        fingerprint: job.fingerprint,
        result,
        time: start.elapsed(),
    }
}

/// A panic payload's text.
fn panic_message(payload: &(dyn Any + Send)) -> String {
    if let Some(text) = payload.downcast_ref::<&str>() {
        return (*text).to_owned();
    }
    payload
        .downcast_ref::<String>()
        .cloned()
        .unwrap_or_else(|| OPAQUE_PANIC.to_owned())
}

/// The queue workers share.
pub(crate) type Queue = Arc<Mutex<Receiver<Job>>>;
