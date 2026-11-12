//! `HeldSlots`: inherited slots are handed out without any lock file; `widen` takes nothing when no more is wanted and
//! otherwise only free machine slots, up to what is wanted, without waiting; a holder waiting while every held slot is
//! out gets the next one handed back; the machine slots are released when the set drops. Every pool lives under the
//! target's temp dir with an explicit small size.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::sync::mpsc;
use std::thread;

use common::machine_lock::{HeldSlots, Pool};
use support::{HANG_GUARD, pool_path};

/// The machine pool's size here.
const SIZE: usize = 3;
/// The slots a parent holds for the set.
const INHERITED: usize = 1;

fn machine(path: &std::path::Path) -> Pool {
    Pool::new(path, Some(SIZE), 0).unwrap()
}

#[test]
fn inherited_slots_take_no_lock_file() {
    let path = pool_path("held_inherited_only");
    let set = HeldSlots::new(machine(&path), INHERITED);
    let guard = set.hold().unwrap();
    assert_eq!(set.widen(0).unwrap(), INHERITED);
    assert_eq!(set.widen(INHERITED).unwrap(), INHERITED);
    drop(guard);
    let again = set.hold().unwrap();
    drop(again);
    let dir = path.parent().unwrap();
    assert_eq!(fs::read_dir(dir).unwrap().count(), 0, "no lock file was created");
}

#[test]
fn widen_takes_only_free_slots_up_to_what_is_wanted() {
    let path = pool_path("held_widen");
    let other = machine(&path);
    let held = other.take().unwrap();
    let set = HeldSlots::new(machine(&path), INHERITED);
    assert_eq!(set.widen(INHERITED + 1).unwrap(), INHERITED + 1);
    assert_eq!(other.probe_held().unwrap().len(), 2);
    assert_eq!(
        set.widen(INHERITED + SIZE).unwrap(),
        INHERITED + SIZE - 1,
        "only the free slots"
    );
    assert_eq!(other.probe_held().unwrap().len(), SIZE);
    let guards: Vec<_> = (0..set.held().unwrap()).map(|_| set.hold().unwrap()).collect();
    drop(guards);
    drop(set);
    assert_eq!(
        other.probe_held().unwrap().len(),
        1,
        "the set's machine slots are released on drop"
    );
    other.release(held).unwrap();
}

#[test]
fn a_holder_gets_the_next_slot_handed_back() {
    let path = pool_path("held_handed_back");
    let set = HeldSlots::new(machine(&path), INHERITED);
    let (sender, receiver) = mpsc::channel();
    thread::scope(|scope| {
        let first = set.hold().unwrap();
        scope.spawn(|| {
            let second = set.hold().unwrap();
            sender.send(()).unwrap();
            drop(second);
        });
        drop(first);
        receiver.recv_timeout(HANG_GUARD).unwrap();
    });
}
