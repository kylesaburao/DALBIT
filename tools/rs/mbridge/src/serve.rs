//! `mbridge serve`: the listener and the per-connection program.

use std::io;
use std::net::{IpAddr, Ipv4Addr, SocketAddr, TcpListener, TcpStream};
use std::process::{Command, ExitStatus, Stdio};
use std::thread;

use crate::relay::pump;

/// The only address the listener binds: loopback, never the network.
pub const LOOPBACK: IpAddr = IpAddr::V4(Ipv4Addr::LOCALHOST);
/// Starts the line printed once listening; the address, then the program, follow ([`start_line`]).
pub const LISTENING: &str = "mbridge: listening on";
/// Starts mbridge's own messages on stderr.
pub const ERROR_PREFIX: &str = "mbridge: ";

/// Binds the loopback port (`0` for any free one).
pub fn bind(port: u16) -> io::Result<TcpListener> {
    TcpListener::bind(SocketAddr::new(LOOPBACK, port))
}

/// The one line printed on start: the address the listener holds and the program with its arguments.
pub fn start_line(address: SocketAddr, program: &[String]) -> String {
    format!("{LISTENING} {address}, serving {}", program.join(" "))
}

/// Accepts connections until the listener fails, serving each on a thread of its own.
pub fn run(listener: &TcpListener, program: &[String]) -> io::Result<()> {
    loop {
        let (stream, _) = listener.accept()?;
        let program = program.to_vec();
        thread::spawn(move || {
            if let Err(error) = serve_connection(stream, &program) {
                eprintln!("{ERROR_PREFIX}connection ended: {error}");
            }
        });
    }
}

/// Runs the program (`program[0]`, then its arguments) with its stdin and stdout on the socket, until the program's
/// output ends, then kills it if it is still alive and reaps it: the returned status is its, and no process is left. The
/// client's input ending closes the program's stdin; closing the connection is the program's output ending.
pub fn serve_connection(stream: TcpStream, program: &[String]) -> io::Result<ExitStatus> {
    let (name, arguments) = program
        .split_first()
        .ok_or_else(|| io::Error::new(io::ErrorKind::InvalidInput, "no program to run"))?;
    stream.set_nodelay(true)?;
    let mut child = Command::new(name)
        .args(arguments)
        .stdin(Stdio::piped())
        .stdout(Stdio::piped())
        .spawn()
        .map_err(|error| io::Error::new(error.kind(), format!("{name}: {error}")))?;
    let (Some(stdin), Some(stdout)) = (child.stdin.take(), child.stdout.take()) else {
        let _ = child.kill();
        return child.wait();
    };
    let upstream = stream
        .try_clone()
        .map(|socket| thread::spawn(move || pump(socket, stdin)));
    let downstream = pump(stdout, &stream);
    // The program's output has ended: the connection is over. Closing the socket frees the reader of the client's input.
    let _ = stream.shutdown(std::net::Shutdown::Both);
    let _ = child.kill();
    let status = child.wait();
    if let Ok(upstream) = upstream {
        let _ = upstream.join();
    }
    downstream?;
    status
}
