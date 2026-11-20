//! `mbridge connect`: the client end.

use std::io::{Read, Write};
use std::net::{Shutdown, TcpStream};
use std::thread;

use crate::relay::pump;

/// Copies `input` to the socket and the socket to `output`. When `input` ends, the socket's write side is closed so the
/// server sees the end of the client's input, and the copy of the socket's output goes on until the server closes it.
/// Returns when the socket's output ends; a thread still reading `input` then is left to the process's exit.
pub fn run(stream: &TcpStream, input: impl Read + Send + 'static, output: impl Write) -> std::io::Result<()> {
    stream.set_nodelay(true)?;
    let upstream = stream.try_clone()?;
    thread::spawn(move || {
        let _ = pump(input, &upstream);
        let _ = upstream.shutdown(Shutdown::Write);
    });
    pump(stream, output).map(|_| ())
}
