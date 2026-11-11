//! The notify through the binary: no server (refused), a server that accepts and never answers, and a listener that
//! receives the exact journal line. Each call exits 0 with its line written, within the budget plus a margin.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::io::{BufRead, BufReader, Read, Write};
use std::net::TcpListener;
use std::thread;
use std::time::{Duration, Instant};

use mcheck::error::WRITTEN_EXIT;
use mcheck::notify::NOTIFY_BUDGET;
use support::{command, journal, lines, test_dir};

/// Process start, the write and the scheduler's slack on a busy machine, beyond the notify's budget.
const MARGIN: Duration = Duration::from_millis(600);
/// How long the silent server keeps its connection open: well past the budget plus the margin.
const SILENT_HOLD: Duration = Duration::from_secs(3);

fn timed_note(name: &str, addr: Option<&str>) -> Duration {
    let root = test_dir(name);
    let began = Instant::now();
    let output = command(&root, Some(&root), addr, &["note", "t", "hello", "--writer", "w"])
        .output()
        .unwrap();
    let elapsed = began.elapsed();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    assert_eq!(lines(&root, "w").len(), 1);
    elapsed
}

#[test]
fn with_no_server_the_call_returns_at_once_and_exits_zero() {
    let elapsed = timed_note("no-server", None);
    assert!(elapsed < NOTIFY_BUDGET + MARGIN, "{elapsed:?}");
}

#[test]
fn a_server_that_never_answers_costs_at_most_the_budget() {
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap().to_string();
    let server = thread::spawn(move || {
        let (stream, _) = listener.accept().unwrap();
        thread::sleep(SILENT_HOLD);
        drop(stream);
    });
    let elapsed = timed_note("silent-server", Some(&addr));
    assert!(
        elapsed >= NOTIFY_BUDGET,
        "{elapsed:?}: the call didn't wait for an answer"
    );
    assert!(elapsed < NOTIFY_BUDGET + MARGIN, "{elapsed:?}");
    server.join().unwrap();
}

#[test]
fn a_listening_server_receives_the_exact_journal_line() {
    let root = test_dir("listener");
    let listener = TcpListener::bind("127.0.0.1:0").unwrap();
    let addr = listener.local_addr().unwrap().to_string();
    let server = thread::spawn(move || {
        let (stream, _) = listener.accept().unwrap();
        let mut reader = BufReader::new(stream);
        let mut head = Vec::new();
        let mut length = 0;
        loop {
            let mut line = String::new();
            reader.read_line(&mut line).unwrap();
            if let Some(value) = line.strip_prefix("Content-Length: ") {
                length = value.trim().parse().unwrap();
            }
            if line == "\r\n" {
                break;
            }
            head.push(line);
        }
        let mut body = vec![0; length];
        reader.read_exact(&mut body).unwrap();
        reader.get_mut().write_all(b"HTTP/1.0 204 No Content\r\n\r\n").unwrap();
        (head, String::from_utf8(body).unwrap())
    });
    let args = ["note", "63/x", "unicode é and \"quotes\"", "--writer", "w"];
    let output = command(&root, Some(&root), Some(&addr), &args).output().unwrap();
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT));
    let (head, body) = server.join().unwrap();
    assert_eq!(head[0], "POST /notify HTTP/1.1\r\n");
    assert!(head.contains(&"Content-Type: application/json\r\n".to_owned()));
    assert_eq!(body, fs::read_to_string(journal(&root, "w")).unwrap());
    assert!(body.ends_with("\"text\":\"unicode é and \\\"quotes\\\"\"}\n"));
}
