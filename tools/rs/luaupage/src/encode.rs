//! The cell encoding of flat numeric rows (`seoul_rows.py`'s "The encoding"): every row is numbers only, so a string
//! cell is a 1-based index into the page set's one strings list, de-duplicated in first-use order, with 0 for the
//! empty string; a boolean cell is 0 or 1. The page assembly interns strings in its fixed element order, so the list
//! and every index come out the same however the elements were built.

use std::collections::BTreeMap;

use crate::error::{Error, Result};
use crate::number::Number;
use crate::value::Value;

/// The index of the empty string, an optional string left out (`seoul_rows.NO_STRING`).
pub const NO_STRING: u32 = 0;
/// A false boolean cell (`seoul_rows.BOOL_FALSE`).
pub const BOOL_FALSE: i64 = 0;
/// A true boolean cell (`seoul_rows.BOOL_TRUE`).
pub const BOOL_TRUE: i64 = 1;

/// A boolean as its cell.
pub fn bool_cell(b: bool) -> Result<Number> {
    Number::int(if b { BOOL_TRUE } else { BOOL_FALSE })
}

/// The strings list: each distinct non-empty string once, in first-use order.
#[derive(Clone, Debug, Default)]
pub struct StringPool {
    /// The strings, in order; index i holds string i + 1.
    list: Vec<String>,
    /// Each string's 1-based index.
    index: BTreeMap<String, u32>,
}

impl StringPool {
    /// An empty pool.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// `s`'s 1-based index, adding it at the end when it is new; [`NO_STRING`] for the empty string. An error past
    /// `u32::MAX` strings.
    pub fn intern(&mut self, s: &str) -> Result<u32> {
        if s.is_empty() {
            return Ok(NO_STRING);
        }
        if let Some(&i) = self.index.get(s) {
            return Ok(i);
        }
        let i = u32::try_from(self.list.len() + 1).map_err(|_| Error::Unsupported {
            what: "a strings list past u32",
        })?;
        self.list.push(s.to_owned());
        self.index.insert(s.to_owned(), i);
        Ok(i)
    }

    /// `s`'s index as a cell.
    pub fn cell(&mut self, s: &str) -> Result<Number> {
        Number::int(i64::from(self.intern(s)?))
    }

    /// The string at a 1-based index (`None` for [`NO_STRING`] or past the end).
    #[must_use]
    pub fn get(&self, index: u32) -> Option<&str> {
        let i = usize::try_from(index.checked_sub(1)?).ok()?;
        self.list.get(i).map(String::as_str)
    }

    /// The number of strings.
    #[must_use]
    pub fn len(&self) -> usize {
        self.list.len()
    }

    /// Whether the pool has no strings.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.list.is_empty()
    }

    /// The strings list as a value.
    #[must_use]
    pub fn to_value(&self) -> Value {
        Value::List(self.list.iter().map(|s| Value::Str(s.clone())).collect())
    }
}
