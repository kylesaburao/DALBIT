//! The row cells' value types: [`Shape`], [`Flags`], [`Finish`], [`Stream`], [`AttrValue`] and [`Ref`], and the serde
//! form of lattice numbers (integer thousandths), so rows serialise without geom's own serde.

use std::fmt;

use geom::Milli;
use serde::{Deserialize, Serialize};

use crate::element::ElementId;
use crate::rows::names::{
    ATTR_KIND_BOOLEAN, ATTR_KIND_CFRAME, ATTR_KIND_COLOR3, ATTR_KIND_NUMBER, ATTR_KIND_STRING, ATTR_SCALAR_LEN,
    COLOR3_LEN, FINISH_KIT, FINISH_KIT_SEP, FINISH_PREFIXES, FINISH_TONE_SEP, FLAGS, PIVOT_LEN, SHAPE_BALL, SHAPE_BOX,
    SHAPE_CYL, SHAPE_RING, SHAPE_WEDGE, STREAM_ATOMIC, STREAM_DEFAULT, STREAM_NONATOMIC, STREAM_PERSISTENT,
};

/// Lattice numbers as their integer thousandths, for `#[serde(with = ...)]`.
pub mod milli {
    use geom::Milli;
    use serde::{Deserialize, Deserializer, Serializer};

    /// A lattice number as its count.
    pub fn serialize<S: Serializer>(v: &Milli, s: S) -> Result<S::Ok, S::Error> {
        s.serialize_i64(v.0)
    }

    /// A count as a lattice number.
    pub fn deserialize<'de, D: Deserializer<'de>>(d: D) -> Result<Milli, D::Error> {
        i64::deserialize(d).map(Milli)
    }
}

/// Arrays of lattice numbers as their counts, for `#[serde(with = ...)]`.
pub mod milli_array {
    use geom::Milli;
    use serde::de::Error;
    use serde::{Deserialize, Deserializer, Serialize, Serializer};

    /// The counts.
    pub fn serialize<S: Serializer, const N: usize>(v: &[Milli; N], s: S) -> Result<S::Ok, S::Error> {
        v.iter().map(|m| m.0).collect::<Vec<i64>>().serialize(s)
    }

    /// An array from its counts; an error for another length.
    pub fn deserialize<'de, D: Deserializer<'de>, const N: usize>(d: D) -> Result<[Milli; N], D::Error> {
        let v = Vec::<i64>::deserialize(d)?;
        let len = v.len();
        let arr: [i64; N] = v
            .try_into()
            .map_err(|_| D::Error::custom(format!("{len} lattice numbers, not {N}")))?;
        Ok(arr.map(Milli))
    }
}

/// A part's shape (`SHAPE_*`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum Shape {
    /// `box`.
    Box,
    /// `wedge`: Roblox's WedgePart.
    Wedge,
    /// `cyl`: Roblox's cylinder, axis along local x.
    Cyl,
    /// `ball`.
    Ball,
    /// `ring`: a cylinder along local x less its bore (`SHAPE_RING`).
    Ring,
}

impl Shape {
    /// Every shape.
    pub const ALL: [Self; 5] = [Self::Box, Self::Wedge, Self::Cyl, Self::Ball, Self::Ring];

    /// Its name.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Box => SHAPE_BOX,
            Self::Wedge => SHAPE_WEDGE,
            Self::Cyl => SHAPE_CYL,
            Self::Ball => SHAPE_BALL,
            Self::Ring => SHAPE_RING,
        }
    }

    /// The shape of a name.
    #[must_use]
    pub fn parse(name: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|s| s.name() == name)
    }
}

/// A model's stream mode (`STREAM_*`).
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum Stream {
    /// `atomic`, the writer's default.
    Atomic,
    /// `persistent`.
    Persistent,
    /// `default`.
    Default,
    /// `nonatomic`.
    Nonatomic,
}

impl Stream {
    /// Its name.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::Atomic => STREAM_ATOMIC,
            Self::Persistent => STREAM_PERSISTENT,
            Self::Default => STREAM_DEFAULT,
            Self::Nonatomic => STREAM_NONATOMIC,
        }
    }

    /// The stream of a name.
    #[must_use]
    pub fn parse(name: &str) -> Option<Self> {
        [Self::Atomic, Self::Persistent, Self::Default, Self::Nonatomic]
            .into_iter()
            .find(|s| s.name() == name)
    }
}

/// A part's flags: distinct letters of `FLAGS`, in the order given (the order is the string the page holds).
#[derive(Clone, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct Flags(String);

impl Flags {
    /// The flags of a string; `None` unless every letter is one of `FLAGS`, none repeated.
    #[must_use]
    pub fn parse(text: &str) -> Option<Self> {
        let ok = text.chars().all(|c| FLAGS.contains(&c)) && text.char_indices().all(|(i, c)| !text[..i].contains(c));
        ok.then(|| Self(text.to_owned()))
    }

    /// The letters.
    #[must_use]
    pub fn as_str(&self) -> &str {
        &self.0
    }

    /// Whether it holds a flag.
    #[must_use]
    pub fn has(&self, flag: char) -> bool {
        self.0.contains(flag)
    }

    /// The flags with `flag` added at the end, when it isn't there (`structural_all`'s `+= FLAG_STRUCTURAL`).
    #[must_use]
    pub fn with(&self, flag: char) -> Self {
        if self.has(flag) || !FLAGS.contains(&flag) {
            return self.clone();
        }
        let mut s = self.0.clone();
        s.push(flag);
        Self(s)
    }
}

/// A finish key (`seoul_rows.is_finish`): `P:<entry>`, `F:<entry>` or `K:<table>.<entry>`, each optionally followed
/// by `@<signed integer>`, the tone step.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct Finish(String);

impl Finish {
    /// The finish of a key; `None` unless it is one (`is_finish`).
    #[must_use]
    pub fn parse(key: &str) -> Option<Self> {
        is_finish(key).then(|| Self(key.to_owned()))
    }

    /// The key.
    #[must_use]
    pub fn as_str(&self) -> &str {
        &self.0
    }

    /// The key without its tone step.
    #[must_use]
    pub fn swatch(&self) -> &str {
        self.0.split_once(FINISH_TONE_SEP).map_or(self.0.as_str(), |(k, _)| k)
    }

    /// The tone step, when the key has one.
    #[must_use]
    pub fn tone(&self) -> Option<i64> {
        self.0.split_once(FINISH_TONE_SEP).and_then(|(_, t)| t.parse().ok())
    }
}

impl fmt::Display for Finish {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

/// `seoul_rows.is_finish`.
#[must_use]
pub fn is_finish(v: &str) -> bool {
    let (key, step) = match v.split_once(FINISH_TONE_SEP) {
        Some((k, s)) => (k, Some(s)),
        None => (v, None),
    };
    if let Some(step) = step {
        let digits = step.strip_prefix('-').unwrap_or(step);
        if digits.is_empty() || !digits.bytes().all(|b| b.is_ascii_digit()) {
            return false;
        }
    }
    for p in FINISH_PREFIXES {
        if let Some(rest) = key.strip_prefix(p) {
            if p == FINISH_KIT {
                return match rest.split_once(FINISH_KIT_SEP) {
                    Some((table, entry)) => !table.is_empty() && !entry.is_empty() && !entry.contains(FINISH_KIT_SEP),
                    None => false,
                };
            }
            return !rest.is_empty();
        }
    }
    false
}

/// A CFrame value {x, y, z, yaw, pitch, roll}: plan studs (z above the street) and degrees, composed as a part's frame
/// is (`docs/detail-notes/seoul/rows.md` "The exact transform"); a Models row's pivots and a CFrame attribute hold one.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub struct CFrame(#[serde(with = "milli_array")] pub [Milli; PIVOT_LEN]);

/// An attribute's value (`ATTR_KIND_*`).
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum AttrValue {
    /// A number.
    Number(#[serde(with = "milli")] Milli),
    /// A string.
    Str(String),
    /// A boolean.
    Bool(bool),
    /// A CFrame ([`ATTR_KIND_CFRAME`]).
    CFrame(CFrame),
    /// A Color3 as its red, green and blue on the 0 to 255 scale, as `Color3.fromRGB` takes them and Kit's swatches
    /// give them ([`ATTR_KIND_COLOR3`]).
    Color3([u8; COLOR3_LEN]),
}

impl AttrValue {
    /// Its kind's code (`ATTR_KIND_*`).
    #[must_use]
    pub fn kind(&self) -> i64 {
        match self {
            Self::Number(_) => ATTR_KIND_NUMBER,
            Self::Str(_) => ATTR_KIND_STRING,
            Self::Bool(_) => ATTR_KIND_BOOLEAN,
            Self::CFrame(_) => ATTR_KIND_CFRAME,
            Self::Color3(_) => ATTR_KIND_COLOR3,
        }
    }
}

/// The value cells an attribute of kind `kind` encodes to after its kind cell; `None` for a code that names no kind.
#[must_use]
pub fn attr_value_len(kind: i64) -> Option<usize> {
    match kind {
        ATTR_KIND_NUMBER | ATTR_KIND_STRING | ATTR_KIND_BOOLEAN => Some(ATTR_SCALAR_LEN),
        ATTR_KIND_CFRAME => Some(PIVOT_LEN),
        ATTR_KIND_COLOR3 => Some(COLOR3_LEN),
        _ => None,
    }
}

/// A reference from one row to another: none (a part's model 0, the section's own model), a row of the same element
/// by its 1-based index, or a row of another element. Page assembly turns each into the global index.
#[derive(Clone, Debug, Default, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum Ref {
    /// None: index 0.
    #[default]
    None,
    /// The element's own row, from 1.
    Local(u32),
    /// Another element's row, from 1.
    Foreign(ElementId, u32),
}

impl Ref {
    /// Whether it is [`Ref::None`].
    #[must_use]
    pub fn is_none(&self) -> bool {
        matches!(self, Self::None)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finish_keys_follow_is_finish() {
        for ok in [
            "P:Concrete",
            "P:Concrete@5",
            "P:Concrete@-5",
            "F:Glass",
            "K:SeoulTowers.TowerWhite",
        ] {
            assert!(Finish::parse(ok).is_some(), "{ok}");
        }
        for bad in [
            "", "P:", "X:Y", "K:Table", "K:.e", "K:t.", "K:t.e.f", "P:C@", "P:C@x", "P:C@1.5",
        ] {
            assert!(Finish::parse(bad).is_none(), "{bad}");
        }
        let f = Finish::parse("P:Concrete@-5").unwrap();
        assert_eq!((f.swatch(), f.tone()), ("P:Concrete", Some(-5)));
    }

    #[test]
    fn flags_are_distinct_letters_in_order() {
        assert_eq!(Flags::parse("ds").unwrap().as_str(), "ds");
        assert!(Flags::parse("dd").is_none());
        assert!(Flags::parse("x").is_none());
        assert_eq!(Flags::parse("d").unwrap().with('s').as_str(), "ds");
        assert_eq!(Flags::parse("sd").unwrap().with('s').as_str(), "sd");
    }

    #[test]
    fn names_round_trip() {
        assert_eq!(Shape::parse("cyl"), Some(Shape::Cyl));
        assert_eq!(Shape::parse("box").unwrap().name(), "box");
        assert_eq!(Stream::parse("persistent"), Some(Stream::Persistent));
        assert_eq!(Stream::parse("nonatomic"), Some(Stream::Nonatomic));
        assert!(Stream::parse("x").is_none());
    }
}
