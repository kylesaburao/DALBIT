//! The machine-lock pool on its own: take, release and the guard, exhaustion and waiting (including a second waiter
//! queued behind the first), the inherited slot, the pool's output file, and the full-suite lock and its probe. Every pool lives under the target's temp
//! dir with an explicit small size.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs::{self, OpenOptions};
use std::sync::Arc;
use std::sync::mpsc;
use std::thread;

use common::machine_lock::{LOCK_TAKEN, Pool, hold_full_suite, probe_full_suite, slot_path};
use support::{BLOCKED_GRACE, has_contents, pool_path, test_dir, wait_until};

#[test]
fn pool_is_send_and_sync() {
    fn check<T: Send + Sync>() {}
    check::<Pool>();
}

#[test]
fn take_release_and_guard() {
    let path = pool_path("take_release_and_guard");
    let pool = Pool::new(&path, Some(2), 0).unwrap();
    let slot = pool.take().unwrap();
    assert!(!slot.is_inherited());
    assert_eq!(pool.probe_held().unwrap(), vec![slot_path(&path, 0)]);
    let details = fs::read_to_string(slot_path(&path, 0)).unwrap();
    assert!(
        details.starts_with(&format!("pid {} in ", std::process::id())),
        "{details}"
    );
    pool.release(slot).unwrap();
    assert!(pool.probe_held().unwrap().is_empty());
    {
        let guard = pool.slot().unwrap();
        assert!(guard.slot().is_some());
        assert_eq!(pool.probe_held().unwrap().len(), 1);
    }
    assert!(pool.probe_held().unwrap().is_empty());
}

#[test]
fn exhausted_pool_waits_in_queue_order() {
    let path = pool_path("exhausted_pool_waits_in_queue_order");
    let holder = Pool::new(&path, Some(1), 0).unwrap();
    let held = holder.take().unwrap();
    let waiters = Arc::new(Pool::new(&path, Some(1), 0).unwrap());
    let (sender, order) = mpsc::channel();

    let first = {
        let (waiters, sender) = (Arc::clone(&waiters), sender.clone());
        thread::spawn(move || {
            let slot = waiters.take().unwrap();
            sender.send(1).unwrap();
            slot
        })
    };
    wait_until("the first waiter to queue", || has_contents(&path));
    let second = {
        let waiters = Arc::clone(&waiters);
        thread::spawn(move || {
            let slot = waiters.take().unwrap();
            sender.send(2).unwrap();
            slot
        })
    };
    thread::sleep(BLOCKED_GRACE);
    assert!(!first.is_finished() && !second.is_finished());

    holder.release(held).unwrap();
    let first_slot = first.join().unwrap();
    assert_eq!(order.recv().unwrap(), 1);
    assert_eq!(holder.probe_held().unwrap(), vec![slot_path(&path, 0)]);
    assert!(!second.is_finished());

    waiters.release(first_slot).unwrap();
    let second_slot = second.join().unwrap();
    assert_eq!(order.recv().unwrap(), 2);
    assert_eq!(holder.probe_held().unwrap(), vec![slot_path(&path, 0)]);
    waiters.release(second_slot).unwrap();
}

#[test]
fn waiter_gets_the_freed_slot_of_several() {
    let path = pool_path("waiter_gets_the_freed_slot_of_several");
    let holder = Pool::new(&path, Some(2), 0).unwrap();
    let a = holder.take().unwrap();
    let b = holder.take().unwrap();
    let waiter = Arc::new(Pool::new(&path, Some(2), 0).unwrap());
    let taker = {
        let waiter = Arc::clone(&waiter);
        thread::spawn(move || waiter.take().unwrap())
    };
    wait_until("the waiter to queue", || has_contents(&path));
    holder.release(b).unwrap();
    let slot = taker.join().unwrap();
    assert_eq!(
        holder.probe_held().unwrap(),
        vec![slot_path(&path, 0), slot_path(&path, 1)]
    );
    holder.release(a).unwrap();
    assert_eq!(holder.probe_held().unwrap(), vec![slot_path(&path, 1)]);
    waiter.release(slot).unwrap();
}

#[test]
fn inherited_slot_is_handed_out_first() {
    let path = pool_path("inherited_slot_is_handed_out_first");
    let pool = Pool::new(&path, Some(1), 1).unwrap();
    let inherited = pool.take().unwrap();
    assert!(inherited.is_inherited());
    assert!(pool.probe_held().unwrap().is_empty());
    let machine = pool.take().unwrap();
    assert!(!machine.is_inherited());
    pool.release(inherited).unwrap();
    let again = pool.take().unwrap();
    assert!(again.is_inherited());
    pool.release(again).unwrap();
    pool.release(machine).unwrap();
    assert!(pool.probe_held().unwrap().is_empty());
}

#[test]
fn full_suite_lock_is_exclusive() {
    let path = test_dir("full_suite_lock_is_exclusive").join("fullsuite.lock");
    let held = hold_full_suite(&path).unwrap();
    let details = fs::read_to_string(&path).unwrap();
    assert!(
        details.starts_with(&format!("pid {} in ", std::process::id())),
        "{details}"
    );
    let probe = OpenOptions::new().read(true).write(true).open(&path).unwrap();
    assert!(probe.try_lock().is_err());
    drop(probe);

    let (sender, taken) = mpsc::channel();
    let second = {
        let path = path.clone();
        thread::spawn(move || {
            let file = hold_full_suite(&path).unwrap();
            sender.send(()).unwrap();
            file
        })
    };
    thread::sleep(BLOCKED_GRACE);
    assert!(taken.try_recv().is_err());
    drop(held);
    let second_file = second.join().unwrap();
    assert!(taken.try_recv().is_ok());
    drop(second_file);
}

#[test]
fn full_suite_probe_names_the_holder() {
    let path = test_dir("full_suite_probe_names_the_holder").join("fullsuite.lock");
    assert_eq!(probe_full_suite(&path).unwrap(), None);
    assert!(!path.exists());
    let held = hold_full_suite(&path).unwrap();
    let holder = probe_full_suite(&path).unwrap().unwrap();
    assert!(
        holder.starts_with(&format!("pid {} in ", std::process::id())),
        "{holder}"
    );
    drop(held);
    assert_eq!(probe_full_suite(&path).unwrap(), None);
}

#[test]
fn waiting_lines_go_to_the_output_file() {
    let dir = test_dir("waiting_lines_go_to_the_output_file");
    let path = dir.join("pool.lock");
    let out = dir.join("out.log");
    let holder = Pool::new(&path, Some(1), 0).unwrap();
    let slot = holder.take().unwrap();
    let waiter = Pool::new(&path, Some(1), 0)
        .unwrap()
        .with_output(fs::File::create(&out).unwrap());
    let taker = thread::spawn(move || {
        let slot = waiter.take().unwrap();
        waiter.release(slot).unwrap();
    });
    wait_until("the waiting line", || has_contents(&out));
    holder.release(slot).unwrap();
    taker.join().unwrap();
    let text = fs::read_to_string(&out).unwrap();
    let lines: Vec<&str> = text.lines().collect();
    assert_eq!(lines.len(), 2, "{text}");
    assert!(
        lines[0].starts_with(&format!("waiting for lock {}", path.display())),
        "{text}"
    );
    assert_eq!(lines[1], LOCK_TAKEN);
}
