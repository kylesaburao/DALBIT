//! The machine-lock pool on its own: take, release and the guard, exhaustion and waiting (including a second waiter
//! queued behind the first), the inherited slot, the pool's output file, the full-suite lock and its probe, and
//! multi-slot takes (`take_many`: its limits, its holder line, and two multi-slot takers that finish one after the
//! other instead of deadlocking). Every pool lives under the target's temp dir with an explicit small size.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs::{self, OpenOptions};
use std::io;
use std::path::Path;
use std::sync::Arc;
use std::sync::mpsc::{self, Receiver};
use std::thread::{self, JoinHandle};

use common::machine_lock::{
    LOCK_HOLDER_UNKNOWN, LOCK_TAKEN, MULTI_WAITING, Pool, hold_full_suite, multi_path, probe_full_suite, slot_path,
};
use support::{HANG_GUARD, has_contents, pool_path, test_dir, wait_until};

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
    // The waiter's thread still blocked on slot 0 locks it for a moment once it is free, then lets it go.
    wait_until("slot 0 to be free", || {
        holder.probe_held().unwrap() == vec![slot_path(&path, 1)]
    });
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

#[test]
fn take_many_limits() {
    let path = pool_path("take_many_limits");
    let pool = Pool::new(&path, Some(2), 0).unwrap();
    assert!(pool.take_many(0).unwrap().is_empty());
    assert!(!multi_path(&path).exists());
    let error = pool.take_many(3).unwrap_err();
    assert_eq!(error.kind(), io::ErrorKind::InvalidInput);
    assert!(pool.probe_held().unwrap().is_empty());
    let one = pool.take_many(1).unwrap();
    assert_eq!(one.len(), 1);
    assert!(!multi_path(&path).exists(), "one slot is a single take");
    for slot in one {
        pool.release(slot).unwrap();
    }
}

#[test]
fn take_many_writes_its_holder_line() {
    let path = pool_path("take_many_writes_its_holder_line");
    let pool = Pool::new(&path, Some(2), 0).unwrap();
    let slots = pool.take_many(2).unwrap();
    assert_eq!(slots.len(), 2);
    assert_eq!(
        pool.probe_held().unwrap(),
        vec![slot_path(&path, 0), slot_path(&path, 1)]
    );
    let details = fs::read_to_string(multi_path(&path)).unwrap();
    assert!(
        details.starts_with(&format!("pid {} in ", std::process::id())),
        "{details}"
    );
    assert!(details.ends_with('\n'), "{details}");
    for slot in slots {
        pool.release(slot).unwrap();
    }
}

/// What a multi-slot taker thread reports: its name once it holds its slots.
type Got = mpsc::Sender<&'static str>;

/// A thread that takes `count` slots in one `take_many` on its own pool (its lines into `out`), reports `name` on
/// `got`, then holds them until `release` sends.
fn multi_taker(
    path: &Path,
    out: &Path,
    count: usize,
    name: &'static str,
    got: Got,
) -> (mpsc::Sender<()>, JoinHandle<()>) {
    let pool = Pool::new(path, Some(2), 0)
        .unwrap()
        .with_output(fs::File::create(out).unwrap());
    let (release, released): (mpsc::Sender<()>, Receiver<()>) = mpsc::channel();
    let handle = thread::spawn(move || {
        let slots = pool.take_many(count).unwrap();
        got.send(name).unwrap();
        released.recv().unwrap();
        for slot in slots {
            pool.release(slot).unwrap();
        }
    });
    (release, handle)
}

/// The next taker to hold its slots, failing the test as a hang (a deadlock) at [`HANG_GUARD`].
fn next_got(got: &Receiver<&'static str>) -> &'static str {
    got.recv_timeout(HANG_GUARD)
        .expect("hang: a multi-slot taker never got its slots (a deadlock)")
}

#[test]
fn multi_slot_takers_do_not_deadlock() {
    let dir = test_dir("multi_slot_takers_do_not_deadlock");
    let path = dir.join("pool.lock");
    let single = Pool::new(&path, Some(2), 0).unwrap();
    let held = single.take().unwrap();

    let (sender, got) = mpsc::channel();
    let (out_a, out_b) = (dir.join("a.log"), dir.join("b.log"));
    let (release_a, a) = multi_taker(&path, &out_a, 2, "a", sender.clone());
    let (release_b, b) = multi_taker(&path, &out_b, 2, "b", sender);

    // Both are parked: one holds the multi lock and the free slot and waits on the single slot (its pool's waiting
    // line is the slots' one); the other waits on the multi lock and has written its waiting line naming the first.
    let multi_line = |out: &Path| {
        let prefix = MULTI_WAITING.split("{path}").next().unwrap_or_default();
        fs::read_to_string(out).is_ok_and(|text| text.starts_with(prefix))
    };
    wait_until("one multi-slot taker to wait on the multi lock", || {
        multi_line(&out_a) || multi_line(&out_b)
    });
    wait_until("the first taker to hold the free slot", || {
        single.probe_held().unwrap().len() == 2
    });
    assert!(got.try_recv().is_err(), "no taker can hold two slots yet");
    let (waiter_out, waiter) = if multi_line(&out_a) {
        (&out_a, "a")
    } else {
        (&out_b, "b")
    };
    let line = fs::read_to_string(waiter_out).unwrap();
    // The waiter may read the holder in the moment between the first taker's lock and its details.
    let holder = fs::read_to_string(multi_path(&path)).unwrap();
    let expected = |holder: &str| {
        MULTI_WAITING
            .replace("{path}", &multi_path(&path).to_string_lossy())
            .replace("{holder}", holder)
    };
    let first_line = line.lines().next().unwrap_or_default();
    assert!(
        first_line == expected(holder.trim()) || first_line == expected(LOCK_HOLDER_UNKNOWN),
        "{line}"
    );

    single.release(held).unwrap();
    let first = next_got(&got);
    assert_ne!(first, waiter, "the multi lock's holder finishes first");
    assert_eq!(
        single.probe_held().unwrap(),
        vec![slot_path(&path, 0), slot_path(&path, 1)]
    );
    assert!(got.try_recv().is_err(), "the second taker waits for the first's slots");

    let (release_first, release_second) = if first == "a" {
        (release_a, release_b)
    } else {
        (release_b, release_a)
    };
    release_first.send(()).unwrap();
    assert_eq!(next_got(&got), waiter);
    assert_eq!(
        single.probe_held().unwrap(),
        vec![slot_path(&path, 0), slot_path(&path, 1)]
    );
    release_second.send(()).unwrap();
    wait_until("both takers to end", || a.is_finished() && b.is_finished());
    a.join().unwrap();
    b.join().unwrap();
    wait_until("every slot to be free", || single.probe_held().unwrap().is_empty());
}

#[test]
fn inherited_batch_never_opens_queue() {
    let path = pool_path("inherited_batch_never_opens_queue");
    let pool = Pool::new(&path, Some(2), 2).unwrap();
    let slots = pool.take_many(2).unwrap();
    assert_eq!(slots.len(), 2);
    assert!(slots.iter().all(common::machine_lock::Slot::is_inherited));
    assert!(!path.exists());
    for slot in slots {
        pool.release(slot).unwrap();
    }
}

#[test]
fn partial_error_returns_inherited_credit_machine_slot_and_locks() {
    let path = pool_path("partial_error_returns_inherited_credit_machine_slot_and_locks");
    let pool = Pool::new(&path, Some(3), 1).unwrap();
    let broken = slot_path(&path, 1);
    fs::create_dir(&broken).unwrap();
    pool.take_many(3).unwrap_err();
    assert!(has_contents(&slot_path(&path, 0)), "first slot was claimed");
    for lock in [&path, &multi_path(&path), &slot_path(&path, 0)] {
        fs::File::open(lock).unwrap().try_lock().unwrap();
    }
    fs::remove_dir(broken).unwrap();
    let slots = pool.take_many(3).unwrap();
    assert!(slots[0].is_inherited());
    assert_eq!(pool.probe_held().unwrap().len(), 2);
    for slot in slots {
        pool.release(slot).unwrap();
    }
}
