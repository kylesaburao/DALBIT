//! The encoding of numbered elements (`seoul_rows._encode`): every row a flat list of numbers, each string a 1-based
//! index into one Strings list interned in the Python's order (each model's name, stream and pivotAttr, its
//! levelOfDetail when it sets one, then its attrs' names and string values, then its tags; then Parts, Meta and the
//! per-part keys in `KEYS` order, each row's string cells left to right), each boolean 0 or 1, each reference its
//! global index. A Models row ends with the levelOfDetail cell only when its model sets one or a world pivot (the
//! cell `NO_STRING` when it sets no level), then the world pivot's six cells when it sets one, so a model with
//! neither is the Python's row. An attribute is its kind cell and its value cells: one for a number, string or
//! boolean (the Python's kinds), six for a CFrame, three for a Color3.

use geom::Milli;
use luaupage::{ElementSpan, Number, Row as PageRow, StringPool};

use crate::assemble::number::Numbering;
use crate::element::ElementRows;
use crate::error::Result;
use crate::rows::names::{
    BOOL_FALSE, BOOL_TRUE, ENCODED_KEYS, KEY_META, KEY_MODEL_ATTRS, KEY_MODEL_TAGS, KEY_MODELS, KEY_PARTS, NO_STRING,
    PIVOT_LEN,
};
use crate::rows::{AttrValue, Cell, Col, RowKey, Target};

/// One encoded list: its key, its rows and each element's span of them (elements with no rows left out).
#[derive(Clone, Debug, Default)]
pub struct EncodedList {
    /// The key.
    pub key: &'static str,
    /// The rows.
    pub rows: Vec<PageRow>,
    /// The spans, in element order.
    pub spans: Vec<ElementSpan>,
}

impl EncodedList {
    /// An empty list of `key`.
    fn new(key: &'static str) -> Self {
        Self {
            key,
            rows: Vec::new(),
            spans: Vec::new(),
        }
    }

    /// Records the rows added since `start` as element `id`'s span.
    fn close_span(&mut self, id: &str, start: usize) {
        let n = self.rows.len() - start;
        if n > 0 {
            self.spans.push(ElementSpan {
                id: id.to_owned(),
                rows: n,
            });
        }
    }
}

/// The encoded row block: every list in [`ENCODED_KEYS`] order (empty ones included; the writer leaves them out) and
/// the strings.
#[derive(Clone, Debug)]
pub struct Encoded {
    /// The lists.
    pub lists: Vec<EncodedList>,
    /// The strings.
    pub strings: StringPool,
}

/// An integer cell.
fn int(v: impl Into<i64>) -> Result<Number> {
    Ok(Number::int(v.into())?)
}

/// A lattice cell.
fn lat(m: Milli) -> Number {
    Number::Lattice(m)
}

/// An attribute value's cells: its kind, then its value (one cell; a CFrame's six, a Color3's three).
fn attr_cells(strings: &mut StringPool, v: &AttrValue) -> Result<Vec<Number>> {
    let mut out = vec![int(v.kind())?];
    match v {
        AttrValue::Bool(b) => out.push(int(if *b { BOOL_TRUE } else { BOOL_FALSE })?),
        AttrValue::Str(s) => out.push(strings.cell(s)?),
        AttrValue::Number(m) => out.push(lat(*m)),
        AttrValue::CFrame(f) => out.extend(f.0.iter().map(|m| lat(*m))),
        AttrValue::Color3(rgb) => {
            for c in rgb {
                out.push(int(*c)?);
            }
        }
    }
    Ok(out)
}

/// Encodes numbered elements (module doc).
pub fn encode(elements: &[ElementRows], n: &Numbering) -> Result<Encoded> {
    let mut strings = StringPool::new();
    let mut lists: Vec<EncodedList> = ENCODED_KEYS.iter().map(|k| EncodedList::new(k)).collect();
    let [models, attrs, tags, parts, meta, rest @ ..] = lists.as_mut_slice() else {
        return Err(layout_error());
    };
    for (pos, e) in elements.iter().enumerate() {
        let id = e.id.as_str();
        let (m0, a0, t0) = (models.rows.len(), attrs.rows.len(), tags.rows.len());
        for (i, m) in e.models.iter().enumerate() {
            let place = format!("{id} {KEY_MODELS} {}", i + 1);
            let own = n.first_model(pos) + crate::element::count_u32(i)?;
            let parent = n.resolve(pos, Target::Model, &m.parent, &place)?;
            if parent >= own {
                return Err(crate::error::row_error(
                    place,
                    format!("its parent {parent} comes after it ({own}): a parent is written first"),
                ));
            }
            let mut row = vec![strings.cell(&m.name)?, int(parent)?, strings.cell(m.stream.name())?];
            match &m.pivot {
                Some(p) => {
                    row.push(strings.cell(&p.attr)?);
                    row.extend(p.place.iter().map(|v| lat(*v)));
                }
                None => {
                    row.push(int(0)?);
                    row.extend(std::iter::repeat_n(lat(Milli(0)), PIVOT_LEN));
                }
            }
            match (m.level_of_detail, &m.world_pivot) {
                (level, Some(pivot)) => {
                    row.push(match level {
                        Some(l) => strings.cell(l.name())?,
                        None => int(NO_STRING)?,
                    });
                    row.extend(pivot.0.iter().map(|v| lat(*v)));
                }
                (Some(level), None) => row.push(strings.cell(level.name())?),
                (None, None) => {}
            }
            models.rows.push(row);
            for (k, v) in &m.attrs {
                let mut row = vec![int(own)?, strings.cell(k)?];
                row.extend(attr_cells(&mut strings, v)?);
                attrs.rows.push(row);
            }
            for t in &m.tags {
                tags.rows.push(vec![int(own)?, strings.cell(t)?]);
            }
        }
        models.close_span(id, m0);
        attrs.close_span(id, a0);
        tags.close_span(id, t0);
    }
    for (pos, e) in elements.iter().enumerate() {
        let start = parts.rows.len();
        for (i, p) in e.parts.iter().enumerate() {
            let place = format!("{} {KEY_PARTS} {}", e.id, i + 1);
            let mut row = vec![strings.cell(p.shape.name())?];
            row.extend(p.centre.iter().chain(&p.size).chain(&p.angles).map(|v| lat(*v)));
            row.push(strings.cell(p.finish.as_str())?);
            row.push(int(n.meta(pos, p.meta, &place)?)?);
            row.push(strings.cell(p.flags.as_str())?);
            row.push(int(n.resolve(pos, Target::Model, &p.model, &place)?)?);
            parts.rows.push(row);
        }
        parts.close_span(e.id.as_str(), start);
    }
    let mut owner = None;
    let mut start = 0;
    for (m, pos) in n.meta_rows() {
        if owner != Some(*pos) {
            if let Some(o) = owner {
                meta.close_span(elements[o].id.as_str(), start);
            }
            owner = Some(*pos);
            start = meta.rows.len();
        }
        meta.rows.push(vec![
            strings.cell(&m.source_id)?,
            strings.cell(&m.group)?,
            strings.cell(&m.component)?,
            strings.cell(&m.placement)?,
        ]);
    }
    if let Some(o) = owner {
        meta.close_span(elements[o].id.as_str(), start);
    }
    for (key, list) in RowKey::ALL.iter().zip(rest.iter_mut()) {
        for (pos, e) in elements.iter().enumerate() {
            let start = list.rows.len();
            for (i, row) in e.rows(*key).iter().enumerate() {
                let place = format!("{} {} {}", e.id, key.name(), i + 1);
                list.rows.push(encode_row(*key, row, pos, n, &mut strings, &place)?);
            }
            list.close_span(e.id.as_str(), start);
        }
    }
    Ok(Encoded { lists, strings })
}

/// One per-part row's cells.
fn encode_row(
    key: RowKey,
    row: &[Cell],
    pos: usize,
    n: &Numbering,
    strings: &mut StringPool,
    place: &str,
) -> Result<PageRow> {
    if !key.fits(row) {
        return Err(crate::error::row_error(place, "the row doesn't fit its key's fields"));
    }
    let mut out = Vec::with_capacity(key.encoded_width() + key.tail().len());
    for ((_, col), cell) in key.fields().iter().chain(key.tail()).zip(row) {
        match (col, cell) {
            (Col::Ref(t), Cell::Ref(r)) => out.push(int(n.resolve(pos, *t, r, place)?)?),
            (Col::Num, Cell::Num(m)) => out.push(lat(*m)),
            (Col::Str | Col::OptStr, Cell::Str(s)) => out.push(strings.cell(s)?),
            (Col::Bool, Cell::Bool(b)) => out.push(int(if *b { BOOL_TRUE } else { BOOL_FALSE })?),
            (Col::Attr, Cell::Attr(v)) => out.extend(attr_cells(strings, v)?),
            _ => return Err(crate::error::row_error(place, "a cell doesn't fit its column")),
        }
    }
    Ok(out)
}

/// The error for an [`ENCODED_KEYS`] that doesn't start with the Models, ModelAttrs, ModelTags, Parts and Meta lists.
fn layout_error() -> crate::error::SeoulError {
    crate::error::row_error(
        "encode",
        format!(
            "ENCODED_KEYS doesn't start {KEY_MODELS}, {KEY_MODEL_ATTRS}, {KEY_MODEL_TAGS}, {KEY_PARTS}, {KEY_META}"
        ),
    )
}
