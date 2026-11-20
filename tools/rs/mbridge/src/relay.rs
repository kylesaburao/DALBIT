//! The byte copy both ends use.

use std::io::{self, ErrorKind, Read, Write};

/// The copy buffer's size.
const CHUNK: usize = 8 * 1024;

/// Copies `from` to `to` until `from` ends, flushing after every chunk so an interactive protocol never waits on a
/// buffer, and returns the byte count. `to` is dropped on return, which closes a pipe. A reader or writer that the other
/// end closed (a broken pipe, a reset connection) is the end of the copy, not an error.
pub fn pump(mut from: impl Read, mut to: impl Write) -> io::Result<u64> {
    let mut chunk = [0u8; CHUNK];
    let mut total = 0u64;
    loop {
        let read = match from.read(&mut chunk) {
            Ok(0) => return Ok(total),
            Ok(read) => read,
            Err(error) if error.kind() == ErrorKind::Interrupted => continue,
            Err(error) if closed(&error) => return Ok(total),
            Err(error) => return Err(error),
        };
        match to.write_all(&chunk[..read]).and_then(|()| to.flush()) {
            Ok(()) => total += read as u64,
            Err(error) if closed(&error) => return Ok(total),
            Err(error) => return Err(error),
        }
    }
}

/// Whether the error is the other end having gone away.
fn closed(error: &io::Error) -> bool {
    matches!(
        error.kind(),
        ErrorKind::BrokenPipe | ErrorKind::ConnectionReset | ErrorKind::ConnectionAborted | ErrorKind::NotConnected
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn copies_everything_across_chunks() {
        let data: Vec<u8> = (0..CHUNK * 3 + 5).map(|n| (n % 251) as u8).collect();
        let mut out = Vec::new();
        assert_eq!(pump(&data[..], &mut out).ok(), Some(data.len() as u64));
        assert_eq!(out, data);
    }

    struct Closed;

    impl Write for Closed {
        fn write(&mut self, _: &[u8]) -> io::Result<usize> {
            Err(ErrorKind::BrokenPipe.into())
        }

        fn flush(&mut self) -> io::Result<()> {
            Ok(())
        }
    }

    #[test]
    fn a_closed_writer_ends_the_copy_quietly() {
        assert_eq!(pump(&b"abc"[..], Closed).ok(), Some(0));
    }
}
