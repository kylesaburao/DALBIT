//! The notify through the binary and its library call: no server (refused), a server that accepts and never answers,
//! and a listener that receives the exact journal line. Each call exits 0 with its line written.
//!
//! No test reads a clock: the silent server holds every connection until the test lets go, so a call that exits while
//! it still holds them gave up on its own budget rather than waiting for the server to hang up, and the library call
//! against it must end in a timeout. How long a notify takes against its budget is a latency for a measurement outside
//! the tests (the binary's `mcheck::notify::NOTIFY_TRACE_ENV` trace prints it); the only deadline here is
//! [`HANG_GUARD`].
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fs;
use std::io::{self, BufRead, BufReader, Read, Write};
use std::net::{SocketAddr, TcpListener, TcpStream};
use std::process::{Child, Output, Stdio};
use std::sync::mpsc::{self, Receiver, Sender};
use std::sync::{Arc, Mutex};
use std::thread::{self, JoinHandle};
use std::time::{Duration, Instant};

use mcheck::error::WRITTEN_EXIT;
use mcheck::notify::{self, NOTIFY_BUDGET, NOTIFY_BUDGET_ENV, NotifyError};
use support::{command, journal, lines, test_dir};

/// A hang guard, not a verdict: far beyond any load, so a wait that reaches it is reported as a hang.
const HANG_GUARD: Duration = Duration::from_secs(600);
/// How often a wait looks for its event.
const POLL: Duration = Duration::from_millis(20);
/// The listener test's notify budget (milliseconds): the hang guard's, so a loaded machine never cuts the request
/// short.
const LISTENER_BUDGET_MS: &str = "600000";

/// `child`'s output once it exits, failing as a hang after [`HANG_GUARD`].
fn exited(mut child: Child, what: &str) -> Output {
    let began = Instant::now();
    while child.try_wait().unwrap().is_none() {
        assert!(
            began.elapsed() < HANG_GUARD,
            "hang: {what} didn't exit within {HANG_GUARD:?}"
        );
        thread::sleep(POLL);
    }
    child.wait_with_output().unwrap()
}

/// One `note` from writer `w` in a fresh folder `name`, notifying `addr`; asserts it exited 0 with its line written.
fn note(name: &str, addr: Option<&str>) {
    let root = test_dir(name);
    let call = command(&root, Some(&root), addr, &["note", "t", "hello", "--writer", "w"])
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let output = exited(call, "the note call");
    assert_eq!(output.status.code(), Some(WRITTEN_EXIT), "{output:?}");
    assert_eq!(lines(&root, "w").len(), 1);
}

#[test]
fn with_no_server_the_call_exits_zero_with_its_line() {
    note("no-server", None);
}

/// A server that accepts every connection and never answers, holding each until the test lets go.
struct SilentServer {
    addr: SocketAddr,
    /// The connections it holds.
    held: Arc<Mutex<Vec<TcpStream>>>,
    /// Ends the accept loop (with one last connection to wake it).
    stop: Sender<()>,
    accepter: JoinHandle<()>,
}

impl SilentServer {
    fn start() -> Self {
        let listener = TcpListener::bind("127.0.0.1:0").unwrap();
        let addr = listener.local_addr().unwrap();
        let held = Arc::new(Mutex::new(Vec::new()));
        let (stop, stopped): (Sender<()>, Receiver<()>) = mpsc::channel();
        let accepter = {
            let held = Arc::clone(&held);
            thread::spawn(move || {
                for stream in listener.incoming() {
                    if stopped.try_recv().is_ok() {
                        break;
                    }
                    held.lock().unwrap().push(stream.unwrap());
                }
            })
        };
        Self {
            addr,
            held,
            stop,
            accepter,
        }
    }

    /// Ends the accept loop, then lets go of every connection.
    fn stop(self) {
        self.stop.send(()).unwrap();
        drop(TcpStream::connect(self.addr).unwrap());
        self.accepter.join().unwrap();
        self.held.lock().unwrap().clear();
    }
}

/// Catches a call that waits for a silent server to hang up instead of giving up on its budget: the server holds every
/// connection until the call has exited, so a call that waited would end the wait at the hang guard.
#[test]
fn a_server_that_never_answers_doesnt_hold_the_call() {
    let server = SilentServer::start();
    note("silent-server", Some(&server.addr.to_string()));
    server.stop();
}

/// Catches a notify that ends other than in a timeout when the server accepts and never answers: one that returns
/// without reading an answer, or reports success.
#[test]
fn a_notify_to_a_server_that_never_answers_times_out() {
    let server = SilentServer::start();
    let result = notify::notify(server.addr, "{}\n", NOTIFY_BUDGET);
    assert!(matches!(result, Err(NotifyError::Timeout)), "{result:?}");
    server.stop();
}

/// Reads one request: its head lines (before the blank line) and its body. Answers 204 once the body is read.
fn receive(stream: TcpStream) -> io::Result<(Vec<String>, String)> {
    stream.set_read_timeout(Some(HANG_GUARD))?;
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
    let call = command(&root, Some(&root), Some(&addr), &args)
        .env(NOTIFY_BUDGET_ENV, LISTENER_BUDGET_MS)
        .stdout(Stdio::piped())
        .stderr(Stdio::piped())
        .spawn()
        .unwrap();
    let output = exited(call, "the note call");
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
