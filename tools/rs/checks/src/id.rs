//! The two names a check line carries: a [`CheckId`] (which check) and an [`ElementId`] (what it checked). Both are
//! validated on construction, so a line, a tier table entry and an exception always split into the same fields.

use std::fmt;

use crate::error::Error;

/// The characters of a check id's segments: lower-case letters, digits, the underscore and the hyphen (the user's check
/// review names checks both ways, `roof.spring-edge-plate` and `stadium.fork_runs_venue`, and the ids are kept verbatim).
pub const CHECK_ID_CHARS: &str = "abcdefghijklmnopqrstuvwxyz0123456789_-";
/// The separator between a check id's segments.
pub const CHECK_ID_SEPARATOR: char = '.';
/// The fewest segments a check id has: the tool, then at least the check's name.
pub const CHECK_ID_MIN_SEGMENTS: usize = 2;
/// The characters an element id may not hold besides whitespace: `#` starts a tier table comment and `:` ends a
/// line's element field.
pub const ELEMENT_ID_FORBIDDEN: &str = "#:";

/// A check's stable id: dotted segments of [`CHECK_ID_CHARS`], at least [`CHECK_ID_MIN_SEGMENTS`] of them, for
/// example `tool.section.part.clear_of_fills` or `roof.spring-edge-plate`.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct CheckId(String);

impl CheckId {
    /// Validates `id`. A segment is non-empty and holds only [`CHECK_ID_CHARS`].
    pub fn new(id: &str) -> Result<Self, Error> {
        let invalid = |reason| Error::CheckId {
            id: id.to_string(),
            reason,
        };
        let segments: Vec<&str> = id.split(CHECK_ID_SEPARATOR).collect();
        if segments.len() < CHECK_ID_MIN_SEGMENTS {
            return Err(invalid("too few dotted segments"));
        }
        if segments.iter().any(|s| s.is_empty()) {
            return Err(invalid("an empty segment"));
        }
        if !id
            .chars()
            .all(|c| c == CHECK_ID_SEPARATOR || CHECK_ID_CHARS.contains(c))
        {
            return Err(invalid(
                "a character outside lower-case letters, digits, '_', '-' and '.'",
            ));
        }
        Ok(Self(id.to_string()))
    }

    /// The id's text.
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl fmt::Display for CheckId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

/// The id of the element a check looked at, for example `tool.section.kind.key`: non-empty, with no whitespace, none
/// of [`ELEMENT_ID_FORBIDDEN`] and no reserved word ([`crate::RESERVED_WORDS`]). Its form is otherwise the
/// generator's.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash)]
pub struct ElementId(String);

impl ElementId {
    /// Validates `id`.
    pub fn new(id: &str) -> Result<Self, Error> {
        let invalid = |reason| Error::ElementId {
            id: id.to_string(),
            reason,
        };
        if id.is_empty() {
            return Err(invalid("empty"));
        }
        if id.chars().any(char::is_whitespace) {
            return Err(invalid("holds whitespace"));
        }
        if id.chars().any(|c| ELEMENT_ID_FORBIDDEN.contains(c)) {
            return Err(invalid("holds '#' or ':'"));
        }
        if crate::outcome::reserved_in(id).is_some() {
            return Err(invalid("holds a reserved word (FAIL or WARN)"));
        }
        Ok(Self(id.to_string()))
    }

    /// The id's text.
    pub fn as_str(&self) -> &str {
        &self.0
    }
}

impl fmt::Display for ElementId {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn check_ids() {
        assert!(CheckId::new("tool.section.part.clear_of_fills").is_ok());
        assert!(CheckId::new("tool.a2").is_ok());
        assert!(CheckId::new("roof.spring-edge-plate").is_ok());
        assert!(CheckId::new("tool.x-y_z").is_ok());
        for bad in [
            "", "tool", "tool..x", ".tool.x", "tool.x.", "Tool.x", "tool.x+y", "tool.x y", "tool.x#y",
        ] {
            assert!(CheckId::new(bad).is_err(), "{bad:?}");
        }
    }

    #[test]
    fn element_ids() {
        assert!(ElementId::new("tool.section.kind.key031").is_ok());
        assert!(ElementId::new("Lobe-2/run_31").is_ok());
        for bad in ["", "a b", "a\tb", "a#b", "a:b"] {
            assert!(ElementId::new(bad).is_err(), "{bad:?}");
        }
    }
}
