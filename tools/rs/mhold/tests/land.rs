//! `mhold land` as tools/land.sh's coprocess, on a test queue: each landing's stdin is the pipe land.sh would hold,
//! and its stdout the lines land.sh reads. Waits are on those lines and on the processes' exits, never on the clock.
//!
//! - `one_landing_at_a_time_in_order`: catches a second landing that takes the lock while the first holds it, a wait
//!   that never ends when the holder's land.sh ends, and a position line without the holder's pid, checkout and
//!   branch.
//! - `a_waiter_whose_landing_ends_leaves`: catches a waiter that outlives its land.sh (it would hold its place, and
//!   the lock once its turn came, with nobody landing).
//!
//! Run: cargo test -p mhold --test land
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use common::machine_lock::{LandingQueue, Position, landing_holder};
use mhold::land::{LANDING_TAKEN, PARENT_GONE_EXIT};
use support::{lines, mhold, next, test_dir};

#[test]
fn one_landing_at_a_time_in_order() {
    let dir = test_dir("in_order");
    let mut first = mhold(&dir).args(["land", "/w/a", "a"]).spawn().unwrap();
    let first_out = lines(&mut first);
    assert_eq!(next(&first_out), LANDING_TAKEN);
    let mut second = mhold(&dir).args(["land", "/w/b", "b"]).spawn().unwrap();
    let second_out = lines(&mut second);
    let holder = landing_holder(std::process::id(), "/w/a", "a");
    let position = Position {
        place: 1,
        waiting: 1,
        holder,
    };
    assert_eq!(next(&second_out), position.line());
    drop(first.stdin.take());
    assert_eq!(first.wait().unwrap().code(), Some(0));
    assert_eq!(next(&second_out), LANDING_TAKEN);
    drop(second.stdin.take());
    assert_eq!(second.wait().unwrap().code(), Some(0));
    let tickets = LandingQueue::new(dir.join("landing.lock")).tickets();
    assert_eq!(std::fs::read_dir(tickets).unwrap().count(), 0);
}

#[test]
fn a_waiter_whose_landing_ends_leaves() {
    let dir = test_dir("leaves");
    let mut first = mhold(&dir).args(["land", "/w/a", "a"]).spawn().unwrap();
    let first_out = lines(&mut first);
    assert_eq!(next(&first_out), LANDING_TAKEN);
    let mut waiter = mhold(&dir).args(["land", "/w/b", "b"]).spawn().unwrap();
    let waiter_out = lines(&mut waiter);
    let holder = landing_holder(std::process::id(), "/w/a", "a");
    let position = Position {
        place: 1,
        waiting: 1,
        holder,
    };
    assert_eq!(next(&waiter_out), position.line());
    drop(waiter.stdin.take());
    assert_eq!(waiter.wait().unwrap().code(), Some(PARENT_GONE_EXIT));
    let mut third = mhold(&dir).args(["land", "/w/c", "c"]).spawn().unwrap();
    let third_out = lines(&mut third);
    assert_eq!(next(&third_out), position.line());
    drop(first.stdin.take());
    assert_eq!(first.wait().unwrap().code(), Some(0));
    assert_eq!(next(&third_out), LANDING_TAKEN);
    drop(third.stdin.take());
    assert_eq!(third.wait().unwrap().code(), Some(0));
}
