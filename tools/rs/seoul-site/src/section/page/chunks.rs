//! The chunk models (design section 4, "Page assembly"; `seoul_landscape_base.Out.model`): each fill writes one Models
//! row per family it uses, named by the bare family; the page numbers each family's parts into `<family><n>` models of
//! `CHUNK` parts (`seoul_plan.py:200`) in `FILL_ORDER`, so a part keeps the Python's family and its chunk follows the
//! Python's count. The chunk models are one element's rows ([`MODELS_KEY`]), each part pointing at its chunk's row;
//! the fills keep only their gate models (`<head name>Door`). The count is over the parts as compacted, so a chunk's
//! first part can differ from the Python's, which counted before its compaction.

use std::collections::BTreeMap;

use seoul_core::assemble::ledger::CHUNK;
use seoul_core::rows::{Cell, Col, ElementWriter, Ref, Stream, Target};
use seoul_core::{ElementId, ElementRows};

use crate::error::SiteError;
use crate::names::ids::SECTION;
use crate::names::rows::family;

/// The page element's kind segment: `seoul.site.page.<key>`, written by page assembly, not by a node.
pub const PAGE_KIND: &str = "page";
/// The chunk models' element key (`seoul.site.page.models`).
pub const MODELS_KEY: &str = "models";

/// The chunk models' element id.
pub fn models_id() -> Result<ElementId, SiteError> {
    Ok(ElementId::of(SECTION, PAGE_KIND, MODELS_KEY)?)
}

/// Whether a fill's model is a chunked family's (every family but the gate models').
fn chunked(name: &str) -> bool {
    family::ALL.contains(&name) && name != family::DOOR
}

/// The fills' family models replaced by chunk models (module doc); `elements` are in `FILL_ORDER`. Returns the chunk
/// models' element.
pub fn rechunk(elements: &mut [ElementRows]) -> Result<ElementRows, SiteError> {
    let id = models_id()?;
    let mut w = ElementWriter::new(id.clone());
    let mut rows: BTreeMap<String, Ref> = BTreeMap::new();
    let mut counts: BTreeMap<String, usize> = BTreeMap::new();
    for e in elements.iter_mut() {
        let names: Vec<String> = e.models.iter().map(|m| m.name.clone()).collect();
        let local_name = |r: &Ref| match r {
            Ref::Local(m) => usize::try_from(*m)
                .ok()
                .and_then(|m| m.checked_sub(1))
                .and_then(|m| names.get(m)),
            _ => None,
        };
        for p in &mut e.parts {
            let Some(name) = local_name(&p.model).filter(|n| chunked(n)) else {
                continue;
            };
            let n = counts.entry(name.clone()).or_insert(0);
            *n += 1;
            let chunk = format!("{name}{}", (*n - 1) / CHUNK + 1);
            let row = match rows.get(&chunk) {
                Some(r) => r.clone(),
                None => {
                    let r = w.model(&chunk, Ref::None, Stream::Atomic, Vec::new(), Vec::new(), None)?;
                    rows.insert(chunk.clone(), r.clone());
                    r
                }
            };
            p.model = match row {
                Ref::Local(i) => Ref::Foreign(id.clone(), i),
                other => other,
            };
        }
        drop_family_models(e)?;
    }
    Ok(w.finish())
}

/// Removes an element's family models (no part names them now) and renumbers its local model references.
fn drop_family_models(e: &mut ElementRows) -> Result<(), SiteError> {
    let mut new_index: BTreeMap<u32, u32> = BTreeMap::new();
    let mut kept = Vec::new();
    for (i, m) in std::mem::take(&mut e.models).into_iter().enumerate() {
        if chunked(&m.name) {
            continue;
        }
        kept.push(m);
        let (old, new) = (u32::try_from(i + 1), u32::try_from(kept.len()));
        if let (Ok(old), Ok(new)) = (old, new) {
            new_index.insert(old, new);
        }
    }
    e.models = kept;
    let id = e.id.to_string();
    let renumber = |r: &mut Ref| -> Result<(), SiteError> {
        if let Ref::Local(i) = r {
            *i = *new_index
                .get(i)
                .ok_or_else(|| SiteError::Name(format!("{id}: model {i} is a family's, still named after the chunking")))?;
        }
        Ok(())
    };
    for p in &mut e.parts {
        renumber(&mut p.model)?;
    }
    for m in &mut e.models {
        renumber(&mut m.parent)?;
    }
    for (key, list) in &mut e.rows {
        for row in list.iter_mut() {
            for ((_, col), cell) in key.fields().iter().zip(row.iter_mut()) {
                if let (Col::Ref(Target::Model), Cell::Ref(r)) = (col, cell) {
                    renumber(r)?;
                }
            }
        }
    }
    Ok(())
}
