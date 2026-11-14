//! The per-part keys (PartNames to TabletSeats, `seoul_rows.KEYS[3:]`, then the Rust-only Scripts, RingBores,
//! AttachTags, AttachAttrs, LightTags and LightAttrs), as one schema: each key's fields
//! (`FIELDS`) with what each holds ([`Col`]: a reference, a number, a string, a boolean or an attribute value), so
//! one encoder, decoder and remapper serve them all. A row is a list of [`Cell`]s in its key's field order, then, for a
//! key with an optional tail ([`RowKey::tail`]: TabletPlaces' offset), either none of the tail's cells or all of them.

use geom::Milli;
use serde::{Deserialize, Serialize};

use crate::rows::names::{
    KEY_ATTACH_ATTRS, KEY_ATTACH_TAGS, KEY_ATTACHMENTS, KEY_BEAMS, KEY_EMITTERS, KEY_GATES, KEY_INTERIORS,
    KEY_LIGHT_ATTRS, KEY_LIGHT_TAGS, KEY_LIGHTS, KEY_PART_ATTRS, KEY_PART_NAMES, KEY_PART_TAGS, KEY_RING_BORES,
    KEY_SCRIPTS, KEY_SIGNS, KEY_TABLET_PLACES, KEY_TABLET_SEATS, TABLET_PLACE_COLUMNS_OFFSET,
};
use crate::rows::value::{AttrValue, Ref, milli};

/// The list a reference column points into.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum Target {
    /// Parts.
    Part,
    /// Models.
    Model,
    /// Attachments.
    Attachment,
    /// TabletPlaces.
    TabletPlace,
    /// Lights.
    Light,
}

/// What a column holds.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Col {
    /// A reference into a list (never none in these keys).
    Ref(Target),
    /// A number.
    Num,
    /// A string that must not be empty.
    Str,
    /// A string that may be empty (`OPTIONAL_STRING_COLUMNS`).
    OptStr,
    /// A boolean (`BOOL_COLUMNS`).
    Bool,
    /// An attribute value, encoded as two cells: its kind and its value (`PartAttrs`' `kind, value`).
    Attr,
}

/// One cell of a per-part row.
#[derive(Clone, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum Cell {
    /// A reference.
    Ref(Ref),
    /// A number.
    Num(#[serde(with = "milli")] Milli),
    /// A string.
    Str(String),
    /// A boolean.
    Bool(bool),
    /// An attribute value.
    Attr(AttrValue),
}

/// One per-part row: its cells in its key's field order.
pub type Row = Vec<Cell>;

/// The per-part keys, in `KEYS` order, then Scripts.
#[derive(Clone, Copy, Debug, PartialEq, Eq, PartialOrd, Ord, Hash, Serialize, Deserialize)]
pub enum RowKey {
    /// `PartNames` {part, name}.
    PartNames,
    /// `PartTags` {part, tag}.
    PartTags,
    /// `PartAttrs` {part, name, value}.
    PartAttrs,
    /// `Lights`.
    Lights,
    /// `Attachments`.
    Attachments,
    /// `Beams`.
    Beams,
    /// `Gates`.
    Gates,
    /// `Emitters`.
    Emitters,
    /// `Signs`.
    Signs,
    /// `Interiors`.
    Interiors,
    /// `TabletPlaces`.
    TabletPlaces,
    /// `TabletSeats`.
    TabletSeats,
    /// `Scripts` {model, key}: a model's allowlisted scripts (Rust only).
    Scripts,
    /// `RingBores` {part, inner}: a ring part's inner diameter (Rust only).
    RingBores,
    /// `AttachTags` {attachment, tag} (Rust only).
    AttachTags,
    /// `AttachAttrs` {attachment, name, value} (Rust only).
    AttachAttrs,
    /// `LightTags` {light, tag} (Rust only).
    LightTags,
    /// `LightAttrs` {light, name, value} (Rust only).
    LightAttrs,
}

/// A part reference column.
const PART: Col = Col::Ref(Target::Part);

/// PartNames' fields.
const PART_NAMES: &[(&str, Col)] = &[("part", PART), ("name", Col::Str)];
/// PartTags' fields.
const PART_TAGS: &[(&str, Col)] = &[("part", PART), ("tag", Col::Str)];
/// PartAttrs' fields.
const PART_ATTRS: &[(&str, Col)] = &[("part", PART), ("name", Col::Str), ("value", Col::Attr)];
/// Lights' fields.
const LIGHTS: &[(&str, Col)] = &[
    ("part", PART),
    ("class", Col::Str),
    ("face", Col::OptStr),
    ("range", Col::Num),
    ("angle", Col::Num),
    ("brightness", Col::Num),
    ("colour", Col::OptStr),
    ("shadows", Col::Bool),
    ("enabled", Col::Bool),
];
/// Attachments' fields.
const ATTACHMENTS: &[(&str, Col)] = &[
    ("part", PART),
    ("name", Col::Str),
    ("ox", Col::Num),
    ("oy", Col::Num),
    ("oz", Col::Num),
];
/// Beams' fields.
const BEAMS: &[(&str, Col)] = &[
    ("part0", PART),
    ("att0", Col::Ref(Target::Attachment)),
    ("part1", PART),
    ("att1", Col::Ref(Target::Attachment)),
    ("width0", Col::Num),
    ("width1", Col::Num),
    ("emission", Col::Num),
    ("segments", Col::Num),
    ("faceCamera", Col::Bool),
    ("enabled", Col::Bool),
    ("colour", Col::Str),
    ("transparency", Col::Num),
];
/// Gates' fields.
const GATES: &[(&str, Col)] = &[
    ("model", Col::Ref(Target::Model)),
    ("hx", Col::Num),
    ("hy", Col::Num),
    ("hz", Col::Num),
    ("width", Col::Num),
    ("cx", Col::Num),
    ("cy", Col::Num),
    ("openYaw", Col::Num),
    ("carrier", PART),
    ("sound", Col::Str),
];
/// Emitters' fields.
const EMITTERS: &[(&str, Col)] = &[("part", PART), ("kind", Col::Str), ("enabled", Col::Bool)];
/// Signs' fields.
const SIGNS: &[(&str, Col)] = &[
    ("part", PART),
    ("face", Col::Str),
    ("text", Col::Str),
    ("font", Col::Str),
    ("colour", Col::Str),
    ("style", Col::Str),
];
/// Interiors' fields.
const INTERIORS: &[(&str, Col)] = &[("part", PART), ("entry", Col::Str)];
/// TabletPlaces' fields.
const TABLET_PLACES: &[(&str, Col)] = &[
    ("part", PART),
    ("place", Col::Str),
    ("key", Col::Str),
    ("name", Col::Str),
    ("tablet", Col::Bool),
];
/// TabletPlaces' optional tail: the offset from its part ([`TABLET_PLACE_COLUMNS_OFFSET`]).
const TABLET_PLACES_OFFSET: &[(&str, Col)] = &[
    (TABLET_PLACE_COLUMNS_OFFSET[0], Col::Num),
    (TABLET_PLACE_COLUMNS_OFFSET[1], Col::Num),
    (TABLET_PLACE_COLUMNS_OFFSET[2], Col::Num),
    (TABLET_PLACE_COLUMNS_OFFSET[3], Col::Num),
    (TABLET_PLACE_COLUMNS_OFFSET[4], Col::Num),
    (TABLET_PLACE_COLUMNS_OFFSET[5], Col::Num),
];
/// TabletSeats' fields.
const TABLET_SEATS: &[(&str, Col)] = &[
    ("list", Col::Ref(Target::TabletPlace)),
    ("seat", PART),
    ("name", Col::Str),
];
/// Scripts' fields: the model the scripts go into and the source key, one of `SCRIPT_KEYS`.
const SCRIPTS: &[(&str, Col)] = &[("model", Col::Ref(Target::Model)), ("key", Col::Str)];
/// RingBores' fields: the ring part and its bore's diameter.
const RING_BORES: &[(&str, Col)] = &[("part", PART), ("inner", Col::Num)];
/// An attachment reference column.
const ATTACHMENT: Col = Col::Ref(Target::Attachment);
/// AttachTags' fields.
const ATTACH_TAGS: &[(&str, Col)] = &[("attachment", ATTACHMENT), ("tag", Col::Str)];
/// AttachAttrs' fields.
const ATTACH_ATTRS: &[(&str, Col)] = &[("attachment", ATTACHMENT), ("name", Col::Str), ("value", Col::Attr)];
/// A light reference column.
const LIGHT: Col = Col::Ref(Target::Light);
/// LightTags' fields.
const LIGHT_TAGS: &[(&str, Col)] = &[("light", LIGHT), ("tag", Col::Str)];
/// LightAttrs' fields.
const LIGHT_ATTRS: &[(&str, Col)] = &[("light", LIGHT), ("name", Col::Str), ("value", Col::Attr)];

impl RowKey {
    /// Every key, in `KEYS` order, then the Rust-only keys (`ENCODED_KEYS`' order after Meta). A key that references
    /// another key's rows comes after it, so a reader resolves every reference against rows it has read.
    pub const ALL: [Self; 18] = [
        Self::PartNames,
        Self::PartTags,
        Self::PartAttrs,
        Self::Lights,
        Self::Attachments,
        Self::Beams,
        Self::Gates,
        Self::Emitters,
        Self::Signs,
        Self::Interiors,
        Self::TabletPlaces,
        Self::TabletSeats,
        Self::Scripts,
        Self::RingBores,
        Self::AttachTags,
        Self::AttachAttrs,
        Self::LightTags,
        Self::LightAttrs,
    ];

    /// The key's name.
    #[must_use]
    pub fn name(self) -> &'static str {
        match self {
            Self::PartNames => KEY_PART_NAMES,
            Self::PartTags => KEY_PART_TAGS,
            Self::PartAttrs => KEY_PART_ATTRS,
            Self::Lights => KEY_LIGHTS,
            Self::Attachments => KEY_ATTACHMENTS,
            Self::Beams => KEY_BEAMS,
            Self::Gates => KEY_GATES,
            Self::Emitters => KEY_EMITTERS,
            Self::Signs => KEY_SIGNS,
            Self::Interiors => KEY_INTERIORS,
            Self::TabletPlaces => KEY_TABLET_PLACES,
            Self::TabletSeats => KEY_TABLET_SEATS,
            Self::Scripts => KEY_SCRIPTS,
            Self::RingBores => KEY_RING_BORES,
            Self::AttachTags => KEY_ATTACH_TAGS,
            Self::AttachAttrs => KEY_ATTACH_ATTRS,
            Self::LightTags => KEY_LIGHT_TAGS,
            Self::LightAttrs => KEY_LIGHT_ATTRS,
        }
    }

    /// The key of a name.
    #[must_use]
    pub fn parse(name: &str) -> Option<Self> {
        Self::ALL.into_iter().find(|k| k.name() == name)
    }

    /// Its fields (`FIELDS[key]`) and what each holds.
    #[must_use]
    pub fn fields(self) -> &'static [(&'static str, Col)] {
        match self {
            Self::PartNames => PART_NAMES,
            Self::PartTags => PART_TAGS,
            Self::PartAttrs => PART_ATTRS,
            Self::Lights => LIGHTS,
            Self::Attachments => ATTACHMENTS,
            Self::Beams => BEAMS,
            Self::Gates => GATES,
            Self::Emitters => EMITTERS,
            Self::Signs => SIGNS,
            Self::Interiors => INTERIORS,
            Self::TabletPlaces => TABLET_PLACES,
            Self::TabletSeats => TABLET_SEATS,
            Self::Scripts => SCRIPTS,
            Self::RingBores => RING_BORES,
            Self::AttachTags => ATTACH_TAGS,
            Self::AttachAttrs => ATTACH_ATTRS,
            Self::LightTags => LIGHT_TAGS,
            Self::LightAttrs => LIGHT_ATTRS,
        }
    }

    /// Its optional tail after its fields: columns a row holds all of or none of (TabletPlaces' offset, none for the
    /// other keys). No tail column is a reference or an attribute.
    #[must_use]
    pub fn tail(self) -> &'static [(&'static str, Col)] {
        match self {
            Self::TabletPlaces => TABLET_PLACES_OFFSET,
            _ => &[],
        }
    }

    /// Whether `cells` (a row's cells after its fields) is none of the tail or all of it, each of the right kind.
    #[must_use]
    pub fn fits_tail(self, cells: &[Cell]) -> bool {
        cells.is_empty()
            || (cells.len() == self.tail().len()
                && self.tail().iter().zip(cells).all(|((_, col), cell)| match (col, cell) {
                    (Col::Num, Cell::Num(_)) | (Col::Bool, Cell::Bool(_)) => true,
                    (Col::Str, Cell::Str(s)) => !s.is_empty(),
                    (Col::OptStr, Cell::Str(_)) => true,
                    _ => false,
                }))
    }

    /// The number of encoded columns (`len(COLUMNS[key])`: an attribute value is two, its kind and one value cell, as
    /// the Python's kinds encode; a CFrame or Color3 value widens the row by [`crate::rows::attr_value_len`]).
    #[must_use]
    pub fn encoded_width(self) -> usize {
        self.fields()
            .iter()
            .map(|(_, c)| if *c == Col::Attr { 2 } else { 1 })
            .sum()
    }

    /// The list a reference into this key's rows names, when other rows reference it.
    #[must_use]
    pub fn as_target(self) -> Option<Target> {
        match self {
            Self::Attachments => Some(Target::Attachment),
            Self::TabletPlaces => Some(Target::TabletPlace),
            Self::Lights => Some(Target::Light),
            _ => None,
        }
    }

    /// Whether `row` has this key's shape: a cell of the right kind per field (a reference not none), then its tail
    /// whole or not at all ([`RowKey::fits_tail`]).
    #[must_use]
    pub fn fits(self, row: &[Cell]) -> bool {
        let n = self.fields().len();
        row.len() >= n
            && self.fits_tail(&row[n..])
            && self.fields().iter().zip(row).all(|((_, col), cell)| match (col, cell) {
                (Col::Ref(_), Cell::Ref(r)) => !r.is_none(),
                (Col::Num, Cell::Num(_)) | (Col::Bool, Cell::Bool(_)) | (Col::Attr, Cell::Attr(_)) => true,
                (Col::Str, Cell::Str(s)) => !s.is_empty(),
                (Col::OptStr, Cell::Str(_)) => true,
                _ => false,
            })
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn widths_match_seoul_rows_columns() {
        let widths: Vec<usize> = RowKey::ALL.iter().map(|k| k.encoded_width()).collect();
        assert_eq!(widths, [2, 2, 4, 9, 5, 12, 10, 3, 6, 2, 5, 3, 2, 2, 2, 4, 2, 4]);
        assert_eq!(RowKey::parse("Beams"), Some(RowKey::Beams));
    }

    #[test]
    fn every_key_comes_after_the_keys_it_references() {
        for (i, key) in RowKey::ALL.iter().enumerate() {
            for (_, col) in key.fields() {
                if let Col::Ref(t @ (Target::Attachment | Target::TabletPlace | Target::Light)) = col {
                    let home = RowKey::ALL.iter().position(|k| k.as_target() == Some(*t));
                    assert!(home.is_some_and(|h| h < i), "{key:?} references {t:?} before its rows");
                }
            }
        }
    }

    #[test]
    fn a_row_fits_its_key() {
        let row = vec![Cell::Ref(Ref::Local(1)), Cell::Str("n".into())];
        assert!(RowKey::PartNames.fits(&row));
        assert!(!RowKey::PartNames.fits(&[Cell::Ref(Ref::None), Cell::Str("n".into())]));
        assert!(!RowKey::PartNames.fits(&[Cell::Ref(Ref::Local(1)), Cell::Str(String::new())]));
    }

    #[test]
    fn a_tablet_place_fits_with_its_whole_offset_or_none() {
        let mut row = vec![
            Cell::Ref(Ref::Local(1)),
            Cell::Str("p".into()),
            Cell::Str("k".into()),
            Cell::Str("n".into()),
            Cell::Bool(true),
        ];
        assert!(RowKey::TabletPlaces.fits(&row));
        row.push(Cell::Num(Milli(0)));
        assert!(!RowKey::TabletPlaces.fits(&row), "part of the offset");
        row.extend((1..TABLET_PLACE_COLUMNS_OFFSET.len()).map(|_| Cell::Num(Milli(0))));
        assert!(RowKey::TabletPlaces.fits(&row));
        assert!(RowKey::PartNames.tail().is_empty());
    }
}
