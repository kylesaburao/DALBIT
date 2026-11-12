//! A section table back into rows (`seoul_rows.RowReader`'s checks): the reader of committed pages for the round trip,
//! and of the Python pages for the diff report. The whole section decodes as one element-local set whose references
//! are global indices ([`DecodedSection::rows`]); [`split`] cuts it into elements.
//!
//! The table's other entries are kept as they are, in their places: those before the row block, those after it, and
//! the [`ELEMENTS_KEY`] table when the pages have one. An entry between two row keys is an error: the section table's
//! layout is extras, rows, extras.

pub mod split;

use std::path::Path;

use geom::Milli;
use luaupage::{Map, Number, TypedKey, Value, read_page_file, read_tree};

pub use split::{Grouping, split};

use crate::assemble::{ELEMENTS_KEY, section_module};
use crate::element::{ElementId, ElementRows};
use crate::error::{Result, SeoulError, row_error};
use crate::rows::names::{
    ATTR_KIND_BOOLEAN, ATTR_KIND_NUMBER, ATTR_KIND_STRING, BOOL_FALSE, BOOL_TRUE, ENCODED_KEYS, KEY_META,
    KEY_MODEL_ATTRS, KEY_MODEL_TAGS, KEY_MODELS, KEY_PARTS, KEY_STRINGS, MODEL_COLUMN_LEVEL_OF_DETAIL, MODEL_COLUMNS,
    NO_STRING, PART_COLUMNS, PIVOT_LEN,
};
use crate::rows::{
    AttrValue, Cell, Col, Finish, Flags, LevelOfDetail, Meta, Model, Part, Pivot, Ref, RowKey, Shape, Stream,
};

/// The kind and key of the one element a whole section decodes into.
pub const WHOLE_KIND: &str = "section";
/// Its key.
pub const WHOLE_KEY: &str = "all";

/// A decoded section table.
#[derive(Clone, Debug)]
pub struct DecodedSection {
    /// The section key.
    pub section: String,
    /// Every row, references as global indices ([`Ref::Local`]), in one element.
    pub rows: ElementRows,
    /// The entries before the row block.
    pub before: Vec<(String, Value)>,
    /// The entries after it (the Elements table apart).
    pub after: Vec<(String, Value)>,
    /// The Elements table, when the pages have one.
    pub elements: Option<Value>,
    /// The typed keys of the section module.
    pub typed: Vec<TypedKey>,
}

/// The section key's lower-case form, an element id's section segment (`Roof` is `roof`).
#[must_use]
pub fn section_segment(section: &str) -> String {
    section.to_lowercase()
}

/// Reads a section's committed pages from `folder` (its module `SeoulPlan<section>.luau` and the pages it requires).
pub fn read_section(folder: &Path, section: &str) -> Result<DecodedSection> {
    let path = folder.join(format!(
        "{}{}",
        section_module(section),
        crate::assemble::headers::MODULE_EXT
    ));
    let page = read_page_file(&path)?;
    let typed: Vec<TypedKey> = page
        .typed
        .iter()
        .map(|t| TypedKey {
            key: t.type_name.clone(),
            ty: t.ty.clone(),
        })
        .collect();
    let value = read_tree(&path)?;
    let Value::Map(table) = value else {
        return Err(page_error(section, "the section module doesn't return a table of keys"));
    };
    let mut out = decode_section(section, &table)?;
    out.typed = typed;
    Ok(out)
}

/// A page error.
fn page_error(section: &str, reason: &str) -> SeoulError {
    SeoulError::Page {
        section: section.to_owned(),
        reason: reason.to_owned(),
    }
}

/// Whether a key is one of the row block's.
fn is_row_key(key: &str) -> bool {
    key == KEY_STRINGS || ENCODED_KEYS.contains(&key)
}

/// Decodes a section table (module doc).
pub fn decode_section(section: &str, table: &Map) -> Result<DecodedSection> {
    let (mut before, mut after, mut elements) = (Vec::new(), Vec::new(), None);
    let mut seen_rows = false;
    let mut rows_ended = false;
    for (k, v) in table.iter() {
        if k == ELEMENTS_KEY {
            elements = Some(v.clone());
            rows_ended |= seen_rows;
        } else if is_row_key(k) {
            if rows_ended {
                return Err(page_error(section, &format!("row key {k} comes after a non-row key")));
            }
            seen_rows = true;
        } else if seen_rows {
            rows_ended = true;
            after.push((k.to_owned(), v.clone()));
        } else {
            before.push((k.to_owned(), v.clone()));
        }
    }
    let id = ElementId::of(&section_segment(section), WHOLE_KIND, WHOLE_KEY)?;
    let rows = Reader::new(section, table)?.rows(id)?;
    Ok(DecodedSection {
        section: section.to_owned(),
        rows,
        before,
        after,
        elements,
        typed: Vec::new(),
    })
}

/// The decoder of one table set.
struct Reader<'t> {
    section: &'t str,
    table: &'t Map,
    strings: Vec<String>,
}

impl<'t> Reader<'t> {
    fn new(section: &'t str, table: &'t Map) -> Result<Self> {
        let strings = match table.get(KEY_STRINGS) {
            None => Vec::new(),
            Some(Value::List(items)) => items
                .iter()
                .map(|v| match v {
                    Value::Str(s) if !s.is_empty() => Ok(s.clone()),
                    _ => Err(page_error(
                        section,
                        "Strings holds something other than a non-empty string",
                    )),
                })
                .collect::<Result<_>>()?,
            Some(v) if v.is_empty_table() => Vec::new(),
            Some(_) => return Err(page_error(section, "Strings isn't a list")),
        };
        Ok(Self {
            section,
            table,
            strings,
        })
    }

    /// A key's rows (none when absent).
    fn list(&self, key: &str) -> Result<Vec<Vec<Number>>> {
        match self.table.get(key) {
            None => Ok(Vec::new()),
            Some(v) => v
                .to_rows()
                .ok_or_else(|| page_error(self.section, &format!("{key} isn't a list of flat numeric rows"))),
        }
    }

    fn place(&self, key: &str, i: usize) -> String {
        format!("{} {key} row {}", self.section, i + 1)
    }

    /// A cell as a non-negative index.
    fn index(&self, n: Number, place: &str) -> Result<u32> {
        let v = n.value();
        if v.fract() != 0.0 || !(0.0..=f64::from(u32::MAX)).contains(&v) {
            return Err(row_error(place, format!("{v} isn't an index")));
        }
        // Checked integral and in range above.
        #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
        Ok(v as u32)
    }

    /// A cell as a lattice number.
    fn milli(n: Number, place: &str) -> Result<Milli> {
        match n {
            Number::Lattice(m) => Ok(m),
            Number::Float(v, _) => {
                let m = Milli::from_f64(v)?;
                if m.to_f64() == v {
                    Ok(m)
                } else {
                    Err(row_error(place, format!("{v} isn't on the lattice")))
                }
            }
        }
    }

    /// A Strings index as its string (`optional`: 0 is the empty string).
    fn string(&self, n: Number, optional: bool, place: &str) -> Result<String> {
        let i = self.index(n, place)?;
        if i == NO_STRING && optional {
            return Ok(String::new());
        }
        usize::try_from(i)
            .ok()
            .and_then(|i| i.checked_sub(1))
            .and_then(|i| self.strings.get(i))
            .cloned()
            .ok_or_else(|| row_error(place, format!("{i} isn't a Strings index (1..{})", self.strings.len())))
    }

    /// A 0/1 cell.
    fn boolean(n: Number, place: &str) -> Result<bool> {
        let v = n.value();
        #[allow(clippy::cast_precision_loss)]
        let (f, t) = (BOOL_FALSE as f64, BOOL_TRUE as f64);
        if v == f || v == t {
            Ok(v == t)
        } else {
            Err(row_error(place, format!("a boolean must be 0 or 1, got {v}")))
        }
    }

    /// An attribute's (kind, value) cells.
    fn attr(&self, kind: Number, value: Number, place: &str) -> Result<AttrValue> {
        let k = kind.value();
        #[allow(clippy::cast_precision_loss)]
        let (num, string, boolean) = (
            ATTR_KIND_NUMBER as f64,
            ATTR_KIND_STRING as f64,
            ATTR_KIND_BOOLEAN as f64,
        );
        if k == num {
            Ok(AttrValue::Number(Self::milli(value, place)?))
        } else if k == string {
            Ok(AttrValue::Str(self.string(value, true, place)?))
        } else if k == boolean {
            Ok(AttrValue::Bool(Self::boolean(value, place)?))
        } else {
            Err(row_error(
                place,
                format!("an attribute kind must be 1, 2 or 3, got {k}"),
            ))
        }
    }

    /// A row of the given width.
    fn width(row: &[Number], width: usize, place: &str) -> Result<()> {
        if row.len() == width {
            Ok(())
        } else {
            Err(row_error(place, format!("{} cells, not {width}", row.len())))
        }
    }

    fn rows(&self, id: ElementId) -> Result<ElementRows> {
        let mut e = ElementRows::new(id);
        e.models = self.models()?;
        for (i, row) in self.list(KEY_META)?.iter().enumerate() {
            let place = self.place(KEY_META, i);
            Self::width(row, crate::rows::names::META_COLUMNS.len(), &place)?;
            e.meta.push(Meta {
                source_id: self.string(row[0], false, &place)?,
                group: self.string(row[1], false, &place)?,
                component: self.string(row[2], false, &place)?,
                placement: self.string(row[3], false, &place)?,
            });
        }
        for (i, row) in self.list(KEY_PARTS)?.iter().enumerate() {
            e.parts.push(self.part(row, &self.place(KEY_PARTS, i))?);
        }
        for key in RowKey::ALL {
            for (i, row) in self.list(key.name())?.iter().enumerate() {
                let cells = self.cells(key, row, &self.place(key.name(), i))?;
                e.push_row(key, cells)?;
            }
        }
        Ok(e)
    }

    fn part(&self, row: &[Number], place: &str) -> Result<Part> {
        Self::width(row, PART_COLUMNS.len(), place)?;
        let shape_name = self.string(row[0], false, place)?;
        let shape = Shape::parse(&shape_name).ok_or_else(|| row_error(place, format!("shape {shape_name:?}")))?;
        let lat = |i: usize| Self::milli(row[i], place);
        let finish_key = self.string(row[10], false, place)?;
        let flags_text = self.string(row[12], true, place)?;
        let model = self.index(row[13], place)?;
        Ok(Part {
            shape,
            centre: [lat(1)?, lat(2)?, lat(3)?],
            size: [lat(4)?, lat(5)?, lat(6)?],
            angles: [lat(7)?, lat(8)?, lat(9)?],
            finish: Finish::parse(&finish_key)
                .ok_or_else(|| row_error(place, format!("finish {finish_key:?} isn't a finish key")))?,
            meta: self.index(row[11], place)?,
            flags: Flags::parse(&flags_text).ok_or_else(|| row_error(place, format!("flags {flags_text:?}")))?,
            model: if model == 0 { Ref::None } else { Ref::Local(model) },
        })
    }

    fn models(&self) -> Result<Vec<Model>> {
        let mut out = Vec::new();
        for (i, row) in self.list(KEY_MODELS)?.iter().enumerate() {
            let place = self.place(KEY_MODELS, i);
            Self::model_width(row, &place)?;
            let stream_name = self.string(row[2], false, &place)?;
            let pivot_attr = self.string(row[3], true, &place)?;
            let parent = self.index(row[1], &place)?;
            let pivot = if pivot_attr.is_empty() {
                None
            } else {
                let mut p = [Milli(0); PIVOT_LEN];
                for (k, v) in p.iter_mut().enumerate() {
                    *v = Self::milli(row[4 + k], &place)?;
                }
                Some(Pivot {
                    attr: pivot_attr,
                    place: p,
                })
            };
            out.push(Model {
                name: self.string(row[0], false, &place)?,
                parent: if parent == 0 { Ref::None } else { Ref::Local(parent) },
                stream: Stream::parse(&stream_name)
                    .ok_or_else(|| row_error(&place, format!("stream {stream_name:?}")))?,
                attrs: Vec::new(),
                tags: Vec::new(),
                pivot,
                level_of_detail: self.level_of_detail(row, &place)?,
            });
        }
        for (key, width) in [(KEY_MODEL_ATTRS, 4), (KEY_MODEL_TAGS, 2)] {
            for (i, row) in self.list(key)?.iter().enumerate() {
                let place = self.place(key, i);
                Self::width(row, width, &place)?;
                let m = self.index(row[0], &place)?;
                let name = self.string(row[1], false, &place)?;
                let value = if key == KEY_MODEL_ATTRS {
                    Some(self.attr(row[2], row[3], &place)?)
                } else {
                    None
                };
                let model = usize::try_from(m)
                    .ok()
                    .and_then(|m| m.checked_sub(1))
                    .and_then(|m| out.get_mut(m))
                    .ok_or_else(|| row_error(&place, format!("names no Models row ({m})")))?;
                match value {
                    Some(v) => model.attrs.push((name, v)),
                    None => model.tags.push(name),
                }
            }
        }
        Ok(out)
    }

    /// A Models row's width: [`MODEL_COLUMNS`], or one more with [`MODEL_COLUMN_LEVEL_OF_DETAIL`].
    fn model_width(row: &[Number], place: &str) -> Result<()> {
        let width = MODEL_COLUMNS.len();
        if row.len() == width || row.len() == width + 1 {
            Ok(())
        } else {
            Err(row_error(
                place,
                format!(
                    "{} cells, not {width} or {} (with {MODEL_COLUMN_LEVEL_OF_DETAIL})",
                    row.len(),
                    width + 1
                ),
            ))
        }
    }

    /// A Models row's level of detail: none when the row has no [`MODEL_COLUMN_LEVEL_OF_DETAIL`] cell; a cell there
    /// must name one (an absent cell is the one form of "not set").
    fn level_of_detail(&self, row: &[Number], place: &str) -> Result<Option<LevelOfDetail>> {
        let Some(cell) = row.get(MODEL_COLUMNS.len()) else {
            return Ok(None);
        };
        let name = self.string(*cell, false, place)?;
        LevelOfDetail::parse(&name)
            .map(Some)
            .ok_or_else(|| row_error(place, format!("{MODEL_COLUMN_LEVEL_OF_DETAIL} {name:?}")))
    }

    fn cells(&self, key: RowKey, row: &[Number], place: &str) -> Result<Vec<Cell>> {
        Self::width(row, key.encoded_width(), place)?;
        let mut out = Vec::with_capacity(key.fields().len());
        let mut at = 0;
        for (_, col) in key.fields() {
            let c = row[at];
            at += 1;
            out.push(match col {
                Col::Ref(_) => Cell::Ref(Ref::Local(self.index(c, place)?)),
                Col::Num => Cell::Num(Self::milli(c, place)?),
                Col::Str => Cell::Str(self.string(c, false, place)?),
                Col::OptStr => Cell::Str(self.string(c, true, place)?),
                Col::Bool => Cell::Bool(Self::boolean(c, place)?),
                Col::Attr => {
                    let v = row[at];
                    at += 1;
                    Cell::Attr(self.attr(c, v, place)?)
                }
            });
        }
        Ok(out)
    }
}
