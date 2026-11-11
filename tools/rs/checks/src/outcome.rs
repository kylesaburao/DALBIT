//! [`Outcome`]: one check's result on one element, or on a pair of elements.

use crate::error::Error;
use crate::id::{CheckId, ElementId};
use crate::report::RESERVED_WORDS;

/// One check's result: which check, the element it looked at (and the other element, for a check between two), whether
/// it passed, and its message. The caller formats the message's numbers; the message is one line.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Outcome {
    /// The check.
    pub check: CheckId,
    /// The element checked.
    pub element: ElementId,
    /// The other element of a check between two (a clearance, an overlap), which an exception can name with
    /// [`Outcome::element`].
    pub partner: Option<ElementId>,
    /// Whether the check passed.
    pub passed: bool,
    /// What the check found, with its numbers.
    pub message: String,
}

impl Outcome {
    /// An outcome on one element. Fails if `message` holds a line break or a reserved word
    /// ([`crate::RESERVED_WORDS`]).
    pub fn new(check: CheckId, element: ElementId, passed: bool, message: &str) -> Result<Self, Error> {
        Ok(Self {
            check,
            element,
            partner: None,
            passed,
            message: line_text(message)?,
        })
    }

    /// An outcome between `element` and `partner`. Fails if `message` holds a line break or a reserved word.
    pub fn between(
        check: CheckId,
        element: ElementId,
        partner: ElementId,
        passed: bool,
        message: &str,
    ) -> Result<Self, Error> {
        Ok(Self {
            partner: Some(partner),
            ..Self::new(check, element, passed, message)?
        })
    }
}

/// The characters that would end a line early.
const LINE_BREAKS: [char; 2] = ['\n', '\r'];

/// `text` as an owned line, or an error if it holds a line break or a reserved word.
pub(crate) fn line_text(text: &str) -> Result<String, Error> {
    if text.contains(LINE_BREAKS) {
        return Err(Error::MultiLine { text: text.to_string() });
    }
    if let Some(word) = reserved_in(text) {
        return Err(Error::ReservedWord {
            text: text.to_string(),
            word,
        });
    }
    Ok(text.to_string())
}

/// The first reserved word `text` holds, anywhere in it (as `grep` matches).
pub(crate) fn reserved_in(text: &str) -> Option<&'static str> {
    RESERVED_WORDS.into_iter().find(|word| text.contains(word))
}
