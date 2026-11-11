//! [`Executor`]: evaluates a selection in dependency order. The coordinator (the calling thread) computes each ready
//! node's fingerprint and reads the cache; misses go to worker threads, each holding one machine-pool slot. The
//! workers' slots are taken together in one `Pool::take_many` call (common's multi-slot rule), and only when the
//! first miss needs a build, so a fully cached run never touches the pool.
//!
//! Results are keyed by id, so 1 or N workers give byte-identical reports and manifests. A failed build stops new
//! nodes from starting (queued ones are skipped), lets running ones finish, and the run returns every build error in
//! id order.

mod state;
mod worker;

use std::io;
use std::sync::atomic::{AtomicBool, Ordering};
use std::sync::mpsc::{self, Receiver, Sender};
use std::sync::{Arc, Mutex};
use std::thread::{self, Scope, ScopedJoinHandle};

use cache::Cache;
use common::machine_lock::Pool;

use crate::error::GraphError;
use crate::graph::{Graph, Selection};
use crate::report::{RunReport, RunWarning};
use state::{Job, Reply, State};
use worker::{Queue, work};

/// Runs graphs on a machine pool, with or without a cache.
#[derive(Debug, Clone, Copy)]
pub struct Executor<'a> {
    pool: &'a Pool,
    cache: Option<&'a Cache>,
    workers: usize,
}

impl<'a> Executor<'a> {
    /// An executor of `workers` threads on `pool`, reading and writing `cache` (`None`: a cold run that reads and
    /// writes nothing). More workers than the pool's size run as the pool's size, with a warning.
    pub fn new(pool: &'a Pool, cache: Option<&'a Cache>, workers: usize) -> Self {
        Self { pool, cache, workers }
    }

    /// Evaluates the selection and every node it reads: validates the graph first, then builds or reads each node
    /// once, in dependency order.
    pub fn run(&self, graph: &Graph, selection: &Selection) -> Result<RunReport, GraphError> {
        graph.validate()?;
        if let Some(root) = selection.roots().iter().find(|root| graph.node(root).is_none()) {
            return Err(GraphError::UnknownElement(root.clone()));
        }
        let size = self.workers.min(self.pool.size());
        if size == 0 {
            return Err(GraphError::NoWorkers {
                asked: self.workers,
                pool: self.pool.size(),
            });
        }
        let mut warnings = Vec::new();
        if size < self.workers {
            warnings.push(RunWarning::WorkersClamped {
                asked: self.workers,
                used: size,
            });
        }
        let eval = graph.closure(selection);
        let mut state = State::new(graph, self.cache, &eval);
        let stop = AtomicBool::new(false);
        let crew = thread::scope(|scope| drive(scope, self.pool, &stop, &mut state, size));
        state.into_report(warnings, crew)
    }
}

/// The worker threads, started on the first miss.
struct Crew<'scope> {
    jobs: Sender<Job>,
    queue: Queue,
    replies: Receiver<Reply>,
    /// Kept until the workers start, then dropped so the reply channel closes when every worker has gone.
    reply_sender: Option<Sender<Reply>>,
    handles: Vec<ScopedJoinHandle<'scope, io::Result<()>>>,
}

/// The coordinator's loop; returns how many workers ran.
fn drive<'scope, 'env>(
    scope: &'scope Scope<'scope, 'env>,
    pool: &'env Pool,
    stop: &'env AtomicBool,
    state: &mut State<'_>,
    size: usize,
) -> usize {
    let (jobs, receiver) = mpsc::channel();
    let (reply_sender, replies) = mpsc::channel();
    let mut crew = Crew {
        jobs,
        queue: Arc::new(Mutex::new(receiver)),
        replies,
        reply_sender: Some(reply_sender),
        handles: Vec::new(),
    };
    let mut in_flight = 0usize;
    loop {
        while !state.stopping() {
            let Some(id) = state.next_ready() else { break };
            let job = match state.evaluate(&id) {
                Ok(Some(job)) => job,
                Ok(None) => continue,
                Err(error) => {
                    state.fail(error);
                    break;
                }
            };
            if let Err(error) = crew.start(scope, pool, stop, size) {
                state.fail(error);
                break;
            }
            if crew.jobs.send(job).is_err() {
                state.fail(GraphError::WorkersLost);
                break;
            }
            in_flight += 1;
        }
        if state.stopping() {
            stop.store(true, Ordering::SeqCst);
        }
        if in_flight == 0 {
            break;
        }
        match crew.replies.recv() {
            Ok(reply) => {
                in_flight -= 1;
                state.receive(reply);
            }
            Err(_) => {
                state.fail(GraphError::WorkersLost);
                break;
            }
        }
    }
    crew.finish(state)
}

impl<'scope> Crew<'scope> {
    /// Starts the workers once: takes `size` slots in one call and gives each worker one.
    fn start<'env>(
        &mut self,
        scope: &'scope Scope<'scope, 'env>,
        pool: &'env Pool,
        stop: &'env AtomicBool,
        size: usize,
    ) -> Result<(), GraphError> {
        let Some(reply_sender) = self.reply_sender.take() else {
            return Ok(());
        };
        let slots = pool.take_many(size).map_err(GraphError::Pool)?;
        for slot in slots {
            let queue = Arc::clone(&self.queue);
            let replies = reply_sender.clone();
            self.handles
                .push(scope.spawn(move || work(pool, slot, &queue, replies, stop)));
        }
        Ok(())
    }

    /// Closes the queue, joins every worker (each releases its slot) and returns how many ran. A release that failed
    /// or a worker that panicked is recorded as the run's error.
    fn finish(self, state: &mut State<'_>) -> usize {
        drop(self.jobs);
        let count = self.handles.len();
        for handle in self.handles {
            match handle.join() {
                Ok(Ok(())) => {}
                Ok(Err(error)) => state.fail(GraphError::Pool(error)),
                Err(_) => state.fail(GraphError::WorkersLost),
            }
        }
        count
    }
}
