//! `mhold land`: the machine's landing lock for one `tools/land.sh`, run as its coprocess. It joins the landing queue
//! (`common::machine_lock::LandingQueue`) with the landing's details (land.sh's pid, the checkout and the branch),
//! prints its position line each time the position changes, then [`LANDING_TAKEN`], and holds the lock until its
//! stdin ends: land.sh holds the other end of that pipe, so the lock lasts as long as land.sh does, whether it ends,
//! stops or is killed.

use std::ffi::OsString;
use std::io::{self, Read, Write};
use std::path::PathBuf;
use std::sync::mpsc;
use std::sync::{Arc, Mutex, PoisonError};
use std::thread;

use common::machine_lock::{LANDING_LOCK, LANDING_LOCK_ENV, LandingQueue, landing_holder};

/// Printed once this landing holds the lock; land.sh goes on when it reads it.
pub const LANDING_TAKEN: &str = "landing lock taken";
/// The exit code when stdin ended before the lock was taken (land.sh is gone, nobody reads it).
pub const PARENT_GONE_EXIT: i32 = 0;
/// The name of the thread that watches stdin.
const WATCHER_NAME: &str = "landing-stdin";

/// The landing queue's path: [`LANDING_LOCK_ENV`]'s, else [`LANDING_LOCK`].
pub fn queue_path(lookup: impl Fn(&str) -> Option<OsString>) -> PathBuf {
    lookup(LANDING_LOCK_ENV).map_or_else(|| PathBuf::from(LANDING_LOCK), PathBuf::from)
}

/// Writes one line to `out` and flushes it, so land.sh reads it at once.
fn line(out: &mut impl Write, text: &str) -> io::Result<()> {
    writeln!(out, "{text}")?;
    out.flush()
}

/// Waits for the landing lock at `path` for the landing of `branch` in `checkout` run by `pid`, printing its
/// positions and [`LANDING_TAKEN`] to `out`, then holds it until `stdin` ends. When `stdin` ends first, the process
/// exits at once with [`PARENT_GONE_EXIT`] (its ticket is freed by the OS and removed as dead by the next reader).
pub fn hold(
    path: PathBuf,
    pid: u32,
    checkout: &str,
    branch: &str,
    stdin: impl Read + Send + 'static,
    out: &mut impl Write,
) -> io::Result<()> {
    let holding = Arc::new(Mutex::new(false));
    let (ended, on_end) = mpsc::channel::<()>();
    let watched = Arc::clone(&holding);
    thread::Builder::new()
        .name(WATCHER_NAME.to_owned())
        .spawn(move || watch(stdin, &watched, &ended))?;
    let ticket = LandingQueue::new(path).join(&landing_holder(pid, checkout, branch))?;
    ticket.wait_turn(|position| line(out, &position.line()))?;
    *holding.lock().unwrap_or_else(PoisonError::into_inner) = true;
    line(out, LANDING_TAKEN)?;
    // An error means the watcher is gone, which it only is once stdin ended.
    let _ = on_end.recv();
    drop(ticket);
    Ok(())
}

/// Reads `stdin` to its end, then exits the process when the lock isn't held yet, else tells the holder.
fn watch(mut stdin: impl Read, holding: &Mutex<bool>, ended: &mpsc::Sender<()>) {
    let _ = io::copy(&mut stdin, &mut io::sink());
    let held = holding.lock().unwrap_or_else(PoisonError::into_inner);
    if !*held {
        std::process::exit(PARENT_GONE_EXIT);
    }
    drop(held);
    let _ = ended.send(());
}
