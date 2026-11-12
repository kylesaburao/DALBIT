//! `Pool::try_take_many`, the take without waiting: a full pool gives none, a partly free pool gives what is free (no
//! more than asked), it never hands out the inherited slot, and every slot it took is released when dropped. Every
//! pool lives under the target's temp dir with an explicit small size.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use common::machine_lock::Pool;
use support::pool_path;

/// The test pool's size.
const SIZE: usize = 3;

#[test]
fn a_full_pool_gives_none() {
    let path = pool_path("try_take_full");
    let holder = Pool::new(&path, Some(SIZE), 0).unwrap();
    let held = holder.take_many(SIZE).unwrap();
    let taker = Pool::new(&path, Some(SIZE), 0).unwrap();
    assert!(taker.try_take_many(SIZE).unwrap().is_empty());
    assert!(taker.try_take_many(0).unwrap().is_empty());
    drop(held);
}

#[test]
fn a_partly_free_pool_gives_what_is_free() {
    let path = pool_path("try_take_partly_free");
    let holder = Pool::new(&path, Some(SIZE), 0).unwrap();
    let held = holder.take().unwrap();
    let taker = Pool::new(&path, Some(SIZE), 0).unwrap();
    let one = taker.try_take_many(1).unwrap();
    assert_eq!(one.len(), 1);
    drop(one);
    let free = taker.try_take_many(SIZE + 1).unwrap();
    assert_eq!(free.len(), SIZE - 1);
    assert!(free.iter().all(|slot| !slot.is_inherited()));
    assert_eq!(holder.probe_held().unwrap().len(), SIZE);
    holder.release(held).unwrap();
}

#[test]
fn the_inherited_slot_is_never_handed_out() {
    let path = pool_path("try_take_inherited");
    let taker = Pool::new(&path, Some(SIZE), 1).unwrap();
    let slots = taker.try_take_many(SIZE).unwrap();
    assert_eq!(slots.len(), SIZE);
    assert!(slots.iter().all(|slot| !slot.is_inherited()));
    drop(slots);
    assert!(taker.take().unwrap().is_inherited());
}

#[test]
fn every_slot_is_released_on_drop() {
    let path = pool_path("try_take_released");
    let taker = Pool::new(&path, Some(SIZE), 0).unwrap();
    let slots = taker.try_take_many(SIZE).unwrap();
    assert_eq!(taker.probe_held().unwrap().len(), SIZE);
    drop(slots);
    assert!(taker.probe_held().unwrap().is_empty());
}
