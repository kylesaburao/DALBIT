//! Where the gate's lines go: [`Out`] holds stdout and stderr, shared by the worker threads; the binary hands in the
//! process's streams, tests hand in buffers. Each line is written whole and flushed, as Python's `print(...,
//! flush=True)`; a write that fails (a closed pipe) is dropped.

use std::io::{self, Write};
use std::sync::{Arc, Mutex};

/// A shared writer.
type Sink = Mutex<Box<dyn Write + Send>>;

/// The gate's two output streams.
pub struct Out {
    stdout: Sink,
    stderr: Sink,
}

/// A buffer a test reads after the run.
pub type Buffer = Arc<Mutex<Vec<u8>>>;

/// A [`Write`] into a [`Buffer`].
struct BufferWriter(Buffer);

impl Write for BufferWriter {
    fn write(&mut self, bytes: &[u8]) -> io::Result<usize> {
        self.0
            .lock()
            .map_err(|_| io::Error::other("buffer lock poisoned"))?
            .extend_from_slice(bytes);
        Ok(bytes.len())
    }

    fn flush(&mut self) -> io::Result<()> {
        Ok(())
    }
}

impl Out {
    /// The process's stdout and stderr.
    pub fn system() -> Self {
        Self {
            stdout: Mutex::new(Box::new(io::stdout())),
            stderr: Mutex::new(Box::new(io::stderr())),
        }
    }

    /// Two buffers, returned with the [`Out`] that fills them.
    pub fn buffers() -> (Self, Buffer, Buffer) {
        let stdout: Buffer = Arc::default();
        let stderr: Buffer = Arc::default();
        let out = Self {
            stdout: Mutex::new(Box::new(BufferWriter(Arc::clone(&stdout)))),
            stderr: Mutex::new(Box::new(BufferWriter(Arc::clone(&stderr)))),
        };
        (out, stdout, stderr)
    }

    fn write(sink: &Sink, text: &str) {
        if let Ok(mut writer) = sink.lock() {
            let _ = writer
                .write_all(text.as_bytes())
                .and_then(|()| writer.write_all(b"\n"))
                .and_then(|()| writer.flush());
        }
    }

    /// Prints a line on stdout.
    pub fn line(&self, text: &str) {
        Self::write(&self.stdout, text);
    }

    /// Prints a line on stderr.
    pub fn err_line(&self, text: &str) {
        Self::write(&self.stderr, text);
    }
}

/// The text of a buffer.
pub fn text(buffer: &Buffer) -> String {
    buffer
        .lock()
        .map(|bytes| String::from_utf8_lossy(&bytes).into_owned())
        .unwrap_or_default()
}
