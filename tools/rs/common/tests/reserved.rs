//! The gate's reserved pool: its files are disjoint from the machine pool's, it takes a slot while every machine slot
//! is held, it holds [`GATE_RESERVED_SLOTS`] slots, and `reserved_held` reads the count a parent passes. Every pool lives under the target's temp dir.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::PathBuf;

use common::machine_lock::{
    FULL_RUN_LOCK, FULL_SUITE_LOCK, GATE_RESERVED_ENV, GATE_RESERVED_SLOTS, GATE_SUFFIX, Pool, RESERVED_SUFFIX,
    multi_path, reserved_held, reserved_path, reserved_pool, slot_path,
};
use support::pool_path;

/// The machine pool's size in these tests: one slot, so one take fills it.
const MACHINE_SLOTS: usize = 1;

/// Every file the machine pool at `path` uses (queue, gate, multi-take lock, `slots` slot files).
fn machine_files(path: &std::path::Path, slots: usize) -> Vec<PathBuf> {
    let mut gate = path.as_os_str().to_owned();
    gate.push(GATE_SUFFIX);
    let mut files = vec![path.to_path_buf(), PathBuf::from(gate), multi_path(path)];
    files.extend((0..slots).map(|index| slot_path(path, index)));
    files
}

#[test]
fn reserved_files_are_beside_and_apart_from_the_machine_pools() {
    let path = pool_path("reserved_files_apart");
    let reserved = reserved_path(&path);
    assert_eq!(reserved, PathBuf::from(format!("{}{RESERVED_SUFFIX}", path.display())));
    assert_eq!(reserved.parent(), path.parent());
    let reserved_files = machine_files(&reserved, GATE_RESERVED_SLOTS);
    for file in machine_files(&path, common::machine_lock::pool_size()) {
        assert!(!reserved_files.contains(&file), "{}", file.display());
    }
    let real = reserved_path(std::path::Path::new(FULL_RUN_LOCK));
    assert_ne!(real, PathBuf::from(FULL_SUITE_LOCK));
}

#[test]
fn reserved_slot_is_free_while_the_machine_pool_is_full() {
    let path = pool_path("reserved_while_machine_full");
    let machine = Pool::new(&path, Some(MACHINE_SLOTS), 0).unwrap();
    let held = machine.take().unwrap();
    assert_eq!(machine.probe_held().unwrap().len(), MACHINE_SLOTS);
    let reserved = reserved_pool(&path).unwrap();
    assert_eq!(reserved.path(), reserved_path(&path));
    assert_eq!(reserved.size(), GATE_RESERVED_SLOTS);
    let slots = reserved.take_many(GATE_RESERVED_SLOTS).unwrap();
    assert!(slots.iter().all(|slot| !slot.is_inherited()));
    assert_eq!(reserved.probe_held().unwrap().len(), GATE_RESERVED_SLOTS);
    assert_eq!(machine.probe_held().unwrap().len(), MACHINE_SLOTS);
    for slot in slots {
        reserved.release(slot).unwrap();
    }
    assert!(reserved.probe_held().unwrap().is_empty());
    machine.release(held).unwrap();
}

#[test]
fn reserved_held_reads_a_count_up_to_the_reserved_slots() {
    let env = |value: Option<String>| {
        move |name: &str| {
            if name == GATE_RESERVED_ENV {
                value.clone().map(Into::into)
            } else {
                None
            }
        }
    };
    assert_eq!(reserved_held(env(Some("1".to_owned()))), 1);
    assert_eq!(
        reserved_held(env(Some(GATE_RESERVED_SLOTS.to_string()))),
        GATE_RESERVED_SLOTS
    );
    assert_eq!(reserved_held(env(Some((GATE_RESERVED_SLOTS + 1).to_string()))), 0);
    assert_eq!(reserved_held(env(Some("0".to_owned()))), 0);
    assert_eq!(reserved_held(env(Some("x".to_owned()))), 0);
    assert_eq!(reserved_held(env(None)), 0);
}
