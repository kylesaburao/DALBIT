//! Each encoded list's reference and string columns (from 1), from the schema: what the rebasing join
//! (`luaupage::rejoin`) moves when it puts a section's self-contained pages back together ([`super::grouped`]).
//!
//! - The head lists by what each of their named columns holds ([`MODEL_HOLDS`], [`MODEL_ATTR_HOLDS`],
//!   [`MODEL_TAG_HOLDS`], [`PART_HOLDS`], [`META_HOLDS`], each as long as its names in `rows::names`), and a Models row's
//!   optional levelOfDetail cell after them, a string when the row has it.
//! - The per-part keys by [`RowKey::fields`]: a reference column its target's list, a string column Strings, an
//!   attribute's value cell a string only on a row whose kind cell (the one before it) is [`ATTR_KIND_STRING`];
//!   numbers and booleans aren't moved. An attribute is a key's last field, so every column before it has one cell.
//!
//! A string cell or a reference that names no row is 0, and stays 0.

use luaupage::Shift;

use crate::error::{Result, row_error};
use crate::rows::names::{
    ATTR_KIND_STRING, KEY_ATTACHMENTS, KEY_LIGHTS, KEY_META, KEY_MODEL_ATTRS, KEY_MODEL_TAGS, KEY_MODELS, KEY_PARTS,
    KEY_STRINGS, KEY_TABLET_PLACES, META_COLUMNS, MODEL_ATTR_COLUMNS, MODEL_COLUMNS, MODEL_TAG_COLUMNS, PART_COLUMNS,
};
use crate::rows::{Col, RowKey, Target};

/// What a head list's column holds.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Holds {
    /// A number (a lattice value, a kind or a boolean): never moved.
    Number,
    /// A Strings index.
    Text,
    /// A row of a list.
    Row(&'static str),
    /// An attribute's value cell: a Strings index when the cell before it is [`ATTR_KIND_STRING`].
    AttrValue,
}

/// [`MODEL_COLUMNS`]' cells: name, parent, stream, pivotAttr, then the pivot's six numbers.
pub const MODEL_HOLDS: [Holds; MODEL_COLUMNS.len()] = [
    Holds::Text,
    Holds::Row(KEY_MODELS),
    Holds::Text,
    Holds::Text,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
];
/// [`MODEL_ATTR_COLUMNS`]' cells: model, name, kind, value.
pub const MODEL_ATTR_HOLDS: [Holds; MODEL_ATTR_COLUMNS.len()] =
    [Holds::Row(KEY_MODELS), Holds::Text, Holds::Number, Holds::AttrValue];
/// [`MODEL_TAG_COLUMNS`]' cells: model, tag.
pub const MODEL_TAG_HOLDS: [Holds; MODEL_TAG_COLUMNS.len()] = [Holds::Row(KEY_MODELS), Holds::Text];
/// [`PART_COLUMNS`]' cells: shape, nine numbers, finish, meta, flags, model.
pub const PART_HOLDS: [Holds; PART_COLUMNS.len()] = [
    Holds::Text,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Number,
    Holds::Text,
    Holds::Row(KEY_META),
    Holds::Text,
    Holds::Row(KEY_MODELS),
];
/// [`META_COLUMNS`]' cells: four strings.
pub const META_HOLDS: [Holds; META_COLUMNS.len()] = [Holds::Text; META_COLUMNS.len()];

/// The list a reference column names.
#[must_use]
pub fn target_list(t: Target) -> &'static str {
    match t {
        Target::Part => KEY_PARTS,
        Target::Model => KEY_MODELS,
        Target::Attachment => KEY_ATTACHMENTS,
        Target::TabletPlace => KEY_TABLET_PLACES,
        Target::Light => KEY_LIGHTS,
    }
}

/// The shifts of columns holding `holds`, from column 1.
fn of_holds(holds: &[Holds]) -> Vec<Shift> {
    holds.iter().enumerate().filter_map(|(i, h)| shift(i + 1, *h)).collect()
}

/// The shift of column `column` holding `h`, when it is moved.
fn shift(column: usize, h: Holds) -> Option<Shift> {
    let (list, when) = match h {
        Holds::Number => return None,
        Holds::Text => (KEY_STRINGS, None),
        Holds::Row(list) => (list, None),
        Holds::AttrValue => (KEY_STRINGS, Some((column - 1, ATTR_KIND_STRING))),
    };
    Some(Shift {
        column,
        list: list.to_owned(),
        when,
        always: false,
    })
}

/// A per-part key's shifts, from its fields (module doc).
fn of_fields(key: RowKey) -> Result<Vec<Shift>> {
    let mut out = Vec::new();
    let fields = key.fields();
    // Every field before an attribute is one cell, so field i is column i + 1.
    for (i, (_, col)) in fields.iter().enumerate() {
        let column = i + 1;
        let holds = match col {
            Col::Ref(t) => Holds::Row(target_list(*t)),
            Col::Str | Col::OptStr => Holds::Text,
            Col::Num | Col::Bool => Holds::Number,
            Col::Attr => {
                if column != fields.len() {
                    return Err(row_error(key.name(), "an attribute that isn't its key's last field"));
                }
                out.extend(shift(column + 1, Holds::AttrValue));
                break;
            }
        };
        out.extend(shift(column, holds));
    }
    Ok(out)
}

/// The shifts of encoded list `key` (module doc); an error for a key that isn't one.
pub fn shifts(key: &str) -> Result<Vec<Shift>> {
    Ok(match key {
        KEY_MODELS => {
            let mut out = of_holds(&MODEL_HOLDS);
            out.extend(shift(MODEL_COLUMNS.len() + 1, Holds::Text));
            out
        }
        KEY_MODEL_ATTRS => of_holds(&MODEL_ATTR_HOLDS),
        KEY_MODEL_TAGS => of_holds(&MODEL_TAG_HOLDS),
        KEY_PARTS => of_holds(&PART_HOLDS),
        KEY_META => of_holds(&META_HOLDS),
        other => match RowKey::parse(other) {
            Some(k) => of_fields(k)?,
            None => return Err(row_error(other, "isn't an encoded list")),
        },
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::rows::names::ENCODED_KEYS;

    #[test]
    fn every_list_has_its_columns() {
        for key in ENCODED_KEYS {
            assert!(shifts(key).is_ok(), "{key}");
        }
        assert_eq!(KEY_STRINGS, luaupage::rejoin::PAGE_STRINGS);
        let parts: Vec<(usize, String)> = shifts(KEY_PARTS)
            .unwrap()
            .into_iter()
            .map(|s| (s.column, s.list))
            .collect();
        let at = |name: &str| PART_COLUMNS.iter().position(|c| *c == name).unwrap() + 1;
        assert!(parts.contains(&(at("meta"), KEY_META.to_owned())));
        assert!(parts.contains(&(at("model"), KEY_MODELS.to_owned())));
        assert!(parts.contains(&(at("finish"), KEY_STRINGS.to_owned())));
        let attrs = shifts(crate::rows::names::KEY_PART_ATTRS).unwrap();
        let value = attrs.iter().find(|s| s.when.is_some()).unwrap();
        assert_eq!((value.column, value.when), (4, Some((3, ATTR_KIND_STRING))));
        let models = shifts(KEY_MODELS).unwrap();
        assert!(models.iter().any(|s| s.column == MODEL_COLUMNS.len() + 1));
        let beams = shifts(crate::rows::names::KEY_BEAMS).unwrap();
        assert_eq!(
            beams.iter().filter(|s| s.list == KEY_ATTACHMENTS).count(),
            2,
            "a beam's two attachments"
        );
    }
}
