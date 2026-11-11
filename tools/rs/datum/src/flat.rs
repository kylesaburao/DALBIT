//! A value as lines, one per leaf and container, each with its dotted path from a root name: the canonical text
//! the parity test compares with context_plan.py's values, and a readable dump of any datum value.
//!
//! A map or struct is a [`Leaf::Map`] line holding its keys, sorted, then its entries under `<path>.<key>`; a list,
//! tuple or array is a [`Leaf::List`] line holding its length, then its items under `<path>.<index>` from 0; an
//! struct field holding `None` has no line (an absent Python key); a unit enum variant is its (serde) name as a
//! string; a struct variant is a map holding its variant name under [`VARIANT_KEY`] and its fields. Lines come in
//! serde's order (a struct's fields in declaration order).

use std::fmt;

use serde::Serialize;
use serde::ser::{self, Impossible};

use crate::error::DatumError;

/// Joins a path's segments.
pub const PATH_SEPARATOR: char = '.';
/// The key a struct variant's map holds its variant name under (context_plan.py's crowns name theirs `kind`).
pub const VARIANT_KEY: &str = "kind";

/// A line's content.
#[derive(Debug, Clone, PartialEq)]
pub enum Leaf {
    /// A boolean.
    Bool(bool),
    /// An integer.
    Int(i128),
    /// A float.
    Float(f64),
    /// A string.
    Str(String),
    /// A unit, unit struct or `None` in a list.
    None,
    /// A list of this length.
    List(usize),
    /// A map with these keys, sorted.
    Map(Vec<String>),
}

/// One line: a path and what is there.
#[derive(Debug, Clone, PartialEq)]
pub struct Line {
    /// The dotted path from the root name.
    pub path: String,
    /// The content.
    pub leaf: Leaf,
}

/// `value`'s lines under the root name `root`.
pub fn flatten<T: Serialize + ?Sized>(root: &str, value: &T) -> Result<Vec<Line>, DatumError> {
    let mut out = Vec::new();
    value
        .serialize(Flat {
            path: root.to_owned(),
            out: &mut out,
        })
        .map_err(|e| DatumError::Flatten(e.0))?;
    Ok(out)
}

/// The serializer's error: a type the lines can't hold.
#[derive(Debug)]
pub struct FlatError(String);

impl fmt::Display for FlatError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for FlatError {}

impl ser::Error for FlatError {
    fn custom<T: fmt::Display>(msg: T) -> Self {
        Self(msg.to_string())
    }
}

fn unsupported(what: &str) -> FlatError {
    FlatError(format!("{what} has no line form"))
}

/// The serializer at one path.
struct Flat<'a> {
    path: String,
    out: &'a mut Vec<Line>,
}

impl<'a> Flat<'a> {
    fn leaf(self, leaf: Leaf) -> Result<(), FlatError> {
        self.out.push(Line { path: self.path, leaf });
        Ok(())
    }

    /// Opens a container: its line now (filled in by [`Compound::end`]), its children after.
    fn open(self, leaf: Leaf) -> Compound<'a> {
        let at = self.out.len();
        self.out.push(Line {
            path: self.path.clone(),
            leaf,
        });
        Compound {
            path: self.path,
            out: self.out,
            at,
            count: 0,
            keys: Vec::new(),
            key: None,
        }
    }
}

/// A container being written.
struct Compound<'a> {
    path: String,
    out: &'a mut Vec<Line>,
    at: usize,
    count: usize,
    keys: Vec<String>,
    key: Option<String>,
}

impl Compound<'_> {
    fn child(&mut self, segment: &str) -> Flat<'_> {
        Flat {
            path: format!("{}{PATH_SEPARATOR}{segment}", self.path),
            out: &mut *self.out,
        }
    }

    fn item<T: Serialize + ?Sized>(&mut self, value: &T) -> Result<(), FlatError> {
        let index = self.count.to_string();
        self.count += 1;
        value.serialize(self.child(&index))
    }

    fn entry<T: Serialize + ?Sized>(&mut self, key: &str, value: &T) -> Result<(), FlatError> {
        self.keys.push(key.to_owned());
        value.serialize(self.child(key))
    }

    /// A struct field: an entry, or nothing when it holds `None`.
    fn field<T: Serialize + ?Sized>(&mut self, key: &str, value: &T) -> Result<(), FlatError> {
        let before = self.out.len();
        self.entry(key, value)?;
        if self.out.len() == before + 1 && self.out.last().is_some_and(|l| l.leaf == Leaf::None) {
            self.out.pop();
            self.keys.pop();
        }
        Ok(())
    }

    fn end(mut self) -> Result<(), FlatError> {
        let line = self
            .out
            .get_mut(self.at)
            .ok_or_else(|| unsupported("a lost container"))?;
        line.leaf = match line.leaf {
            Leaf::List(_) => Leaf::List(self.count),
            _ => {
                self.keys.sort();
                Leaf::Map(std::mem::take(&mut self.keys))
            }
        };
        Ok(())
    }
}

/// Serializes a map key to its text (a string or a unit variant's name).
struct KeyText;

impl ser::Serializer for KeyText {
    type Ok = String;
    type Error = FlatError;
    type SerializeSeq = Impossible<String, FlatError>;
    type SerializeTuple = Impossible<String, FlatError>;
    type SerializeTupleStruct = Impossible<String, FlatError>;
    type SerializeTupleVariant = Impossible<String, FlatError>;
    type SerializeMap = Impossible<String, FlatError>;
    type SerializeStruct = Impossible<String, FlatError>;
    type SerializeStructVariant = Impossible<String, FlatError>;

    fn serialize_str(self, v: &str) -> Result<String, FlatError> {
        Ok(v.to_owned())
    }
    fn serialize_unit_variant(self, _: &'static str, _: u32, variant: &'static str) -> Result<String, FlatError> {
        Ok(variant.to_owned())
    }
    fn serialize_bool(self, _: bool) -> Result<String, FlatError> {
        Err(unsupported("a boolean key"))
    }
    fn serialize_i8(self, v: i8) -> Result<String, FlatError> {
        self.serialize_i64(i64::from(v))
    }
    fn serialize_i16(self, v: i16) -> Result<String, FlatError> {
        self.serialize_i64(i64::from(v))
    }
    fn serialize_i32(self, v: i32) -> Result<String, FlatError> {
        self.serialize_i64(i64::from(v))
    }
    fn serialize_u8(self, v: u8) -> Result<String, FlatError> {
        self.serialize_u64(u64::from(v))
    }
    fn serialize_u16(self, v: u16) -> Result<String, FlatError> {
        self.serialize_u64(u64::from(v))
    }
    fn serialize_u32(self, v: u32) -> Result<String, FlatError> {
        self.serialize_u64(u64::from(v))
    }
    fn serialize_f32(self, _: f32) -> Result<String, FlatError> {
        Err(unsupported("a float key"))
    }
    fn serialize_i64(self, v: i64) -> Result<String, FlatError> {
        Ok(v.to_string())
    }
    fn serialize_u64(self, v: u64) -> Result<String, FlatError> {
        Ok(v.to_string())
    }
    fn serialize_f64(self, _: f64) -> Result<String, FlatError> {
        Err(unsupported("a float key"))
    }
    fn serialize_char(self, v: char) -> Result<String, FlatError> {
        Ok(v.to_string())
    }
    fn serialize_bytes(self, _: &[u8]) -> Result<String, FlatError> {
        Err(unsupported("a bytes key"))
    }
    fn serialize_none(self) -> Result<String, FlatError> {
        Err(unsupported("a None key"))
    }
    fn serialize_some<T: Serialize + ?Sized>(self, v: &T) -> Result<String, FlatError> {
        v.serialize(self)
    }
    fn serialize_unit(self) -> Result<String, FlatError> {
        Err(unsupported("a unit key"))
    }
    fn serialize_unit_struct(self, _: &'static str) -> Result<String, FlatError> {
        Err(unsupported("a unit struct key"))
    }
    fn serialize_newtype_struct<T: Serialize + ?Sized>(self, _: &'static str, v: &T) -> Result<String, FlatError> {
        v.serialize(self)
    }
    fn serialize_newtype_variant<T: Serialize + ?Sized>(
        self,
        _: &'static str,
        _: u32,
        _: &'static str,
        _: &T,
    ) -> Result<String, FlatError> {
        Err(unsupported("a newtype variant key"))
    }
    fn serialize_seq(self, _: Option<usize>) -> Result<Self::SerializeSeq, FlatError> {
        Err(unsupported("a list key"))
    }
    fn serialize_tuple(self, _: usize) -> Result<Self::SerializeTuple, FlatError> {
        Err(unsupported("a tuple key"))
    }
    fn serialize_tuple_struct(self, _: &'static str, _: usize) -> Result<Self::SerializeTupleStruct, FlatError> {
        Err(unsupported("a tuple struct key"))
    }
    fn serialize_tuple_variant(
        self,
        _: &'static str,
        _: u32,
        _: &'static str,
        _: usize,
    ) -> Result<Self::SerializeTupleVariant, FlatError> {
        Err(unsupported("a tuple variant key"))
    }
    fn serialize_map(self, _: Option<usize>) -> Result<Self::SerializeMap, FlatError> {
        Err(unsupported("a map key"))
    }
    fn serialize_struct(self, _: &'static str, _: usize) -> Result<Self::SerializeStruct, FlatError> {
        Err(unsupported("a struct key"))
    }
    fn serialize_struct_variant(
        self,
        _: &'static str,
        _: u32,
        _: &'static str,
        _: usize,
    ) -> Result<Self::SerializeStructVariant, FlatError> {
        Err(unsupported("a struct variant key"))
    }
}

mod compound;
mod value;
