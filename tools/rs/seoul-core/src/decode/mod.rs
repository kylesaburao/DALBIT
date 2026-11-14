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
    ATTR_KIND_BOOLEAN, ATTR_KIND_CFRAME, ATTR_KIND_COLOR3, ATTR_KIND_NUMBER, ATTR_KIND_STRING, ATTR_SCALAR_LEN,
    BOOL_FALSE, BOOL_TRUE, COLOR3_LEN, ENCODED_KEYS, KEY_META, KEY_MODEL_ATTRS, KEY_MODEL_TAGS, KEY_MODELS, KEY_PARTS,
    KEY_STRINGS, MODEL_ATTR_COLUMNS, MODEL_COLUMN_LEVEL_OF_DETAIL, MODEL_COLUMNS, MODEL_COLUMNS_WORLD_PIVOT,
    MODEL_TAG_COLUMNS, NO_STRING, PART_COLUMNS, PIVOT_LEN,
};
use crate::rows::{
    AttrValue, CFrame, Cell, Col, Finish, Flags, LevelOfDetail, Meta, Model, Part, Pivot, Ref, RowKey, Shape, Stream,
    attr_value_len,
};

/// A Models row's pivot cells start here (`MODEL_COLUMNS`' `px`).
const PIVOT_AT: usize = 4;
/// A ModelAttrs row's cells before its attribute (`MODEL_ATTR_COLUMNS`' `model` and `name`).
const MODEL_ATTR_HEAD: usize = MODEL_ATTR_COLUMNS.len() - 1 - ATTR_SCALAR_LEN;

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
    let value = read_tree(&path)?;
    let Value::Map(table) = value else {
        return Err(page_error(section, "the section module doesn't return a table of keys"));
    };
    // A typed key is a typed local the table holds under its type's name; the rebasing join's locals are none.
    let typed: Vec<TypedKey> = page
        .typed
        .iter()
        .filter(|t| table.get(&t.type_name).is_some())
        .map(|t| TypedKey {
            key: t.type_name.clone(),
            ty: t.ty.clone(),
        })
        .collect();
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

    /// An attribute at the start of `cells`: its kind cell and its value cells ([`attr_value_len`]); returns the value
    /// and the cells it took.
    fn attr(&self, cells: &[Number], place: &str) -> Result<(AttrValue, usize)> {
        let Some((kind, rest)) = cells.split_first() else {
            return Err(row_error(place, "an attribute has no kind cell"));
        };
        let k = i64::from(self.index(*kind, place)?);
        let len = attr_value_len(k).ok_or_else(|| {
            row_error(
                place,
                format!("an attribute kind must be {ATTR_KIND_NUMBER} to {ATTR_KIND_COLOR3}, got {k}"),
            )
        })?;
        let value = rest
            .get(..len)
            .ok_or_else(|| row_error(place, format!("an attribute of kind {k} needs {len} value cells")))?;
        let out = match k {
            ATTR_KIND_NUMBER => AttrValue::Number(Self::milli(value[0], place)?),
            ATTR_KIND_STRING => AttrValue::Str(self.string(value[0], true, place)?),
            ATTR_KIND_BOOLEAN => AttrValue::Bool(Self::boolean(value[0], place)?),
            ATTR_KIND_CFRAME => AttrValue::CFrame(Self::cframe(value, place)?),
            ATTR_KIND_COLOR3 => {
                let mut rgb = [0; COLOR3_LEN];
                for (o, c) in rgb.iter_mut().zip(value) {
                    let i = self.index(*c, place)?;
                    *o = u8::try_from(i)
                        .map_err(|_| row_error(place, format!("a Color3 component must be 0 to 255, got {i}")))?;
                }
                AttrValue::Color3(rgb)
            }
            other => return Err(row_error(place, format!("attribute kind {other} has no decoder"))),
        };
        Ok((out, 1 + len))
    }

    /// A CFrame's [`PIVOT_LEN`] cells.
    fn cframe(cells: &[Number], place: &str) -> Result<CFrame> {
        let mut p = [Milli(0); PIVOT_LEN];
        if cells.len() != PIVOT_LEN {
            return Err(row_error(
                place,
                format!("a CFrame is {PIVOT_LEN} cells, not {}", cells.len()),
            ));
        }
        for (v, c) in p.iter_mut().zip(cells) {
            *v = Self::milli(*c, place)?;
        }
        Ok(CFrame(p))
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
                Some(Pivot {
                    attr: pivot_attr,
                    place: Self::cframe(&row[PIVOT_AT..PIVOT_AT + PIVOT_LEN], &place)?.0,
                })
            };
            let world_at = MODEL_COLUMNS.len() + 1;
            let world_pivot = match row.get(world_at..) {
                Some(cells) if !cells.is_empty() => Some(Self::cframe(cells, &place)?),
                _ => None,
            };
            out.push(Model {
                name: self.string(row[0], false, &place)?,
                parent: if parent == 0 { Ref::None } else { Ref::Local(parent) },
                stream: Stream::parse(&stream_name)
                    .ok_or_else(|| row_error(&place, format!("stream {stream_name:?}")))?,
                attrs: Vec::new(),
                tags: Vec::new(),
                pivot,
                level_of_detail: self.level_of_detail(row, world_pivot.is_some(), &place)?,
                world_pivot,
            });
        }
        for key in [KEY_MODEL_ATTRS, KEY_MODEL_TAGS] {
            for (i, row) in self.list(key)?.iter().enumerate() {
                let place = self.place(key, i);
                let (m, name, value) = if key == KEY_MODEL_ATTRS {
                    let head = row
                        .get(..MODEL_ATTR_HEAD)
                        .ok_or_else(|| row_error(&place, format!("{} cells, too few", row.len())))?;
                    let (value, took) = self.attr(&row[MODEL_ATTR_HEAD..], &place)?;
                    Self::width(row, MODEL_ATTR_HEAD + took, &place)?;
                    (head[0], head[1], Some(value))
                } else {
                    Self::width(row, MODEL_TAG_COLUMNS.len(), &place)?;
                    (row[0], row[1], None)
                };
                let m = self.index(m, &place)?;
                let name = self.string(name, false, &place)?;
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

    /// A Models row's width: [`MODEL_COLUMNS`], one more with [`MODEL_COLUMN_LEVEL_OF_DETAIL`], or that and
    /// [`MODEL_COLUMNS_WORLD_PIVOT`].
    fn model_width(row: &[Number], place: &str) -> Result<()> {
        let width = MODEL_COLUMNS.len();
        let widths = [width, width + 1, width + 1 + MODEL_COLUMNS_WORLD_PIVOT.len()];
        if widths.contains(&row.len()) {
            Ok(())
        } else {
            Err(row_error(
                place,
                format!(
                    "{} cells, not one of {widths:?} (with {MODEL_COLUMN_LEVEL_OF_DETAIL}, then the world pivot)",
                    row.len(),
                ),
            ))
        }
    }

    /// A Models row's level of detail: none when the row has no [`MODEL_COLUMN_LEVEL_OF_DETAIL`] cell, or when the
    /// cell is [`NO_STRING`] in a row with a world pivot; any other cell there must name one.
    fn level_of_detail(&self, row: &[Number], with_pivot: bool, place: &str) -> Result<Option<LevelOfDetail>> {
        let Some(cell) = row.get(MODEL_COLUMNS.len()) else {
            return Ok(None);
        };
        let name = self.string(*cell, with_pivot, place)?;
        if name.is_empty() {
            return Ok(None);
        }
        LevelOfDetail::parse(&name)
            .map(Some)
            .ok_or_else(|| row_error(place, format!("{MODEL_COLUMN_LEVEL_OF_DETAIL} {name:?}")))
    }

    fn cells(&self, key: RowKey, row: &[Number], place: &str) -> Result<Vec<Cell>> {
        let mut out = Vec::with_capacity(key.fields().len() + key.tail().len());
        let mut at = 0;
        let tail = key.tail();
        // A row as wide as its fields and its tail together holds the tail (no tail column is an attribute).
        let with_tail = !tail.is_empty() && row.len() == key.encoded_width() + tail.len();
        let cols = key.fields().len() + if with_tail { tail.len() } else { 0 };
        for (_, col) in key.fields().iter().chain(tail).take(cols) {
            let rest = row
                .get(at..)
                .filter(|r| !r.is_empty())
                .ok_or_else(|| row_error(place, format!("{} cells, too few for {}", row.len(), key.name())))?;
            let (cell, took) = match col {
                Col::Ref(_) => (Cell::Ref(Ref::Local(self.index(rest[0], place)?)), 1),
                Col::Num => (Cell::Num(Self::milli(rest[0], place)?), 1),
                Col::Str => (Cell::Str(self.string(rest[0], false, place)?), 1),
                Col::OptStr => (Cell::Str(self.string(rest[0], true, place)?), 1),
                Col::Bool => (Cell::Bool(Self::boolean(rest[0], place)?), 1),
                Col::Attr => {
                    let (value, took) = self.attr(rest, place)?;
                    (Cell::Attr(value), took)
                }
            };
            at += took;
            out.push(cell);
        }
        Self::width(row, at, place)?;
        Ok(out)
    }
}
