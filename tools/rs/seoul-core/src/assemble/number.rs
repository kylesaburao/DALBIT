//! The global numbering of a section's elements, in element-id order: each list's rows are the elements' rows back to
//! back, so an element's local row i is its list's offset plus i; Meta rows are de-duplicated by their tuple, numbered
//! as first met (element order, then the element's own Meta order, its unused rows included), as `RowWriter.meta`
//! returns the same index for the same tuple.
//!
//! A numbering of some of a section's elements (a page of them, [`super::grouped`]) made [`Numbering::with_links`]
//! takes a reference to an element it doesn't number as a link ([`Index::Link`]) for the page to carry; the section's
//! whole numbering has checked it names a row.

use std::collections::BTreeMap;

use crate::element::{ElementId, ElementRows, count_u32};
use crate::error::{Result, SeoulError};
use crate::rows::{Meta, Ref, RowKey, Target};

/// The numbering of a sorted set of elements.
#[derive(Clone, Debug)]
pub struct Numbering {
    /// Each element's position.
    index: BTreeMap<ElementId, usize>,
    /// Per element, its models' offset.
    models: Vec<u32>,
    /// Per element, its parts' offset.
    parts: Vec<u32>,
    /// Per key, per element, its rows' offset.
    rows: BTreeMap<RowKey, Vec<u32>>,
    /// Per element, its local Meta rows' global indices.
    meta: Vec<Vec<u32>>,
    /// The global Meta rows, in order, with the element that first gave each.
    meta_rows: Vec<(Meta, usize)>,
    /// The lengths of each element's lists, for checking references.
    lens: Vec<Lens>,
    /// Whether a reference to an element not numbered here is a link ([`Numbering::locate`]); else an error.
    links: bool,
}

/// Where a reference points: a row of the numbered elements (its index, 0 for none), or row `index` (from 1) of an
/// element they don't hold.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum Index {
    /// A row here.
    Row(u32),
    /// A row of another element.
    Link(ElementId, u32),
}

/// One element's list lengths.
#[derive(Clone, Debug, Default)]
struct Lens {
    models: usize,
    parts: usize,
    attachments: usize,
    tablet_places: usize,
    lights: usize,
}

impl Numbering {
    /// Numbers `elements`, which are in id order with no id twice (an error otherwise).
    pub fn new(elements: &[ElementRows]) -> Result<Self> {
        let mut index = BTreeMap::new();
        for (i, e) in elements.iter().enumerate() {
            if i > 0 && elements[i - 1].id >= e.id {
                return Err(SeoulError::Element {
                    id: e.id.to_string(),
                    reason: "elements must be in id order with no id twice".to_owned(),
                });
            }
            index.insert(e.id.clone(), i);
        }
        let mut n = Self {
            index,
            models: Vec::with_capacity(elements.len()),
            parts: Vec::with_capacity(elements.len()),
            rows: RowKey::ALL
                .iter()
                .map(|k| (*k, Vec::with_capacity(elements.len())))
                .collect(),
            meta: Vec::with_capacity(elements.len()),
            meta_rows: Vec::new(),
            lens: Vec::with_capacity(elements.len()),
            links: false,
        };
        let (mut models, mut parts) = (0usize, 0usize);
        let mut rows: BTreeMap<RowKey, usize> = RowKey::ALL.iter().map(|k| (*k, 0)).collect();
        let mut seen: BTreeMap<&Meta, u32> = BTreeMap::new();
        for (pos, e) in elements.iter().enumerate() {
            n.models.push(count_u32(models)?);
            n.parts.push(count_u32(parts)?);
            models += e.models.len();
            parts += e.parts.len();
            for (key, offsets) in &mut n.rows {
                let at = rows.entry(*key).or_default();
                offsets.push(count_u32(*at)?);
                *at += e.rows(*key).len();
            }
            let mut local = Vec::with_capacity(e.meta.len());
            for m in &e.meta {
                let g = match seen.get(m) {
                    Some(g) => *g,
                    None => {
                        n.meta_rows.push((m.clone(), pos));
                        let g = count_u32(n.meta_rows.len())?;
                        seen.insert(m, g);
                        g
                    }
                };
                local.push(g);
            }
            n.meta.push(local);
            n.lens.push(Lens {
                models: e.models.len(),
                parts: e.parts.len(),
                attachments: e.rows(RowKey::Attachments).len(),
                tablet_places: e.rows(RowKey::TabletPlaces).len(),
                lights: e.rows(RowKey::Lights).len(),
            });
        }
        Ok(n)
    }

    /// This numbering with a reference to an element it doesn't number taken as a link (module doc).
    #[must_use]
    pub fn with_links(mut self) -> Self {
        self.links = true;
        self
    }

    /// A reference from element `pos` into list `target`: [`Numbering::resolve`]'s row, or a link to an element not
    /// numbered here when the numbering takes links.
    pub fn locate(&self, pos: usize, target: Target, r: &Ref, place: &str) -> Result<Index> {
        if let Ref::Foreign(id, i) = r
            && self.links
            && self.position(id).is_none()
        {
            return Ok(Index::Link(id.clone(), *i));
        }
        self.resolve(pos, target, r, place).map(Index::Row)
    }

    /// The position of an element, by id.
    #[must_use]
    pub fn position(&self, id: &ElementId) -> Option<usize> {
        self.index.get(id).copied()
    }

    /// The global Meta rows in order, each with the position of the element that first gave it.
    #[must_use]
    pub fn meta_rows(&self) -> &[(Meta, usize)] {
        &self.meta_rows
    }

    /// Element `pos`'s local Meta row `local` (from 1; 0 is none) as its global index.
    pub fn meta(&self, pos: usize, local: u32, place: &str) -> Result<u32> {
        if local == 0 {
            return Ok(0);
        }
        let at = usize::try_from(local - 1).ok();
        at.and_then(|i| self.meta[pos].get(i))
            .copied()
            .ok_or_else(|| bad_ref(place, &format!("Meta {local} isn't one of the element's Meta rows")))
    }

    /// The first global index (from 1) of element `pos`'s parts.
    #[must_use]
    pub fn first_part(&self, pos: usize) -> u32 {
        self.parts[pos] + 1
    }

    /// The first global index (from 1) of element `pos`'s models.
    #[must_use]
    pub fn first_model(&self, pos: usize) -> u32 {
        self.models[pos] + 1
    }

    /// A reference from element `pos` into list `target` as its global index (0 for none); an error when it names no
    /// row.
    pub fn resolve(&self, pos: usize, target: Target, r: &Ref, place: &str) -> Result<u32> {
        let (at, i) = match r {
            Ref::None => return Ok(0),
            Ref::Local(i) => (pos, *i),
            Ref::Foreign(id, i) => {
                let at = self
                    .position(id)
                    .ok_or_else(|| bad_ref(place, &format!("element {id} isn't in the section")))?;
                (at, *i)
            }
        };
        let lens = &self.lens[at];
        let (offset, len) = match target {
            Target::Model => (self.models[at], lens.models),
            Target::Part => (self.parts[at], lens.parts),
            Target::Attachment => (self.rows[&RowKey::Attachments][at], lens.attachments),
            Target::TabletPlace => (self.rows[&RowKey::TabletPlaces][at], lens.tablet_places),
            Target::Light => (self.rows[&RowKey::Lights][at], lens.lights),
        };
        if i == 0 || usize::try_from(i).map_or(true, |i| i > len) {
            return Err(bad_ref(
                place,
                &format!("{target:?} {i} of {r:?} isn't a row (1..{len})"),
            ));
        }
        Ok(offset + i)
    }
}

/// A reference error.
fn bad_ref(place: &str, reason: &str) -> SeoulError {
    SeoulError::Row {
        place: place.to_owned(),
        reason: reason.to_owned(),
    }
}
