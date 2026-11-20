//! The generator's side-by-side work (the track compiles and the format batches), bounded by the machine's slot pool
//! (`tools/rs/bin/mhold`, `common::machine_lock`): every job holds one slot while it runs, taken from the pool every
//! checkout's heavy runs share, so the generator waits for a slot as the suites do and never runs more jobs than the pool
//! has slots. A job holds a slot and waits for no other (the pool's rule for one-slot takers). The pool is
//! `MOONLIGHT_POOL_FILE`'s, else the machine's. A run under an ancestor's slots (`mhold slots`: `MOONLIGHT_LOCK_HELD`,
//! `MOONLIGHT_LOCK_SLOTS`) takes none of its own, as mhold's nested holders do, and runs at most as many jobs at once as
//! the ancestor holds ([`common::machine_lock::held_slots`]): a taker that held slots and waited for more could wait on
//! its ancestors' peers for ever.
//!
//! The pool's own `waiting for lock` and `lock taken` lines go to stdout, as run_suites' do; they come only when no slot
//! is free.
//!
//! [`Workers::each`] runs the jobs on at most [`Workers::count`] threads, the jobs started in the given order, and hands
//! each result to the calling thread as it finishes; [`Workers::run`] returns them in job order.

use std::ffi::OsString;
use std::path::PathBuf;
use std::sync::atomic::{AtomicBool, AtomicUsize, Ordering};
use std::sync::mpsc;
use std::thread;

use common::machine_lock::{FULL_RUN_LOCK, POOL_FILE_ENV, Pool, held_slots};

use crate::error::{self, Result};

/// Where the workers' slots come from.
#[derive(Debug)]
enum Slots {
    /// The machine's pool: each job takes one slot.
    Pool(Pool),
    /// An ancestor holds this many slots for the run: no job takes one.
    Held(usize),
}

/// The workers: one thread per slot, at most.
#[derive(Debug)]
pub struct Workers {
    slots: Slots,
}

impl Workers {
    /// The machine's pool (or the environment's file), through `env` (`|name| std::env::var_os(name)`).
    pub fn machine(env: impl Fn(&str) -> Option<OsString>) -> Result<Self> {
        let held = held_slots(&env);
        if held > 0 {
            return Ok(Self::held(held));
        }
        let path: PathBuf = env(POOL_FILE_ENV).map_or_else(|| PathBuf::from(FULL_RUN_LOCK), PathBuf::from);
        let pool = Pool::new(path, None, 0).map_err(|e| error::os(&e, None))?;
        Ok(Self::on(pool))
    }

    /// Workers on `pool`.
    #[must_use]
    pub fn on(pool: Pool) -> Self {
        Self {
            slots: Slots::Pool(pool),
        }
    }

    /// Workers under an ancestor's `slots`.
    #[must_use]
    pub fn held(slots: usize) -> Self {
        Self {
            slots: Slots::Held(slots),
        }
    }

    /// The most jobs that run at once: the pool's slots, or the ancestor's.
    #[must_use]
    pub fn count(&self) -> usize {
        match &self.slots {
            Slots::Pool(pool) => pool.size().max(1),
            Slots::Held(slots) => (*slots).max(1),
        }
    }

    /// Runs `work(job)` for each job in `order` (a list of job numbers), each under a slot, and calls `done(job, result)`
    /// on this thread as each finishes. When `done` returns false no further job starts (those running finish).
    pub fn each<T: Send>(
        &self,
        order: &[usize],
        work: impl Fn(usize) -> Result<T> + Sync,
        mut done: impl FnMut(usize, Result<T>) -> bool,
    ) {
        let next = AtomicUsize::new(0);
        let stop = AtomicBool::new(false);
        let threads = self.count().min(order.len());
        let (tx, rx) = mpsc::channel::<(usize, Result<T>)>();
        thread::scope(|scope| {
            for _ in 0..threads {
                let tx = tx.clone();
                let (next, stop, work) = (&next, &stop, &work);
                scope.spawn(move || {
                    while !stop.load(Ordering::Relaxed) {
                        let Some(&job) = order.get(next.fetch_add(1, Ordering::Relaxed)) else {
                            break;
                        };
                        let result = match &self.slots {
                            Slots::Pool(pool) => match pool.slot() {
                                Ok(_slot) => work(job),
                                Err(e) => Err(error::os(&e, None)),
                            },
                            Slots::Held(_) => work(job),
                        };
                        if tx.send((job, result)).is_err() {
                            break;
                        }
                    }
                });
            }
            drop(tx);
            for (job, result) in rx {
                if !done(job, result) {
                    stop.store(true, Ordering::Relaxed);
                }
            }
        });
    }

    /// The results of `work(0..count)`, in job order; the first failure (by job number) is the result.
    pub fn run<T: Send>(&self, count: usize, work: impl Fn(usize) -> Result<T> + Sync) -> Vec<Result<T>> {
        let order: Vec<usize> = (0..count).collect();
        let mut results: Vec<Option<Result<T>>> = (0..count).map(|_| None).collect();
        self.each(&order, work, |job, result| {
            results[job] = Some(result);
            true
        });
        results
            .into_iter()
            .map(|r| r.unwrap_or_else(|| error::value("a job did not run")))
            .collect()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use std::sync::atomic::AtomicUsize;

    /// A pool of `size` slots in a file of its own, so no test touches the machine's.
    fn workers(name: &str, size: usize) -> Workers {
        let dir = std::env::temp_dir().join(format!("numerics-jobs-{}", std::process::id()));
        std::fs::create_dir_all(&dir).unwrap_or_else(|e| panic!("{e}"));
        let path = dir.join(name);
        std::fs::write(&path, "").unwrap_or_else(|e| panic!("{e}"));
        Workers::on(Pool::new(path, Some(size), 0).unwrap_or_else(|e| panic!("{e}")))
    }

    #[test]
    fn no_more_jobs_run_at_once_than_the_pool_has_slots() {
        let workers = workers("bound.lock", 2);
        let (running, most) = (AtomicUsize::new(0), AtomicUsize::new(0));
        let results = workers.run(8, |job| {
            let now = running.fetch_add(1, Ordering::SeqCst) + 1;
            most.fetch_max(now, Ordering::SeqCst);
            thread::sleep(std::time::Duration::from_millis(20));
            running.fetch_sub(1, Ordering::SeqCst);
            Ok(job * 10)
        });
        assert!(most.load(Ordering::SeqCst) <= 2);
        assert_eq!(
            results.into_iter().map(|r| r.unwrap_or(0)).collect::<Vec<_>>(),
            [0, 10, 20, 30, 40, 50, 60, 70]
        );
    }

    /// A run under an ancestor's slots takes none from the pool and runs at most the ancestor's count at once.
    #[test]
    fn a_run_under_an_ancestors_slots_runs_at_most_that_many() {
        let env = |name: &str| match name {
            "MOONLIGHT_LOCK_HELD" => Some(OsString::from("42")),
            "MOONLIGHT_LOCK_SLOTS" => Some(OsString::from("3")),
            _ => None,
        };
        let workers = Workers::machine(env).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(workers.count(), 3);
        let (running, most) = (AtomicUsize::new(0), AtomicUsize::new(0));
        let results = workers.run(9, |job| {
            let now = running.fetch_add(1, Ordering::SeqCst) + 1;
            most.fetch_max(now, Ordering::SeqCst);
            thread::sleep(std::time::Duration::from_millis(20));
            running.fetch_sub(1, Ordering::SeqCst);
            Ok(job)
        });
        assert!(results.iter().all(Result::is_ok));
        assert!(most.load(Ordering::SeqCst) <= 3);
    }

    #[test]
    fn a_stop_ends_the_jobs_not_yet_started() {
        let workers = workers("stop.lock", 1);
        let started = AtomicUsize::new(0);
        let mut seen = Vec::new();
        workers.each(
            &[0, 1, 2, 3, 4],
            |job| {
                started.fetch_add(1, Ordering::SeqCst);
                Ok(job)
            },
            |job, _| {
                seen.push(job);
                false
            },
        );
        assert_eq!(seen.first(), Some(&0));
        assert_eq!(started.load(Ordering::SeqCst), seen.len());
    }
}
