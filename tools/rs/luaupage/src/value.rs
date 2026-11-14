//! The value model: a Luau value tree as a page holds it.
//!
//! - [`Value`]: `nil`, a boolean, a [`Number`], a string, a list, a [`Map`] (string keys in their written order), a
//!   list of flat numeric rows ([`Value::Rows`], the compact form of the row tables), or an [`Expr`] (a local, a
//!   `require`, the paging join, or the rebasing join's calls), which only a page's own text gives meaning to.
//! - Every empty table is the same value (`{}` can't say whether it was a list or a map); [`Value::Rows`] and a
//!   [`Value::List`] of flat numeric lists are the same value too. Equality ([`PartialEq`]) follows that, and numbers
//!   compare by value ([`Number`]'s equality).

use std::collections::BTreeMap;

use crate::error::{Error, Result};
use crate::number::Number;

/// One flat numeric row.
pub type Row = Vec<Number>;

/// A Luau value.
#[derive(Clone, Debug)]
pub enum Value {
    /// `nil`.
    Nil,
    /// `true` or `false`.
    Bool(bool),
    /// A number.
    Number(Number),
    /// A string.
    Str(String),
    /// A list (`{ a, b }`).
    List(Vec<Value>),
    /// A map with string keys, in order.
    Map(Map),
    /// A list of flat numeric rows.
    Rows(Vec<Row>),
    /// An expression the page's text resolves.
    Expr(Expr),
}

/// An expression: what a page's text names rather than holds.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Expr {
    /// A local of the page.
    Local(String),
    /// `require("<path>")`.
    Require(String),
    /// The paging join over page slices, `join({ Page1.Key, Page2.Key })`.
    Join(Vec<Slice>),
    /// The rebasing join of one row list over self-contained pages, `rejoin("Key")` ([`crate::rejoin`]).
    Rejoin(String),
    /// The self-contained pages' Strings joined, `joinStrings()` ([`crate::rejoin`]).
    JoinStrings,
    /// An element's row in a joined list, `anchor("<element id>", "<list>", <index>)` ([`crate::rejoin`]).
    Anchor(Anchor),
}

/// A row named by its element: row `index` (from 1) of element `element`'s rows in list `list`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Anchor {
    /// The element's id, as its Elements row names it.
    pub element: String,
    /// The list.
    pub list: String,
    /// The row, from 1, among the element's rows of the list.
    pub index: i64,
}

/// One page's slice of a row list: `<local>.<key>`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Slice {
    /// The page's local.
    pub local: String,
    /// The row list's key.
    pub key: String,
}

/// A map: string keys, unique, kept in the order given.
#[derive(Clone, Debug, Default)]
pub struct Map {
    /// The entries, in order.
    entries: Vec<(String, Value)>,
    /// Each key's index in `entries`.
    index: BTreeMap<String, usize>,
}

impl Map {
    /// An empty map.
    #[must_use]
    pub fn new() -> Self {
        Self::default()
    }

    /// Adds `key` at the end; an error when the map already has it.
    pub fn insert(&mut self, key: impl Into<String>, value: Value) -> Result<()> {
        let key = key.into();
        if self.index.contains_key(&key) {
            return Err(Error::DuplicateKey { key });
        }
        self.index.insert(key.clone(), self.entries.len());
        self.entries.push((key, value));
        Ok(())
    }

    /// Builds a map from entries in order; an error on a repeated key.
    pub fn from_entries(entries: impl IntoIterator<Item = (String, Value)>) -> Result<Self> {
        let mut map = Self::new();
        for (k, v) in entries {
            map.insert(k, v)?;
        }
        Ok(map)
    }

    /// The value at `key`.
    #[must_use]
    pub fn get(&self, key: &str) -> Option<&Value> {
        self.index.get(key).and_then(|&i| self.entries.get(i)).map(|(_, v)| v)
    }

    /// The value at `key`, to change in place.
    pub fn get_mut(&mut self, key: &str) -> Option<&mut Value> {
        let i = *self.index.get(key)?;
        self.entries.get_mut(i).map(|(_, v)| v)
    }

    /// The entries in order.
    pub fn iter(&self) -> impl Iterator<Item = (&str, &Value)> {
        self.entries.iter().map(|(k, v)| (k.as_str(), v))
    }

    /// The entries in order, to change their values in place.
    pub fn iter_mut(&mut self) -> impl Iterator<Item = (&str, &mut Value)> {
        self.entries.iter_mut().map(|(k, v)| (k.as_str(), v))
    }

    /// The keys in order.
    pub fn keys(&self) -> impl Iterator<Item = &str> {
        self.entries.iter().map(|(k, _)| k.as_str())
    }

    /// The number of entries.
    #[must_use]
    pub fn len(&self) -> usize {
        self.entries.len()
    }

    /// Whether the map has no entries.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.entries.is_empty()
    }

    /// The entries in order, by value.
    #[must_use]
    pub fn into_entries(self) -> Vec<(String, Value)> {
        self.entries
    }
}

impl PartialEq for Map {
    /// Maps are equal when they hold the same keys in the same order with equal values.
    fn eq(&self, other: &Self) -> bool {
        self.entries == other.entries
    }
}

impl Value {
    /// A string value.
    pub fn str(s: impl Into<String>) -> Self {
        Self::Str(s.into())
    }

    /// Whether the value is a table (a list, map or rows, empty or not); an expression isn't.
    #[must_use]
    pub fn is_table(&self) -> bool {
        matches!(self, Self::List(_) | Self::Map(_) | Self::Rows(_))
    }

    /// Whether the value is an empty table.
    #[must_use]
    pub fn is_empty_table(&self) -> bool {
        match self {
            Self::List(v) => v.is_empty(),
            Self::Map(m) => m.is_empty(),
            Self::Rows(r) => r.is_empty(),
            _ => false,
        }
    }

    /// The value as a map, when it is one.
    #[must_use]
    pub fn as_map(&self) -> Option<&Map> {
        match self {
            Self::Map(m) => Some(m),
            _ => None,
        }
    }

    /// The number of entries of a list, rows or map (0 for anything else).
    #[must_use]
    pub fn len(&self) -> usize {
        match self {
            Self::List(v) => v.len(),
            Self::Map(m) => m.len(),
            Self::Rows(r) => r.len(),
            _ => 0,
        }
    }

    /// Whether [`Value::len`] is 0.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    /// The flat numeric rows of a [`Value::Rows`], or of a list whose every entry is a flat numeric list (an empty
    /// table is no rows); `None` for anything else.
    #[must_use]
    pub fn to_rows(&self) -> Option<Vec<Row>> {
        match self {
            Self::Rows(r) => Some(r.clone()),
            Self::Map(m) if m.is_empty() => Some(Vec::new()),
            Self::List(items) => items.iter().map(numeric_row).collect(),
            _ => None,
        }
    }
}

/// A flat numeric list as a row (`None` for anything else).
fn numeric_row(v: &Value) -> Option<Row> {
    match v {
        Value::List(items) => items
            .iter()
            .map(|x| match x {
                Value::Number(n) => Some(*n),
                _ => None,
            })
            .collect(),
        _ => None,
    }
}

/// Whether a list of values is a flat numeric list equal to `row`.
fn numbers_eq(items: &[Value], row: &[Number]) -> bool {
    items.len() == row.len()
        && items
            .iter()
            .zip(row)
            .all(|(v, n)| matches!(v, Value::Number(m) if m == n))
}

/// Whether a list of values equals a list of rows, entry by entry.
fn list_eq_rows(items: &[Value], rows: &[Row]) -> bool {
    items.len() == rows.len()
        && items.iter().zip(rows).all(|(v, row)| match v {
            Value::List(numbers) => numbers_eq(numbers, row),
            _ => false,
        })
}

impl PartialEq for Value {
    fn eq(&self, other: &Self) -> bool {
        if self.is_empty_table() || other.is_empty_table() {
            return self.is_empty_table() && other.is_empty_table();
        }
        match (self, other) {
            (Self::Nil, Self::Nil) => true,
            (Self::Bool(a), Self::Bool(b)) => a == b,
            (Self::Number(a), Self::Number(b)) => a == b,
            (Self::Str(a), Self::Str(b)) => a == b,
            (Self::List(a), Self::List(b)) => a == b,
            (Self::Map(a), Self::Map(b)) => a == b,
            (Self::Rows(a), Self::Rows(b)) => a == b,
            (Self::List(a), Self::Rows(b)) | (Self::Rows(b), Self::List(a)) => list_eq_rows(a, b),
            (Self::Expr(a), Self::Expr(b)) => a == b,
            _ => false,
        }
    }
}
