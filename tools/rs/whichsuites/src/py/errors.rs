//! The text CPython 3.9 gives the exceptions the tool reports: `repr` of a str, of bytes and of an OSError or a
//! UnicodeDecodeError, and `str` of an OSError with its file name. Also the strict UTF-8 read whose failure is that
//! UnicodeDecodeError.

use std::io;

use super::text::universal_newlines;

/// Python's errno classes for the OS errors these reads meet.
const ERRNO_CLASSES: [(i32, &str); 4] = [
    (2, "FileNotFoundError"),
    (13, "PermissionError"),
    (20, "NotADirectoryError"),
    (21, "IsADirectoryError"),
];
/// The class of any other OS error.
const OS_ERROR: &str = "OSError";
/// What Rust appends to an OS error's text.
const OS_ERROR_SUFFIX: &str = " (os error ";
/// The codec named in a decode error.
const CODEC: &str = "utf-8";
/// A decode error's reason for a byte that can't start a character.
const INVALID_START: &str = "invalid start byte";
/// A decode error's reason for a bad byte after a valid start.
const INVALID_CONTINUATION: &str = "invalid continuation byte";
/// A decode error's reason for a character cut off by the end.
const UNEXPECTED_END: &str = "unexpected end of data";
/// The highest byte a printable ASCII character has in a bytes repr.
const PRINTABLE_LAST: u8 = 0x7e;
/// The first printable ASCII byte.
const PRINTABLE_FIRST: u8 = 0x20;

/// The errno and strerror of an OS error, as Python takes them.
fn errno_and_message(error: &io::Error) -> Option<(i32, String)> {
    let code = error.raw_os_error()?;
    let text = io::Error::from_raw_os_error(code).to_string();
    Some((code, text.split(OS_ERROR_SUFFIX).next().unwrap_or_default().to_owned()))
}

/// The `repr` Python gives an OSError, e.g. `FileNotFoundError(2, 'No such file or directory')`.
pub fn os_error_repr(error: &io::Error) -> String {
    match errno_and_message(error) {
        Some((code, message)) => {
            let class = ERRNO_CLASSES
                .iter()
                .find(|(n, _)| *n == code)
                .map_or(OS_ERROR, |(_, c)| c);
            format!("{class}({code}, {})", str_repr(&message))
        }
        None => format!("{OS_ERROR}({})", str_repr(&error.to_string())),
    }
}

/// The `str` Python gives an OSError raised by `open(path)`: `[Errno 13] Permission denied: '/path'`.
pub fn os_error_str(error: &io::Error, path: &str) -> String {
    match errno_and_message(error) {
        Some((code, message)) => format!("[Errno {code}] {message}: {}", str_repr(path)),
        None => error.to_string(),
    }
}

fn push_escaped(out: &mut String, c: char, quote: char) {
    match c {
        '\\' => out.push_str("\\\\"),
        '\n' => out.push_str("\\n"),
        '\r' => out.push_str("\\r"),
        '\t' => out.push_str("\\t"),
        c if c == quote => {
            out.push('\\');
            out.push(c);
        }
        c => out.push(c),
    }
}

fn quote_for(has_single: bool, has_double: bool) -> char {
    if has_single && !has_double { '"' } else { '\'' }
}

/// Python's `repr` of a str: single quotes unless it holds one and no double quote.
pub fn str_repr(text: &str) -> String {
    let quote = quote_for(text.contains('\''), text.contains('"'));
    let mut out = String::with_capacity(text.len() + 2);
    out.push(quote);
    for c in text.chars() {
        push_escaped(&mut out, c, quote);
    }
    out.push(quote);
    out
}

/// Python's `repr` of bytes: `b'...'`, with `\xhh` for anything but printable ASCII.
pub fn bytes_repr(bytes: &[u8]) -> String {
    let quote = quote_for(bytes.contains(&b'\''), bytes.contains(&b'"'));
    let mut out = format!("b{quote}");
    for &b in bytes {
        if (PRINTABLE_FIRST..=PRINTABLE_LAST).contains(&b) || matches!(b, b'\n' | b'\r' | b'\t') {
            push_escaped(&mut out, char::from(b), quote);
        } else {
            out.push_str(&format!("\\x{b:02x}"));
        }
    }
    out.push(quote);
    out
}

/// Whether a byte can start a UTF-8 character.
fn starts_a_character(b: u8) -> bool {
    matches!(b, 0x00..=0x7f | 0xc2..=0xf4)
}

/// `bytes.decode("utf-8")` then universal newlines (a strict text-mode read), or the repr of the
/// UnicodeDecodeError Python raises.
pub fn decode_strict(bytes: Vec<u8>) -> Result<String, String> {
    match String::from_utf8(bytes) {
        Ok(text) => Ok(universal_newlines(&text)),
        Err(error) => {
            let bytes = error.as_bytes();
            let start = error.utf8_error().valid_up_to();
            let (end, reason) = match error.utf8_error().error_len() {
                None => (bytes.len(), UNEXPECTED_END),
                Some(len) if !starts_a_character(bytes[start]) => (start + len, INVALID_START),
                Some(len) => (start + len, INVALID_CONTINUATION),
            };
            Err(format!(
                "UnicodeDecodeError({}, {}, {start}, {end}, {})",
                str_repr(CODEC),
                bytes_repr(bytes),
                str_repr(reason)
            ))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Values from CPython 3.9.
    #[test]
    fn matches_python() {
        assert_eq!(str_repr("it's"), "\"it's\"");
        assert_eq!(str_repr("a'b\"c"), "'a\\'b\"c'");
        assert_eq!(bytes_repr(b"{\xff\n'"), "b\"{\\xff\\n'\"");
        assert_eq!(
            decode_strict(b"ab\xff".to_vec()).unwrap_err(),
            "UnicodeDecodeError('utf-8', b'ab\\xff', 2, 3, 'invalid start byte')"
        );
        assert_eq!(
            decode_strict(b"\xe4\x41".to_vec()).unwrap_err(),
            "UnicodeDecodeError('utf-8', b'\\xe4A', 0, 1, 'invalid continuation byte')"
        );
        assert_eq!(
            decode_strict(b"a\xe4\xb8".to_vec()).unwrap_err(),
            "UnicodeDecodeError('utf-8', b'a\\xe4\\xb8', 1, 3, 'unexpected end of data')"
        );
        let missing = io::Error::from_raw_os_error(2);
        assert_eq!(
            os_error_repr(&missing),
            "FileNotFoundError(2, 'No such file or directory')"
        );
        assert_eq!(
            os_error_str(&missing, "/x"),
            "[Errno 2] No such file or directory: '/x'"
        );
    }
}
