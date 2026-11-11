//! What each value of a check-in may hold (the contract's "Writer and sequence" and "The line"). Every check returns
//! the value or a usage error naming it.

use crate::error::McheckError;

/// The longest writer name.
pub const WRITER_MAX: usize = 64;
/// The longest task name.
pub const TASK_MAX: usize = 128;
/// The names a writer may not take: they name folders, not files.
const RESERVED_WRITERS: [&str; 2] = [".", ".."];
/// Punctuation a writer name may hold besides ASCII letters and digits.
const WRITER_PUNCTUATION: &str = "._-";
/// Punctuation a task name (and a needs-user id) may hold besides ASCII letters and digits.
const TASK_PUNCTUATION: &str = "._:/-";
/// The characters a one-line text may not hold.
const LINE_BREAKS: [char; 2] = ['\n', '\r'];
/// The shortest and longest sha `done --sha` takes (an abbreviated or a full sha-256 object name).
const SHA_MIN: usize = 4;
const SHA_MAX: usize = 64;

/// True when `text` is 1 to `max` characters, each an ASCII letter or digit or one of `punctuation`.
fn is_name(text: &str, max: usize, punctuation: &str) -> bool {
    !text.is_empty()
        && text.len() <= max
        && text
            .chars()
            .all(|c| c.is_ascii_alphanumeric() || punctuation.contains(c))
}

/// A writer name: `[A-Za-z0-9._-]`, 1 to [`WRITER_MAX`] characters. `what` names its source in the error.
pub fn writer(text: &str, what: &str) -> Result<String, McheckError> {
    if is_writer(text) {
        Ok(text.to_owned())
    } else {
        Err(McheckError::Usage(format!(
            "{what} {text:?} is not a writer name ([A-Za-z0-9._-], 1 to {WRITER_MAX} characters, not . or ..)"
        )))
    }
}

/// True when `text` is a writer name (and not `.` or `..`).
pub fn is_writer(text: &str) -> bool {
    is_name(text, WRITER_MAX, WRITER_PUNCTUATION) && !RESERVED_WRITERS.contains(&text)
}

/// A task name, or a needs-user id: `[A-Za-z0-9._:/-]`, 1 to [`TASK_MAX`] characters.
pub fn task(text: &str, what: &str) -> Result<String, McheckError> {
    if is_name(text, TASK_MAX, TASK_PUNCTUATION) {
        Ok(text.to_owned())
    } else {
        Err(McheckError::Usage(format!(
            "{what} {text:?} is not a task name ([A-Za-z0-9._:/-], 1 to {TASK_MAX} characters)"
        )))
    }
}

/// A one-line text: non-empty and without a line break (any other UTF-8 is kept and escaped in the line).
pub fn text(value: &str, what: &str) -> Result<String, McheckError> {
    if value.is_empty() {
        return Err(McheckError::Usage(format!("{what} is empty")));
    }
    if value.contains(LINE_BREAKS) {
        return Err(McheckError::Usage(format!(
            "{what} holds a line break; a text is one line"
        )));
    }
    Ok(value.to_owned())
}

/// A commit sha: [`SHA_MIN`] to [`SHA_MAX`] hex digits.
pub fn sha(value: &str) -> Result<String, McheckError> {
    let hex = value.chars().all(|c| c.is_ascii_hexdigit());
    if hex && (SHA_MIN..=SHA_MAX).contains(&value.len()) {
        Ok(value.to_owned())
    } else {
        Err(McheckError::Usage(format!(
            "--sha {value:?} is not a sha ({SHA_MIN} to {SHA_MAX} hex digits)"
        )))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn names_hold_only_their_characters_and_lengths() {
        assert!(writer("b4", "w").is_ok());
        assert!(writer("run_suites.x-1", "w").is_ok());
        assert!(writer("a/b", "w").is_err());
        assert!(writer(".", "w").is_err());
        assert!(writer("..", "w").is_err());
        assert!(writer("a.b", "w").is_ok());
        assert!(writer("", "w").is_err());
        assert!(writer(&"a".repeat(WRITER_MAX + 1), "w").is_err());
        assert!(task("63/mcheck:core", "t").is_ok());
        assert!(task("has space", "t").is_err());
        assert!(task(&"a".repeat(TASK_MAX + 1), "t").is_err());
    }

    #[test]
    fn a_text_is_one_nonempty_line() {
        assert!(text("waiting on b5 (ok) \"quoted\"", "t").is_ok());
        assert!(text("two\nlines", "t").is_err());
        assert!(text("carriage\rreturn", "t").is_err());
        assert!(text("", "t").is_err());
    }

    #[test]
    fn a_sha_is_hex() {
        assert!(sha("00a901f6a").is_ok());
        assert!(sha("main").is_err());
        assert!(sha("abc").is_err());
    }
}
