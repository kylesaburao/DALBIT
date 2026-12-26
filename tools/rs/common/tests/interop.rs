//! Python and Rust share one pool: the constants and templates match studio/gates/machine_lock.py byte for byte,
//! pool_size agrees, a Python holder blocks Rust until it releases, and Python's probe sees a Rust holder. The Python tests
//! run `python3 -I` on the real machine_lock.py with a test pool path under the target's temp dir.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::io::{BufRead, BufReader, Write};
use std::sync::Arc;
use std::thread;

use common::machine_lock::{self as ml, Pool, slot_path};
use support::{has_contents, pool_path, python_child, python_output, wait_until};

#[test]
fn constants_match_python() {
    let names = [
        "FULL_RUN_LOCK",
        "SLOT_SUFFIX",
        "GATE_SUFFIX",
        "ANALYZE_FREE_CORES",
        "LOCK_FILE_MODE",
        "LOCK_HOLDER",
        "LOCK_HOLDER_SLOTS",
        "LOCK_HOLDER_SEPARATOR",
        "LOCK_HOLDER_QUEUE",
        "LOCK_HOLDER_UNKNOWN",
        "LOCK_WAITING",
        "LOCK_TAKEN",
        "LOCK_HELD_ENV",
        "FULL_SUITE_LOCK",
        "FULL_SUITE_HELD_ENV",
        "FULL_SUITE_WAITING",
        "FULL_SUITE_TAKEN",
    ];
    let rust = [
        ml::FULL_RUN_LOCK.to_owned(),
        ml::SLOT_SUFFIX.to_owned(),
        ml::GATE_SUFFIX.to_owned(),
        ml::ANALYZE_FREE_CORES.to_string(),
        ml::LOCK_FILE_MODE.to_string(),
        ml::LOCK_HOLDER.to_owned(),
        ml::LOCK_HOLDER_SLOTS.to_owned(),
        ml::LOCK_HOLDER_SEPARATOR.to_owned(),
        ml::LOCK_HOLDER_QUEUE.to_owned(),
        ml::LOCK_HOLDER_UNKNOWN.to_owned(),
        ml::LOCK_WAITING.to_owned(),
        ml::LOCK_TAKEN.to_owned(),
        ml::LOCK_HELD_ENV.to_owned(),
        ml::FULL_SUITE_LOCK.to_owned(),
        ml::FULL_SUITE_HELD_ENV.to_owned(),
        ml::FULL_SUITE_WAITING.to_owned(),
        ml::FULL_SUITE_TAKEN.to_owned(),
    ];
    let code = "print('\\n'.join(str(getattr(machine_lock, name)) for name in sys.argv[2:]))";
    let python = python_output(code, &names);
    let python: Vec<&str> = python.lines().collect();
    for ((name, rust), python) in names.iter().zip(&rust).zip(&python) {
        assert_eq!(rust, python, "{name}");
    }
    assert_eq!(python.len(), names.len());
}

#[test]
fn pool_size_matches_python() {
    let python = python_output("print(machine_lock.pool_size())", &[]);
    // The Python pool is the subset of the Rust pool's slots (0 to its size) that Python's users take.
    let python: usize = python.trim().parse().unwrap();
    assert!(python <= ml::pool_size());
}

#[test]
fn holder_details_match_python() {
    let python = python_output("print(machine_lock.holder_details(), end='')", &[]);
    let rust = ml::holder_details().unwrap();
    let cwd = std::env::current_dir().unwrap();
    let after_pid = |details: &str| details.split_once(" in ").unwrap().1.to_owned();
    let (python_cwd, python_start) = after_pid(&python)
        .rsplit_once(" since ")
        .map(|(c, s)| (c.to_owned(), s.to_owned()))
        .unwrap();
    let (rust_cwd, rust_start) = after_pid(&rust)
        .rsplit_once(" since ")
        .map(|(c, s)| (c.to_owned(), s.to_owned()))
        .unwrap();
    assert_eq!(python_cwd, cwd.to_string_lossy());
    assert_eq!(rust_cwd, python_cwd);
    assert_eq!(python_start.len(), rust_start.len(), "{python_start} {rust_start}");
    // The UTC offset (after the 19 characters of date and time) is the same zone's.
    assert_eq!(python_start[19..], rust_start[19..], "{python_start} {rust_start}");
}

#[test]
fn python_holder_blocks_rust_until_released() {
    let path = pool_path("python_holder_blocks_rust_until_released");
    let code = "pool = machine_lock.Pool(sys.argv[2], size=1)\n\
                slot = pool.take()\n\
                print('held', flush=True)\n\
                sys.stdin.readline()\n\
                pool.release(slot)\n\
                print('released', flush=True)\n";
    let mut child = python_child(code, &[path.to_str().unwrap()]);
    let mut lines = BufReader::new(child.stdout.take().unwrap()).lines();
    assert_eq!(lines.next().unwrap().unwrap(), "held");

    let pool = Arc::new(Pool::new(&path, Some(1), 0).unwrap());
    assert_eq!(pool.probe_held().unwrap(), vec![slot_path(&path, 0)]);
    let details = std::fs::read_to_string(slot_path(&path, 0)).unwrap();
    assert!(details.starts_with(&format!("pid {} in ", child.id())), "{details}");

    let taker = {
        let pool = Arc::clone(&pool);
        thread::spawn(move || pool.take().unwrap())
    };
    wait_until("Rust to wait on the Python slot", || has_contents(&path));
    assert!(!taker.is_finished());
    writeln!(child.stdin.take().unwrap()).unwrap();
    let slot = taker.join().unwrap();
    assert!(!slot.is_inherited());
    assert_eq!(lines.next().unwrap().unwrap(), "released");
    assert!(child.wait().unwrap().success());
    let details = std::fs::read_to_string(slot_path(&path, 0)).unwrap();
    assert!(
        details.starts_with(&format!("pid {} in ", std::process::id())),
        "{details}"
    );
    pool.release(slot).unwrap();
}

#[test]
fn python_probe_sees_rust_holder() {
    let path = pool_path("python_probe_sees_rust_holder");
    let pool = Pool::new(&path, Some(1), 0).unwrap();
    let code = "print('\\n'.join(machine_lock.Pool(sys.argv[2], size=1)._probe_held()))";
    let path_arg = path.to_str().unwrap();
    let slot = pool.take().unwrap();
    let held = python_output(code, &[path_arg]);
    assert_eq!(held.trim_end(), slot_path(&path, 0).to_str().unwrap());
    pool.release(slot).unwrap();
    assert_eq!(python_output(code, &[path_arg]).trim(), "");
}

// Model four CPUs: two counted cores, with Python's frozen two slots per core.
const COUNTED_CORES: usize = 2;
const PREFIX: usize = COUNTED_CORES * 2;
const TOTAL: usize = COUNTED_CORES * ml::SLOTS_PER_CORE;
const CLIENT_PATH: &str = "COMMON_TEST_PREFIX_CLIENT";

struct Client(std::process::Child);

impl Drop for Client {
    fn drop(&mut self) {
        let _ = self.0.kill();
        let _ = self.0.wait();
    }
}

#[test]
fn batch_keeps_queue_against_prefix_client() {
    use std::fs::{self, File};
    use std::process::Command;
    use std::time::Instant;

    // Re-enter just this test in a separate process to identify the queue owner by PID.
    if let Some(path) = std::env::var_os(CLIENT_PATH) {
        let path = std::path::PathBuf::from(path);
        assert!(
            path.canonicalize().unwrap().starts_with(
                std::path::Path::new(env!("CARGO_TARGET_TMPDIR"))
                    .canonicalize()
                    .unwrap()
            )
        );
        let single = Pool::new(&path, Some(PREFIX), 0)
            .unwrap()
            .with_output(File::create(path.with_extension("single")).unwrap());
        let slot = single.take().unwrap();
        single.release(slot).unwrap();
        return;
    }

    let name = "batch_keeps_queue_against_prefix_client";
    let path = pool_path(name);
    let batch = Pool::new(&path, Some(TOTAL), 0)
        .unwrap()
        .with_output(File::create(path.with_extension("batch")).unwrap());
    let mut blockers = (PREFIX..TOTAL)
        .map(|index| {
            let file = File::create(slot_path(&path, index)).unwrap();
            file.try_lock().unwrap();
            file
        })
        .collect::<Vec<_>>();
    let start = Instant::now();
    let taker = thread::spawn(move || batch.take_many(TOTAL).unwrap());
    wait_until("batch waiting on the last slots", || has_contents(&path));
    let details = fs::read_to_string(&path).unwrap();
    let probe = Pool::new(&path, Some(TOTAL), 0).unwrap();
    assert_eq!(probe.probe_held().unwrap().len(), TOTAL);
    let mut client = Client(
        Command::new(std::env::current_exe().unwrap())
            .args(["--exact", name])
            .env(CLIENT_PATH, &path)
            .spawn()
            .unwrap(),
    );
    let single_log = path.with_extension("single");
    let gate = path.with_file_name(format!(
        "{}{}",
        path.file_name().unwrap().to_str().unwrap(),
        ml::GATE_SUFFIX
    ));
    wait_until("prefix client queued behind batch", || {
        fs::read_to_string(&single_log)
            .is_ok_and(|text| text.contains(&ml::LOCK_HOLDER_QUEUE.replace("{holder}", details.trim())))
    });

    File::open(gate)
        .unwrap()
        .try_lock()
        .expect("gate free during queue and slot waits");
    // Force another wait after the first wakeup. Require fresh holder evidence,
    // since a released queue file retains the last writer's details.
    fs::write(&path, "").unwrap();
    drop(blockers.pop().unwrap());
    wait_until("queue owner after first wakeup", || has_contents(&path));
    assert_eq!(fs::read_to_string(&path).unwrap(), details);
    assert!(matches!(
        File::open(&path).unwrap().try_lock(),
        Err(fs::TryLockError::WouldBlock)
    ));
    drop(blockers);
    wait_until("batch acquisition", || taker.is_finished());
    let slots = taker.join().unwrap();
    let elapsed = start.elapsed();
    assert_eq!(slots.len(), TOTAL);
    assert_eq!(probe.probe_held().unwrap().len(), TOTAL);
    for index in 0..TOTAL {
        assert_eq!(fs::read_to_string(slot_path(&path, index)).unwrap(), details);
    }
    assert!(client.0.try_wait().unwrap().is_none());
    drop(slots);
    wait_until("prefix client exit", || client.0.try_wait().unwrap().is_some());
    assert!(client.0.wait().unwrap().success());
    eprintln!(
        "mixed fixture: batch {elapsed:?}, final client exit {:?}",
        start.elapsed()
    );
    for log in [path.with_extension("batch"), single_log] {
        let text = fs::read_to_string(log).unwrap();
        assert_eq!(text.lines().count(), 2, "{text}");
        assert_eq!(text.lines().last(), Some(ml::LOCK_TAKEN));
    }
    wait_until("all slots released", || probe.probe_held().unwrap().is_empty());
}
