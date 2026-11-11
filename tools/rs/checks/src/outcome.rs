//! [`Outcome`]: one check's result on one element, or on a pair of elements.

use crate::error::Error;
use crate::id::{CheckId, ElementId};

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
    /// An outcome on one element. Fails if `message` holds a line break.
    pub fn new(check: CheckId, element: ElementId, passed: bool, message: &str) -> Result<Self, Error> {
        Ok(Self {
            check,
            element,
            partner: None,
            passed,
            message: one_line(message)?,
        })
    }

    /// An outcome between `element` and `partner`. Fails if `message` holds a line break.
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

/// `text` as an owned line, or an error if it holds a line break.
pub(crate) fn one_line(text: &str) -> Result<String, Error> {
    if text.contains(LINE_BREAKS) {
        return Err(Error::MultiLine { text: text.to_string() });
    }
    Ok(text.to_string())
}
