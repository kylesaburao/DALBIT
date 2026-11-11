//! The notify through the binary: no server (refused), a server that accepts and never answers, and a listener that
//! receives the exact journal line. Each call exits 0 with its line written.
//!
//! The timing tests read the notify's own duration from the binary's test-only trace (`NOTIFY_TRACE_ENV`), so process
//! start-up doesn't count against the budget. A loaded machine can still delay the wake from the notify's timed read by
//! hundreds of milliseconds (measured at a load average near 90), and load only ever adds time: so the tight bound
//! (the budget plus [`NOTIFY_MARGIN`]) must hold on one of [`NOTIFY_ATTEMPTS`] calls, while every call must exit 0,
//! never return before the budget against a silent server, and end within [`PROCESS_BOUND`]. A notify that spends
//! two budgets, or waits for the server to hang up, misses the tight bound on every attempt.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::net::{TcpListener, TcpStream};
use std::sync::Arc;
use std::sync::atomic::{AtomicBool, Ordering};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use mcheck::error::WRITTEN_EXIT;
use mcheck::notify::{NOTIFY_BUDGET, NOTIFY_BUDGET_ENV, NOTIFY_TRACE_ENV, NOTIFY_TRACE_PREFIX};
use support::{command, journal, lines, test_dir};

/// The scheduler's slack past the budget in the notify's own duration. Less than the budget, so a notify that spent
/// two budgets (one per step, say) fails.
const NOTIFY_MARGIN: Duration = Duration::from_millis(100);
/// The most calls a timing test makes for one within its tight bound. At a load average near 90, about a third of
/// calls to a silent server met it in one measured window and all of them in others.
const NOTIFY_ATTEMPTS: usize = 10;
/// Every call's whole process (start-up, the journal write, the notify, exit) on a heavily loaded machine: generous
/// (the slowest measured was about 1.2 s), and well under [`SILENT_HOLD`], so a call that waited for the silent server
/// to hang up fails.
const PROCESS_BOUND: Duration = Duration::from_secs(3);
/// How long the silent server keeps each connection open: well past [`PROCESS_BOUND`].
const SILENT_HOLD: Duration = Duration::from_secs(6);
/// The listener test's notify budget (milliseconds): long enough that a loaded machine never cuts the request short.
const LISTENER_BUDGET_MS: &str = "30000";
/// How long the listener waits on a read before it reports the request as stalled.
const LISTENER_READ_TIMEOUT: Duration = Duration::from_secs(30);
/// The value that turns the trace on.
const TRACE_ON: &str = "1";

/// One timed `note`: the notify's own duration from the trace, and the whole process's wall time.
#[derive(Debug)]
struct Timed {
    notify: Duration,
    process: Duration,
}

/// One `note` in a fresh folder `name` with the trace on; asserts it exited 0, wrote its line and ended within
/// [`PROCESS_BOUND`].
fn timed_note(name: &str, addr: Option<&str>) -> Timed {
    let root = test_dir(name);
    let mut note = command(&root, Some(&root), addr, &["note", "t", "hello", "--writer", "w"]);
    note.env(NOTIFY_TRACE_ENV, TRACE_ON);
    let began = Instant::now();
    let output = note.output().unwrap();
    let process = began.elapsed();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    assert_eq!(lines(&root, "w").len(), 1);
    let stderr = String::from_utf8_lossy(&output.stderr);
    let micros: u64 = stderr
        .lines()
        .find_map(|line| line.strip_prefix(NOTIFY_TRACE_PREFIX))
        .unwrap_or_else(|| panic!("no trace line in stderr {stderr:?}"))
        .parse()
        .unwrap();
    let timed = Timed {
        notify: Duration::from_micros(micros),
        process,
    };
    assert!(timed.process < PROCESS_BOUND, "{timed:?}");
    timed
}

/// Up to [`NOTIFY_ATTEMPTS`] timed notes (each in its own folder, `name` and the attempt), stopping at the first whose
/// notify took less than `bound`; `check` runs on every one. Fails with every sample when none did.
fn best_of(name: &str, addr: Option<&str>, bound: Duration, check: impl Fn(&Timed)) {
    let mut samples = Vec::new();
    for attempt in 0..NOTIFY_ATTEMPTS {
        let timed = timed_note(&format!("{name}-{attempt}"), addr);
        check(&timed);
        let within = timed.notify < bound;
        samples.push(timed);
        if within {
            return;
        }
    }
    panic!("no notify within {bound:?} in {NOTIFY_ATTEMPTS} calls: {samples:?}");
}

#[test]
fn with_no_server_the_call_returns_at_once_and_exits_zero() {
    best_of("no-server", None, NOTIFY_MARGIN, |_| {});
}

/// Accepts connections until `done` and a last connection wakes it, holding each for [`SILENT_HOLD`] without a word;
/// the holders' handles.
fn silent_server(listener: TcpListener, done: &AtomicBool) -> Vec<JoinHandle<()>> {
    let mut holders = Vec::new();
    for stream in listener.incoming() {
        if done.load(Ordering::SeqCst) {
            break;
        }
        let stream = stream.unwrap();
        holders.push(thread::spawn(move || {
            thread::sleep(SILENT_HOLD);
            drop(stream);
        }));
    }
    holders
}

#[test]
fn a_server_that_never_answers_costs_at_most_the_budget() {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap().to_string();
    let done = Arc::new(AtomicBool::new(false));
    let server = {
        let done = Arc::clone(&done);
        thread::spawn(move || silent_server(listener, &done))
    };
    best_of("silent-server", Some(&addr), NOTIFY_BUDGET + NOTIFY_MARGIN, |timed| {
        assert!(
            timed.notify >= NOTIFY_BUDGET,
            "{timed:?}: the call didn't wait for an answer"
        );
    });
    done.store(true, Ordering::SeqCst);
    drop(TcpStream::connect(&addr).unwrap());
    for holder in server.join().unwrap() {
        holder.join().unwrap();
    }
}

/// Reads one request: its head lines (before the blank line) and its body. Answers 204 once the body is read.
fn receive(stream: TcpStream) -> io::Result<(Vec<String>, String)> {
    stream.set_read_timeout(Some(LISTENER_READ_TIMEOUT))?;
    let mut reader = BufReader::new(stream);
    let mut head = Vec::new();
    let mut length = 0;
    loop {
        let mut line = String::new();
        if reader.read_line(&mut line)? == 0 {
            return Err(io::Error::new(
                io::ErrorKind::UnexpectedEof,
                format!("closed before the head ended, after {head:?}"),
            ));
        }
        if let Some(value) = line.strip_prefix("Content-Length: ") {
            length = value
                .trim()
                .parse()
                .map_err(|error| io::Error::new(io::ErrorKind::InvalidData, format!("{line:?}: {error}")))?;
        }
        if line == "\r\n" {
            break;
        }
        head.push(line);
    }
    let mut body = vec![0; length];
    reader.read_exact(&mut body)?;
    reader.get_mut().write_all(b"HTTP/1.0 204 No Content\r\n\r\n")?;
    let body = String::from_utf8(body).map_err(|error| io::Error::new(io::ErrorKind::InvalidData, error))?;
    Ok((head, body))
}

#[test]
fn a_listening_server_receives_the_exact_journal_line() {
    let root = test_dir("listener");
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap().to_string();
    let server = thread::spawn(move || listener.accept().and_then(|(stream, _)| receive(stream)));
    let args = ["note", "63/x", "unicode é and \"quotes\"", "--writer", "w"];
    let output = command(&root, Some(&root), Some(&addr), &args)
        .env(NOTIFY_BUDGET_ENV, LISTENER_BUDGET_MS)
        .output()
        .unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    let (head, body) = match server.join().unwrap() {
        Ok(received) => received,
        Err(error) => panic!("the listener failed: {error}"),
    };
    assert_eq!(head[0], "POST /notify HTTP/1.1\r\n");
    assert!(head.contains(&"Content-Type: application/json\r\n".to_owned()));
    assert_eq!(body, fs::read_to_string(journal(&root, "w")).unwrap());
    assert!(body.ends_with("\"text\":\"unicode é and \\\"quotes\\\"\"}\n"));
}
