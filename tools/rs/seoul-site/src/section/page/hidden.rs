//! The section's hidden pass (design section 4, "Page assembly"): the Python compacts the whole Site at once
//! (`seoul_plan.py:829`), so a part wholly inside another fill's opaque part goes; each fill's own compaction ran in
//! its node (`fills::out::Out::finish`), so this pass drops a part only for a container of another element. It uses
//! seoul-core's compaction rule (`compact::hidden::hides`, on rows numbered across the section in `FILL_ORDER`, the
//! Python's page order, so ties break as there). A part another row names, a part in a gate's model (a door leaf),
//! one with a size that isn't positive and a thin one are never dropped; only an opaque box no row protects contains.

use std::collections::{BTreeMap, BTreeSet};

use seoul_core::compact::hidden::{BoxFrame, CRow, Grid, hides};
use seoul_core::rows::{Cell, Col, Finish, Ref, RowKey, Shape, Target};
use seoul_core::{ElementRows, SeoulError};

use crate::error::SiteError;

/// The local part indices an element's per-part rows name, and its gates' models.
fn protected_refs(e: &ElementRows) -> (BTreeSet<u32>, BTreeSet<Ref>) {
    let (mut parts, mut models) = (BTreeSet::new(), BTreeSet::new());
    for key in RowKey::ALL {
        for row in e.rows(key) {
            for ((_, col), cell) in key.fields().iter().zip(row) {
                match (col, cell) {
                    (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) => {
                        parts.insert(*i);
                    }
                    (Col::Ref(Target::Model), Cell::Ref(m)) if key == RowKey::Gates => {
                        models.insert(m.clone());
                    }
                    _ => {}
                }
            }
        }
    }
    (parts, models)
}

/// One part across the section: its element, its local index (from 1) and whether a row protects it.
struct At {
    element: usize,
    local: u32,
    protected: bool,
}

/// Drops from each element the parts another element's opaque box hides (module doc), `opaque` saying which finishes
/// hide; returns how many went from each element, in order.
pub fn hide_across(elements: &mut [ElementRows], opaque: &dyn Fn(&Finish) -> bool) -> Result<Vec<usize>, SiteError> {
    let mut rows = Vec::new();
    let mut at = Vec::new();
    for (k, e) in elements.iter().enumerate() {
        let (parts, models) = protected_refs(e);
        for (i, p) in e.parts.iter().enumerate() {
            let local = u32::try_from(i + 1).map_err(|_| SiteError::Name(format!("{}: too many parts", e.id)))?;
            let component = usize::try_from(p.meta)
                .ok()
                .and_then(|m| m.checked_sub(1))
                .and_then(|m| e.meta.get(m))
                .map(|m| m.component.clone())
                .unwrap_or_default();
            let row = CRow::new(rows.len() + 1, p.clone(), component);
            let protected = row.degenerate() || parts.contains(&local) || models.contains(&p.model);
            at.push(At {
                element: k,
                local,
                protected,
            });
            rows.push(row);
        }
    }
    let mut grid = Grid::default();
    let mut frames: BTreeMap<usize, BoxFrame> = BTreeMap::new();
    for (n, r) in rows.iter().enumerate() {
        if !at[n].protected && r.part.shape == Shape::Box && opaque(&r.part.finish) {
            frames.insert(n, r.frame());
            grid.add(n, r);
        }
    }
    let mut gone: Vec<BTreeSet<u32>> = vec![BTreeSet::new(); elements.len()];
    for (n, r) in rows.iter().enumerate() {
        if at[n].protected || r.thin() {
            continue;
        }
        let centre = [0, 1, 2].map(|a| (r.lo[a] + r.hi[a]) / 2.0);
        let mut near = grid.near(centre);
        near.sort_unstable();
        near.dedup();
        let hidden = near
            .into_iter()
            .any(|c| at[c].element != at[n].element && frames.get(&c).is_some_and(|f| hides(&rows[c], f, r)));
        if hidden {
            gone[at[n].element].insert(at[n].local);
        }
    }
    for (e, drop) in elements.iter_mut().zip(&gone) {
        if !drop.is_empty() {
            remove(e, drop)?;
        }
    }
    Ok(gone.iter().map(BTreeSet::len).collect())
}

/// Removes the parts `drop` (local indices, none of them named by a row) and renumbers the rows' part references.
fn remove(e: &mut ElementRows, drop: &BTreeSet<u32>) -> Result<(), SiteError> {
    let mut new_index = BTreeMap::new();
    let mut kept = Vec::with_capacity(e.parts.len() - drop.len());
    for (i, p) in e.parts.drain(..).enumerate() {
        let local = u32::try_from(i + 1).map_err(|_| SiteError::Name(format!("{}: too many parts", e.id)))?;
        if drop.contains(&local) {
            continue;
        }
        kept.push(p);
        new_index.insert(local, u32::try_from(kept.len()).unwrap_or(u32::MAX));
    }
    e.parts = kept;
    let id = e.id.to_string();
    for (key, list) in &mut e.rows {
        for row in list.iter_mut() {
            for ((_, col), cell) in key.fields().iter().zip(row.iter_mut()) {
                if let (Col::Ref(Target::Part), Cell::Ref(Ref::Local(i))) = (col, &mut *cell) {
                    *i = *new_index.get(i).ok_or_else(|| {
                        SiteError::Core(SeoulError::Compact {
                            element: id.clone(),
                            reason: format!("Parts row {i}, which a row names, was dropped as hidden"),
                        })
                    })?;
                }
            }
        }
    }
    Ok(())
}
