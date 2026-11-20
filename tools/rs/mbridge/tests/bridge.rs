//! The bridge end to end: `serve` with `cat` as the stand-in program on a port the system picks (read from the start
//! line), `connect` and raw sockets as clients. Nothing here waits on a clock: each step ends on a read or a join.
//! Run: `cargo test -p mbridge` from `tools/rs`.
#![allow(clippy::expect_used)]

use std::io::{BufRead, BufReader, Read, Write};
use std::net::{Shutdown, TcpStream};
use std::process::{Child, ChildStdout, Command, Stdio};
use std::thread;

use mbridge::cli::PORT_ENV;
use mbridge::serve::{self, LISTENING, LOOPBACK};

const BINARY: &str = env!("CARGO_BIN_EXE_mbridge");
/// The stand-in program: it echoes its input and exits when its stdin closes.
const ECHO: &str = "cat";

/// A running `mbridge serve`, killed when dropped.
struct Server {
    child: Child,
    address: String,
    /// Kept so the start line's reader stays open.
    _stdout: BufReader<ChildStdout>,
}

impl Server {
    fn start(program: &[&str]) -> Server {
        let mut child = Command::new(BINARY)
            .args(["serve", "--port", "0", "--"])
            .args(program)
            .stdout(Stdio::piped())
            .spawn()
            .expect("mbridge starts");
        let mut stdout = BufReader::new(child.stdout.take().expect("piped"));
        let mut line = String::new();
        stdout.read_line(&mut line).expect("the start line");
        let rest = line.strip_prefix(LISTENING).expect("the start line names the address");
        let address = rest.trim().split(',').next().expect("an address").to_owned();
        Server {
            child,
            address,
            _stdout: stdout,
        }
    }

    fn connect(&self) -> TcpStream {
        TcpStream::connect(&self.address).expect("connects")
    }
}

impl Drop for Server {
    fn drop(&mut self) {
        let _ = self.child.kill();
        let _ = self.child.wait();
    }
}

fn read_exactly(stream: &mut TcpStream, count: usize) -> Vec<u8> {
    let mut bytes = vec![0u8; count];
    stream.read_exact(&mut bytes).expect("the echo arrives");
    bytes
}

#[test]
fn the_start_line_names_the_loopback_address_and_the_program() {
    let server = Server::start(&[ECHO]);
    assert!(
        server.address.starts_with(&format!("{LOOPBACK}:")),
        "{}",
        server.address
    );
}

#[test]
fn bytes_round_trip_and_the_end_of_input_ends_the_connection() {
    let server = Server::start(&[ECHO]);
    let mut client = server.connect();
    client.write_all(b"{\"jsonrpc\":\"2.0\"}\n").expect("sends");
    assert_eq!(read_exactly(&mut client, 18), b"{\"jsonrpc\":\"2.0\"}\n");
    client.write_all(b"last\n").expect("sends");
    client.shutdown(Shutdown::Write).expect("half-closes");
    let mut rest = Vec::new();
    client
        .read_to_end(&mut rest)
        .expect("the server closes the connection after the program exits");
    assert_eq!(rest, b"last\n");
}

#[test]
fn a_second_client_is_served_while_the_first_is_open() {
    let server = Server::start(&[ECHO]);
    let mut first = server.connect();
    first.write_all(b"one\n").expect("sends");
    assert_eq!(read_exactly(&mut first, 4), b"one\n");
    let mut second = server.connect();
    second.write_all(b"two\n").expect("sends");
    assert_eq!(read_exactly(&mut second, 4), b"two\n");
    first.write_all(b"again\n").expect("sends");
    assert_eq!(read_exactly(&mut first, 6), b"again\n");
}

#[test]
fn connect_copies_its_standard_streams() {
    let server = Server::start(&[ECHO]);
    let mut client = Command::new(BINARY)
        .args(["connect", &server.address])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .expect("mbridge connect starts");
    let mut stdin = client.stdin.take().expect("piped");
    stdin.write_all(b"hello\nworld\n").expect("sends");
    drop(stdin);
    let mut echoed = String::new();
    client
        .stdout
        .take()
        .expect("piped")
        .read_to_string(&mut echoed)
        .expect("reads");
    assert_eq!(echoed, "hello\nworld\n");
    assert!(client.wait().expect("exits").success());
}

#[test]
fn connect_exits_when_the_program_ends_first() {
    let server = Server::start(&["sh", "-c", "echo ready"]);
    let mut client = Command::new(BINARY)
        .args(["connect", &server.address])
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .expect("mbridge connect starts");
    // Its stdin stays open (held here): the exit comes from the program's end.
    let _held = client.stdin.take();
    let mut text = String::new();
    client
        .stdout
        .take()
        .expect("piped")
        .read_to_string(&mut text)
        .expect("reads");
    assert_eq!(text, "ready\n");
    assert!(client.wait().expect("exits").success());
}

#[test]
fn the_connection_reaps_its_program() {
    let listener = serve::bind(0).expect("binds");
    let address = listener.local_addr().expect("address");
    let program: Vec<String> = vec![ECHO.to_owned()];
    let handler = thread::spawn(move || {
        let (stream, _) = listener.accept().expect("accepts");
        serve::serve_connection(stream, &program)
    });
    let mut client = TcpStream::connect(address).expect("connects");
    client.write_all(b"x").expect("sends");
    assert_eq!(read_exactly(&mut client, 1), b"x");
    client.shutdown(Shutdown::Write).expect("half-closes");
    // The handler returns only after the program is waited for, so the join is the proof it was reaped.
    let status = handler.join().expect("no panic").expect("a status");
    assert!(status.success(), "{status:?}");
}

#[test]
fn a_program_that_closes_its_output_but_lives_is_killed() {
    let listener = serve::bind(0).expect("binds");
    let address = listener.local_addr().expect("address");
    // Closes its stdout, then waits on stdin, which the client holds open.
    let program: Vec<String> = ["sh", "-c", "exec >&-; cat > /dev/null"].map(str::to_owned).to_vec();
    let handler = thread::spawn(move || {
        let (stream, _) = listener.accept().expect("accepts");
        serve::serve_connection(stream, &program)
    });
    let client = TcpStream::connect(address).expect("connects");
    let status = handler.join().expect("no panic").expect("a status");
    assert!(!status.success(), "{status:?}");
    drop(client);
}

#[test]
fn a_missing_program_is_an_error_naming_it() {
    let listener = serve::bind(0).expect("binds");
    let address = listener.local_addr().expect("address");
    let handler = thread::spawn(move || {
        let (stream, _) = listener.accept().expect("accepts");
        serve::serve_connection(stream, &["mbridge-no-such-program".to_owned()])
    });
    let _client = TcpStream::connect(address).expect("connects");
    let error = handler.join().expect("no panic").expect_err("fails");
    assert!(error.to_string().contains("mbridge-no-such-program"), "{error}");
}

#[test]
fn the_environment_port_is_read_by_the_binary() {
    // Port 0 from the environment makes the system pick one, and the start line says which.
    let mut child = Command::new(BINARY)
        .args(["serve", "--", ECHO])
        .env(PORT_ENV, "0")
        .stdout(Stdio::piped())
        .spawn()
        .expect("mbridge starts");
    let mut line = String::new();
    BufReader::new(child.stdout.take().expect("piped"))
        .read_line(&mut line)
        .expect("the start line");
    let _ = child.kill();
    let _ = child.wait();
    assert!(line.starts_with(LISTENING), "{line}");
    assert!(!line.contains(":0,"), "{line}");
}
