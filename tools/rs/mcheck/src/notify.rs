//! The dashboard notify (the contract's "The notify"): after the journal write, one `POST /notify` with the line as
//! its body to the server, inside one total budget for connect, write and read. The caller ignores the result: the
//! server also tails every journal, so a lost notify only delays the page.

use std::io::{self, Read, Write};
use std::net::{SocketAddr, TcpStream};
use std::time::{Duration, Instant};

/// The dashboard server's address.
pub const SERVER_ADDR: &str = "127.0.0.1:34900";
/// The environment variable that overrides [`SERVER_ADDR`] (`<ip>:<port>`), so tests and timings never reach a live
/// server.
pub const SERVER_ADDR_ENV: &str = "MCHECK_DASH_ADDR";
/// The total budget of one notify: connect, write and read.
pub const NOTIFY_BUDGET: Duration = Duration::from_millis(200);
/// For tests only: the environment variable that overrides [`NOTIFY_BUDGET`] with a whole number of milliseconds, so a
/// test that checks what the server receives doesn't depend on the machine's load. Calls never set it.
pub const NOTIFY_BUDGET_ENV: &str = "MCHECK_NOTIFY_TIMEOUT_MS";
/// For measurements only: when this environment variable is set (to anything), the binary prints the notify's own
/// measured duration on stderr as one line, [`NOTIFY_TRACE_PREFIX`] then whole microseconds, so a timing measures the
/// notify and not the process's start-up. Calls and tests never set it.
pub const NOTIFY_TRACE_ENV: &str = "MCHECK_TRACE_NOTIFY";
/// The start of the trace line [`NOTIFY_TRACE_ENV`] turns on; the notify's duration in microseconds follows it.
pub const NOTIFY_TRACE_PREFIX: &str = "mcheck: notify_us=";
/// The request's path.
pub const NOTIFY_PATH: &str = "/notify";
/// The body's content type.
pub const CONTENT_TYPE: &str = "application/json";
/// The response's status line starts with this; the status code follows it.
const HTTP_VERSION_PREFIX: &str = "HTTP/1.";
/// The end of the status line.
const LINE_END: &[u8] = b"\r\n";
/// The most of the response read (the status line is all that is needed).
const RESPONSE_MAX: usize = 1024;
/// The range of success codes.
const SUCCESS: std::ops::Range<u16> = 200..300;

/// How a notify ended.
#[derive(Debug)]
pub enum NotifyError {
    /// The address isn't `<ip>:<port>`.
    Address(String),
    /// The [`NOTIFY_BUDGET_ENV`] value isn't a positive whole number of milliseconds.
    Budget(String),
    /// The budget ran out.
    Timeout,
    /// Connect, write or read failed.
    Io(io::Error),
    /// The server answered with something other than a 2xx status line.
    Status(String),
}

impl std::fmt::Display for NotifyError {
    fn fmt(&self, f: &mut std::fmt::Formatter<'_>) -> std::fmt::Result {
        match self {
            Self::Address(text) => write!(f, "address {text:?} is not <ip>:<port>"),
            Self::Budget(text) => write!(
                f,
                "{NOTIFY_BUDGET_ENV} {text:?} is not a positive number of milliseconds"
            ),
            Self::Timeout => write!(f, "no answer within the budget"),
            Self::Io(error) => write!(f, "{error}"),
            Self::Status(line) => write!(f, "answered {line:?}"),
        }
    }
}

impl std::error::Error for NotifyError {}

impl From<io::Error> for NotifyError {
    fn from(error: io::Error) -> Self {
        match error.kind() {
            io::ErrorKind::TimedOut | io::ErrorKind::WouldBlock => Self::Timeout,
            _ => Self::Io(error),
        }
    }
}

/// The server's address: `override_addr` (the [`SERVER_ADDR_ENV`] value) when set, else [`SERVER_ADDR`].
pub fn address(override_addr: Option<&str>) -> Result<SocketAddr, NotifyError> {
    let text = override_addr.filter(|text| !text.is_empty()).unwrap_or(SERVER_ADDR);
    text.parse().map_err(|_| NotifyError::Address(text.to_owned()))
}

/// The notify's budget: `override_ms` (the [`NOTIFY_BUDGET_ENV`] value) when set, else [`NOTIFY_BUDGET`].
pub fn budget(override_ms: Option<&str>) -> Result<Duration, NotifyError> {
    let Some(text) = override_ms.filter(|text| !text.is_empty()) else {
        return Ok(NOTIFY_BUDGET);
    };
    match text.trim().parse::<u64>() {
        Ok(ms) if ms > 0 => Ok(Duration::from_millis(ms)),
        _ => Err(NotifyError::Budget(text.to_owned())),
    }
}

/// The budget left before `deadline`, or a timeout when none is.
fn left(deadline: Instant) -> Result<Duration, NotifyError> {
    let now = Instant::now();
    if now >= deadline {
        return Err(NotifyError::Timeout);
    }
    Ok(deadline - now)
}

/// The HTTP/1.1 request carrying `line` to `addr`.
pub fn request(addr: SocketAddr, line: &str) -> Vec<u8> {
    let head = format!(
        "POST {NOTIFY_PATH} HTTP/1.1\r\nHost: {addr}\r\nContent-Type: {CONTENT_TYPE}\r\nContent-Length: {}\r\n\
         Connection: close\r\n\r\n",
        line.len()
    );
    let mut bytes = head.into_bytes();
    bytes.extend_from_slice(line.as_bytes());
    bytes
}

/// Posts `line` to `addr` within `budget` and returns the status code of a 2xx answer.
pub fn notify(addr: SocketAddr, line: &str, budget: Duration) -> Result<u16, NotifyError> {
    let deadline = Instant::now() + budget;
    let mut stream = TcpStream::connect_timeout(&addr, left(deadline)?)?;
    stream.set_write_timeout(Some(left(deadline)?))?;
    stream.write_all(&request(addr, line))?;
    let mut response = Vec::new();
    let mut chunk = [0_u8; RESPONSE_MAX];
    while !response.windows(LINE_END.len()).any(|w| w == LINE_END) && response.len() < RESPONSE_MAX {
        stream.set_read_timeout(Some(left(deadline)?))?;
        let read = stream.read(&mut chunk)?;
        if read == 0 {
            break;
        }
        response.extend_from_slice(&chunk[..read]);
    }
    status(&response)
}

/// The 2xx status code of `response`'s status line.
fn status(response: &[u8]) -> Result<u16, NotifyError> {
    let text = String::from_utf8_lossy(response);
    let line = text.lines().next().unwrap_or_default();
    let code = line
        .strip_prefix(HTTP_VERSION_PREFIX)
        .and_then(|rest| rest.split_whitespace().nth(1))
        .and_then(|code| code.parse::<u16>().ok());
    match code {
        Some(code) if SUCCESS.contains(&code) => Ok(code),
        _ => Err(NotifyError::Status(line.to_owned())),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_status_line_decides() {
        assert_eq!(status(b"HTTP/1.0 204 No Content\r\n").unwrap(), 204);
        assert!(status(b"HTTP/1.1 500 Oops\r\n").is_err());
        assert!(status(b"").is_err());
    }

    #[test]
    fn the_request_has_the_length_and_body() {
        let addr = address(None).unwrap();
        let text = String::from_utf8(request(addr, "{\"a\":1}\n")).unwrap();
        assert!(text.starts_with("POST /notify HTTP/1.1\r\n"));
        assert!(text.contains("Content-Length: 8\r\n"));
        assert!(text.ends_with("\r\n\r\n{\"a\":1}\n"));
        assert!(address(Some("nope")).is_err());
    }

    #[test]
    fn the_budget_override_is_positive_milliseconds() {
        assert_eq!(budget(None).unwrap(), NOTIFY_BUDGET);
        assert_eq!(budget(Some("")).unwrap(), NOTIFY_BUDGET);
        assert_eq!(budget(Some("5000")).unwrap(), Duration::from_secs(5));
        assert!(budget(Some("0")).is_err());
        assert!(budget(Some("soon")).is_err());
    }
}
