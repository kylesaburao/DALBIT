//! The landing queue (`machine_lock::LandingQueue`) in one process: each ticket is its own open, so its flock is
//! independent of the others', as another landing's would be. Every queue lives under the target's temp dir. Each wait
//! is on a channel fed by the waiting thread (its position lines and its turn), never on the clock, with
//! [`HANG_GUARD`] only as a hang guard.
//!
//! - `the_first_holds_and_the_next_waits_its_turn`: catches a second landing that runs beside the first, or one that
//!   never wakes when the holder leaves; its position names the holder.
//! - `a_waiter_moves_up_when_one_ahead_leaves`: catches a position that is only read once, or a waiter that wakes only
//!   for the holder; and a third that jumps the queue when the holder leaves.
//! - `a_dead_ticket_is_skipped_and_removed`: catches a ticket left by a killed landing (no flock) that holds up the
//!   queue forever.
//! - `numbers_keep_rising`: catches a counter that reuses a number while an older ticket lives, which would put a new
//!   landing ahead of it.
//!
//! Run: cargo test -p common --test landing
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::path::PathBuf;
use std::sync::mpsc::{self, Receiver};
use std::thread::{self, JoinHandle};

use common::machine_lock::{LandingQueue, Position, Ticket, landing_holder};
use support::{HANG_GUARD, test_dir};

/// What a waiting thread reports: a position, then its turn.
#[derive(Debug, PartialEq, Eq)]
enum Event {
    At(usize, usize, String),
    Turn,
}

fn queue(name: &str) -> (LandingQueue, PathBuf) {
    let path = test_dir(name).join("landing.lock");
    (LandingQueue::new(&path), path)
}

/// Joins at once (so its number is fixed now), then waits for its turn on a thread that reports each position and its
/// turn, and holds the ticket until `release` sends.
fn waiter(queue: &LandingQueue, branch: &str) -> (Receiver<Event>, mpsc::Sender<()>, JoinHandle<()>) {
    let ticket = queue.join(&landing_holder(1, "/w", branch)).unwrap();
    let (events, received) = mpsc::channel();
    let (release, released) = mpsc::channel::<()>();
    let handle = thread::spawn(move || {
        ticket
            .wait_turn(|p: &Position| {
                events.send(Event::At(p.place, p.waiting, p.holder.clone())).unwrap();
                Ok(())
            })
            .unwrap();
        events.send(Event::Turn).unwrap();
        released.recv().unwrap();
        drop(ticket);
    });
    (received, release, handle)
}

fn next(events: &Receiver<Event>) -> Event {
    events.recv_timeout(HANG_GUARD).unwrap()
}

fn holds(ticket: &Ticket) {
    ticket.wait_turn(|p| panic!("the first ticket waited: {p:?}")).unwrap();
}

#[test]
fn the_first_holds_and_the_next_waits_its_turn() {
    let (queue, _) = queue("first_holds");
    let first = queue.join(&landing_holder(7, "/w/a", "a")).unwrap();
    holds(&first);
    let (events, release, handle) = waiter(&queue, "b");
    assert_eq!(next(&events), Event::At(1, 1, "7 /w/a a".to_owned()));
    drop(first);
    assert_eq!(next(&events), Event::Turn);
    release.send(()).unwrap();
    handle.join().unwrap();
    assert_eq!(fs::read_dir(queue.tickets()).unwrap().count(), 0);
}

#[test]
fn a_waiter_moves_up_when_one_ahead_leaves() {
    let (queue, _) = queue("moves_up");
    let first = queue.join(&landing_holder(7, "/w/a", "a")).unwrap();
    holds(&first);
    let (b_events, b_release, b_handle) = waiter(&queue, "b");
    assert_eq!(next(&b_events), Event::At(1, 1, "7 /w/a a".to_owned()));
    let (c_events, c_release, c_handle) = waiter(&queue, "c");
    assert_eq!(next(&c_events), Event::At(2, 2, "7 /w/a a".to_owned()));
    drop(first);
    assert_eq!(next(&b_events), Event::Turn);
    assert_eq!(next(&c_events), Event::At(1, 1, "1 /w b".to_owned()));
    b_release.send(()).unwrap();
    b_handle.join().unwrap();
    assert_eq!(next(&c_events), Event::Turn);
    c_release.send(()).unwrap();
    c_handle.join().unwrap();
}

#[test]
fn a_dead_ticket_is_skipped_and_removed() {
    let (queue, _) = queue("dead_ticket");
    fs::create_dir_all(queue.tickets()).unwrap();
    let dead = queue.tickets().join("0"); // any number names a ticket; 0 is ahead of every joined one
    fs::write(&dead, "99 /w/gone gone").unwrap();
    let ticket = queue.join(&landing_holder(7, "/w/a", "a")).unwrap();
    holds(&ticket);
    assert!(!dead.exists());
}

#[test]
fn numbers_keep_rising() {
    let (queue, _) = queue("numbers");
    let first = queue.join("a").unwrap();
    let second = queue.join("b").unwrap();
    assert!(second.number() > first.number());
    drop(first);
    let third = queue.join("c").unwrap();
    assert!(third.number() > second.number());
}
