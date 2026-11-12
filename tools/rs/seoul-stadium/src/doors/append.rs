//! The closure's rows encoded onto the Stadium pages after every existing row, as `seoul_core::assemble::encode`
//! encodes an element ([`append`]). Models come numbered after every existing model, and a [`Ref::Foreign`] to
//! [`super::page_id`] names an existing row. Strings are interned against the existing list, so a string already
//! there keeps its index. ModelTags takes its `ENCODED_KEYS` place, after ModelAttrs. Parts go on the last page the
//! Parts join names. [`strings_of`] lists the strings an element's rows use, for [`super::page::strip`].

use std::collections::BTreeSet;

use luaupage::{Number, StringPool};
use seoul_core::ElementRows;
use seoul_core::rows::names::{
    BOOL_FALSE, BOOL_TRUE, KEY_META, KEY_MODEL_ATTRS, KEY_MODEL_TAGS, KEY_MODELS, KEY_PARTS, NO_STRING, PIVOT_LEN,
};
use seoul_core::rows::{AttrValue, Ref};

use super::page::{Pages, bad, rows_mut, set_strings, strings};
use super::{DoorsError, page_id};

/// An integer cell.
fn int(v: impl Into<i64>) -> Result<Number, DoorsError> {
    Ok(Number::int(v.into())?)
}

/// The cells of a lattice array.
fn lattice(cells: &[geom::Milli]) -> impl Iterator<Item = Number> + '_ {
    cells.iter().map(|m| Number::Lattice(*m))
}

/// A reference's index on the page: `base` plus a local row's, an existing row's own.
fn index(r: &Ref, base: usize) -> Result<Number, DoorsError> {
    let page = page_id()?;
    match r {
        Ref::None => int(0),
        Ref::Local(i) => int(i64::try_from(base).map_err(|_| bad("a count past i64"))? + i64::from(*i)),
        Ref::Foreign(id, i) if *id == page => int(*i),
        Ref::Foreign(id, _) => Err(bad(format!("a reference to {id}, not the committed page"))),
    }
}

/// An attribute's cells after its name: its kind, then its value.
fn attr(pool: &mut StringPool, v: &AttrValue) -> Result<Vec<Number>, DoorsError> {
    let mut out = vec![int(v.kind())?];
    match v {
        AttrValue::Bool(b) => out.push(int(if *b { BOOL_TRUE } else { BOOL_FALSE })?),
        AttrValue::Str(s) => out.push(pool.cell(s)?),
        AttrValue::Number(m) => out.push(Number::Lattice(*m)),
        AttrValue::CFrame(f) => out.extend(lattice(&f.0)),
        AttrValue::Color3(rgb) => {
            for c in rgb {
                out.push(int(*c)?);
            }
        }
    }
    Ok(out)
}

/// Appends `rows` after every existing row (module doc).
pub fn append(pages: &mut Pages, rows: &ElementRows) -> Result<(), DoorsError> {
    let pm = pages.parts_module()?;
    let section = pages.map_mut(0)?;
    let mut pool = StringPool::new();
    for (i, s) in strings(section)?.iter().enumerate() {
        if usize::try_from(pool.intern(s)?).ok() != Some(i + 1) {
            return Err(bad(format!("the Strings list holds {s:?} twice")));
        }
    }
    let base_models = rows_mut(section, KEY_MODELS)?.len();
    let base_meta = rows_mut(section, KEY_META)?.len();
    let (mut models, mut attrs, mut tags) = (vec![], vec![], vec![]);
    for (i, m) in rows.models.iter().enumerate() {
        let own = int(i64::try_from(base_models + i + 1).map_err(|_| bad("too many models"))?)?;
        let mut row = vec![
            pool.cell(&m.name)?,
            index(&m.parent, base_models)?,
            pool.cell(m.stream.name())?,
        ];
        if m.pivot.is_some() {
            return Err(bad("a closure model with a pivot attribute"));
        }
        row.push(int(0)?);
        row.extend(std::iter::repeat_n(Number::Lattice(geom::Milli(0)), PIVOT_LEN));
        if let Some(w) = &m.world_pivot {
            row.push(match m.level_of_detail {
                Some(l) => pool.cell(l.name())?,
                None => int(NO_STRING)?,
            });
            row.extend(lattice(&w.0));
        } else if let Some(l) = m.level_of_detail {
            row.push(pool.cell(l.name())?);
        }
        models.push(row);
        for (k, v) in &m.attrs {
            let mut a = vec![own, pool.cell(k)?];
            a.extend(attr(&mut pool, v)?);
            attrs.push(a);
        }
        for t in &m.tags {
            tags.push(vec![own, pool.cell(t)?]);
        }
    }
    let mut parts = vec![];
    for p in &rows.parts {
        let mut row = vec![pool.cell(p.shape.name())?];
        row.extend(lattice(&p.centre).chain(lattice(&p.size)).chain(lattice(&p.angles)));
        row.push(pool.cell(p.finish.as_str())?);
        row.push(int(
            i64::try_from(base_meta).map_err(|_| bad("too many Meta rows"))? + i64::from(p.meta)
        )?);
        row.push(pool.cell(p.flags.as_str())?);
        row.push(index(&p.model, base_models)?);
        parts.push(row);
    }
    let mut meta = vec![];
    for m in &rows.meta {
        meta.push(vec![
            pool.cell(&m.source_id)?,
            pool.cell(&m.group)?,
            pool.cell(&m.component)?,
            pool.cell(&m.placement)?,
        ]);
    }
    rows_mut(section, KEY_MODELS)?.extend(models);
    rows_mut(section, KEY_MODEL_ATTRS)?.extend(attrs);
    if !tags.is_empty() {
        rows_mut(section, KEY_MODEL_TAGS)?.extend(tags);
    }
    rows_mut(section, KEY_META)?.extend(meta);
    let list: Vec<String> = (1..=pool.len())
        .map(|i| u32::try_from(i).ok().and_then(|i| pool.get(i)).map(str::to_owned))
        .collect::<Option<_>>()
        .ok_or_else(|| bad("a string index past the pool"))?;
    set_strings(section, &list)?;
    rows_mut(pages.map_mut(pm)?, KEY_PARTS)?.extend(parts);
    Ok(())
}

/// The strings an element's rows use.
#[must_use]
pub fn strings_of(rows: &ElementRows) -> BTreeSet<String> {
    let mut out = BTreeSet::new();
    for m in &rows.models {
        out.extend([m.name.clone(), m.stream.name().to_owned()]);
        for (k, v) in &m.attrs {
            out.insert(k.clone());
            if let AttrValue::Str(s) = v {
                out.insert(s.clone());
            }
        }
        out.extend(m.tags.iter().cloned());
    }
    for p in &rows.parts {
        out.extend([
            p.shape.name().to_owned(),
            p.finish.as_str().to_owned(),
            p.flags.as_str().to_owned(),
        ]);
    }
    for m in &rows.meta {
        out.extend([
            m.source_id.clone(),
            m.group.clone(),
            m.component.clone(),
            m.placement.clone(),
        ]);
    }
    out
}
