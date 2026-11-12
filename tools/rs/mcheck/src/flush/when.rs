//! `--when-due`, the self-flush a call starts when the server is down, so every event reaches the branch within the
//! flush interval even with no later call. It flushes at once when a flush is due and the flush lock is free.
//! Otherwise it takes the pending lock without waiting (a second waiter exits at once), sleeps until the last
//! flush's stamp is an interval old, takes the flush lock (waiting), lets go of the pending lock (so an event written
//! from here on starts a waiter of its own), and flushes unless a flush started after this waiter did: that flush
//! already copied the events this waiter was started for. It reads the time and sleeps through a [`Clock`]: the
//! binary passes [`SystemClock`], and a test passes one it drives, so no test races the interval.

use std::thread;
use std::time::Duration;

use super::{FlushError, FlushPaths, Flushed, due, lock, run};

/// The time `--when-due` reads and the sleep it waits with.
pub trait Clock {
    /// Now, in unix milliseconds.
    fn now_ms(&self) -> u64;
    /// Waits `duration`.
    fn sleep(&self, duration: Duration);
}

/// The system's clock and sleep.
#[derive(Clone, Copy, Debug, Default)]
pub struct SystemClock;

impl Clock for SystemClock {
    fn now_ms(&self) -> u64 {
        due::now_ms()
    }

    fn sleep(&self, duration: Duration) {
        thread::sleep(duration);
    }
}

/// How long to wait at `now` for the stamp `last` to be `interval` old: the rest of the interval, or a whole one
/// without a stamp (a first flush is running) or with one in the future (the clock went back).
pub fn wait_ms(last: Option<u64>, now: u64, interval: u64) -> u64 {
    match last {
        Some(last) if last <= now => (last + interval).saturating_sub(now),
        _ => interval,
    }
}

/// Runs `--when-due` started at `started` (unix milliseconds) with the flush interval `interval` on `clock`.
pub fn when_due(
    paths: &FlushPaths,
    started: u64,
    interval: Duration,
    clock: &impl Clock,
) -> Result<Flushed, FlushError> {
    {
        let flush_lock = lock::open(&paths.lock)?;
        if lock::try_take(&flush_lock)? && due::is_due(due::read_stamp(&paths.stamp), started, interval) {
            return run::run(paths, started);
        }
    }
    let pending = lock::open(&paths.pending)?;
    if !lock::try_take(&pending)? {
        return Ok(Flushed::Skipped);
    }
    let wait = wait_ms(due::read_stamp(&paths.stamp), clock.now_ms(), due::millis(interval));
    clock.sleep(Duration::from_millis(wait));
    let flush_lock = lock::open(&paths.lock)?;
    lock::take(&flush_lock)?;
    drop(pending);
    if due::read_stamp(&paths.stamp).is_some_and(|last| last > started) {
        return Ok(Flushed::Skipped);
    }
    run::run(paths, clock.now_ms())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_wait_ends_an_interval_after_the_stamp() {
        assert_eq!(wait_ms(Some(1_000), 1_400, 1_500), 1_100);
        assert_eq!(wait_ms(Some(1_000), 3_000, 1_500), 0);
        assert_eq!(wait_ms(None, 3_000, 1_500), 1_500);
        assert_eq!(wait_ms(Some(9_000), 3_000, 1_500), 1_500);
    }
}
