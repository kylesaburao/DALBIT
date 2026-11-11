//! Kit's values as callers see them: [`Value`], tables as [`Table`] trees keyed by [`Key`], and the engine types
//! Kit builds statically ([`Color3`], [`Vector3`], [`EnumItem`]).

use std::collections::BTreeMap;
use std::fmt;

use crate::error::Place;

/// The most a `Color3.fromRGB` component is.
pub const RGB_MAX: f64 = 255.0;

/// A table key: a list index (an integral number) or a name (a string). Index keys sort before names.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord)]
pub enum Key {
    /// An integral number key, as a list's `1, 2, 3`.
    Index(i64),
    /// A string key.
    Name(String),
}

impl fmt::Display for Key {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        match self {
            Self::Index(i) => write!(f, "[{i}]"),
            Self::Name(n) => write!(f, ".{n}"),
        }
    }
}

/// A `Color3`, in Roblox's 0 to 1 components (`Color3.fromRGB(r, g, b)` is `r / 255` and so on).
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Color3 {
    /// Red.
    pub r: f64,
    /// Green.
    pub g: f64,
    /// Blue.
    pub b: f64,
}

impl Color3 {
    /// The colour of `Color3.fromRGB(r, g, b)`.
    pub fn from_rgb(r: f64, g: f64, b: f64) -> Self {
        Self {
            r: r / RGB_MAX,
            g: g / RGB_MAX,
            b: b / RGB_MAX,
        }
    }

    /// The components on the 0 to 255 scale, rounded to whole numbers, as `Color3.fromRGB` takes them; `None` when
    /// one falls outside 0 to 255.
    pub fn to_rgb8(&self) -> Option<[u8; 3]> {
        let byte = |c: f64| {
            let scaled = (c * RGB_MAX).round();
            (0.0..=RGB_MAX).contains(&scaled).then_some(scaled as u8)
        };
        Some([byte(self.r)?, byte(self.g)?, byte(self.b)?])
    }
}

/// A `Vector3`.
#[derive(Debug, Clone, Copy, PartialEq)]
pub struct Vector3 {
    /// X.
    pub x: f64,
    /// Y.
    pub y: f64,
    /// Z.
    pub z: f64,
}

/// An `Enum.<enum_type>.<name>` item.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct EnumItem {
    /// The enum, `Material` in `Enum.Material.Slate`.
    pub enum_type: String,
    /// The item, `Slate`.
    pub name: String,
}

/// A table as a tree: its entries by key.
#[derive(Debug, Clone, PartialEq, Default)]
pub struct Table {
    /// The entries.
    pub entries: BTreeMap<Key, Value>,
}

impl Table {
    /// The entry at `key`.
    pub fn get(&self, key: &Key) -> Option<&Value> {
        self.entries.get(key)
    }

    /// The entry named `name`.
    pub fn field(&self, name: &str) -> Option<&Value> {
        self.entries.get(&Key::Name(name.to_owned()))
    }

    /// The list part `1..n`: the values at indexes 1, 2, 3 ... up to the first missing one.
    pub fn list(&self) -> Vec<&Value> {
        (1..).map_while(|i| self.entries.get(&Key::Index(i))).collect()
    }

    /// Whether the table is exactly a list: indexes 1 to n and no other key.
    pub fn is_list(&self) -> bool {
        self.list().len() == self.entries.len()
    }
}

/// A Kit value.
#[derive(Debug, Clone, PartialEq)]
pub enum Value {
    /// A boolean.
    Bool(bool),
    /// A number.
    Number(f64),
    /// A string.
    Str(String),
    /// A `Color3`.
    Color3(Color3),
    /// A `Vector3`.
    Vector3(Vector3),
    /// An enum item.
    Enum(EnumItem),
    /// A table.
    Table(Table),
    /// A function, by where it is defined (its value is code, not data).
    Function(Place),
}

impl Value {
    /// The value's type in words.
    pub fn type_name(&self) -> &'static str {
        match self {
            Self::Bool(_) => "boolean",
            Self::Number(_) => "number",
            Self::Str(_) => "string",
            Self::Color3(_) => "Color3",
            Self::Vector3(_) => "Vector3",
            Self::Enum(_) => "EnumItem",
            Self::Table(_) => "table",
            Self::Function(_) => "function",
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn rgb_round_trips() {
        let c = Color3::from_rgb(214.0, 204.0, 186.0);
        assert_eq!(c.to_rgb8(), Some([214, 204, 186]));
        assert_eq!(Color3 { r: 2.0, g: 0.0, b: 0.0 }.to_rgb8(), None);
    }

    #[test]
    fn list_part_stops_at_a_gap() {
        let mut t = Table::default();
        for i in [1, 2, 4] {
            t.entries.insert(Key::Index(i), Value::Number(i as f64));
        }
        assert_eq!(t.list().len(), 2);
        assert!(!t.is_list());
    }
}
