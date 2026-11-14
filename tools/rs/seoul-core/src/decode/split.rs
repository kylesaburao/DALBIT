//! A decoded section cut into elements: the reader's side of the element model, for the round trip and the diff
//! report, which group the Python's rows as the Rust sections will (the plan's "The diff report": by Meta sourceId).
//!
//! - The section's models form one element, `seoul.<section>.models.all`, in their order (models are shared by parts
//!   of many sources, and a (name, parent) pair isn't unique, so a model has no source of its own).
//! - Each part goes to the element its [`Grouping`] gives: by its Meta row's sourceId (`seoul.<section>.source.<id>`),
//!   or by runs of consecutive parts of one sourceId in the page order (`seoul.<section>.run.r<n>`, numbered so id
//!   order is page order).
//! - Each Meta row goes with the parts that use it (copied into every element that uses it: assembly gives one tuple
//!   one row); an unused one goes to its sourceId's element ([`Grouping::Source`]) or to the element of the Meta row
//!   before it ([`Grouping::Runs`]). An element's Meta rows keep their page order.
//! - Each per-part row goes to the element of the first part it names (a beam's part0, a gate's carrier, a seat's
//!   part), in page order; a row that names no part (a Scripts row) goes to the element of the model it names, the
//!   models element.
//! - A reference to a row of the same element is local; to another element's, foreign; a part's model is always the
//!   models element's.

use std::collections::BTreeMap;

use crate::element::{ElementId, ElementRows, count_u32};
use crate::error::{Result, row_error};
use crate::rows::{Cell, Col, Ref, RowKey, Target};

/// The models element's kind and key.
pub const MODELS_KIND: &str = "models";
/// Its key.
pub const MODELS_KEY: &str = "all";
/// The kind of a sourceId's element.
pub const SOURCE_KIND: &str = "source";
/// The kind of a run's element.
pub const RUN_KIND: &str = "run";
/// A run's key prefix.
pub const RUN_PREFIX: &str = "r";
/// The kind of the parts with no Meta row.
pub const NO_META_KIND: &str = "nometa";
/// Its key.
pub const NO_META_KEY: &str = "all";

/// How parts are grouped into elements.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Grouping {
    /// One element per Meta sourceId.
    Source,
    /// One element per run of consecutive parts of one sourceId (page order kept).
    Runs,
}

/// Where a global row went: its element's position and its local index (from 1).
#[derive(Clone, Copy, Debug)]
struct Home {
    element: usize,
    local: u32,
}

/// The elements being filled.
struct Builder {
    ids: Vec<ElementId>,
    by_id: BTreeMap<ElementId, usize>,
    rows: Vec<ElementRows>,
}

impl Builder {
    fn element(&mut self, id: ElementId) -> usize {
        if let Some(&i) = self.by_id.get(&id) {
            return i;
        }
        self.by_id.insert(id.clone(), self.ids.len());
        self.rows.push(ElementRows::new(id.clone()));
        self.ids.push(id);
        self.ids.len() - 1
    }

    /// A global row's reference from element `from`.
    fn reference(&self, from: usize, home: Home) -> Ref {
        if home.element == from {
            Ref::Local(home.local)
        } else {
            Ref::Foreign(self.ids[home.element].clone(), home.local)
        }
    }
}

/// The home of a 1-based global index in `homes`.
fn home_of(homes: &[Home], g: u32, place: &str) -> Result<Home> {
    usize::try_from(g)
        .ok()
        .and_then(|g| g.checked_sub(1))
        .and_then(|g| homes.get(g))
        .copied()
        .ok_or_else(|| row_error(place, format!("{g} names no row")))
}

/// Cuts a decoded section's rows (global references) into elements (module doc), in id order.
pub fn split(section: &str, whole: &ElementRows, grouping: Grouping) -> Result<Vec<ElementRows>> {
    let mut b = Builder {
        ids: Vec::new(),
        by_id: BTreeMap::new(),
        rows: Vec::new(),
    };
    let models_at = if whole.models.is_empty() {
        None
    } else {
        let at = b.element(ElementId::of(section, MODELS_KIND, MODELS_KEY)?);
        b.rows[at].models = whole.models.clone();
        Some(at)
    };
    let part_ids = part_elements(section, whole, grouping)?;
    let mut part_homes = Vec::with_capacity(whole.parts.len());
    let mut meta_users: Vec<Option<usize>> = vec![None; whole.meta.len()];
    for (p, id) in whole.parts.iter().zip(&part_ids) {
        let at = b.element(id.clone());
        b.rows[at].parts.push(p.clone());
        part_homes.push(Home {
            element: at,
            local: count_u32(b.rows[at].parts.len())?,
        });
        if let Some(u) = usize::try_from(p.meta)
            .ok()
            .and_then(|m| m.checked_sub(1))
            .and_then(|slot| meta_users.get_mut(slot))
        {
            u.get_or_insert(at);
        }
    }
    let meta_elements = meta_homes(section, whole, grouping, &meta_users, &mut b)?;
    // Each element's Meta rows: those it was given and those its parts use, in page order.
    let mut wanted: Vec<Vec<usize>> = vec![Vec::new(); b.rows.len()];
    for (m, at) in meta_elements.iter().enumerate() {
        wanted[*at].push(m);
    }
    for (p, home) in whole.parts.iter().zip(&part_homes) {
        if let Some(m) = usize::try_from(p.meta).ok().and_then(|m| m.checked_sub(1)) {
            wanted[home.element].push(m);
        }
    }
    let mut local_meta: Vec<BTreeMap<usize, u32>> = vec![BTreeMap::new(); b.rows.len()];
    for (at, list) in wanted.iter_mut().enumerate() {
        list.sort_unstable();
        list.dedup();
        for (i, m) in list.iter().enumerate() {
            b.rows[at].meta.push(whole.meta[*m].clone());
            local_meta[at].insert(*m, count_u32(i + 1)?);
        }
    }
    for (home, p) in part_homes.iter().zip(&whole.parts) {
        let model = match p.model {
            Ref::Local(g) => {
                let models_at = models_at.ok_or_else(|| row_error(section, format!("a part names model {g}")))?;
                b.reference(
                    home.element,
                    Home {
                        element: models_at,
                        local: g,
                    },
                )
            }
            _ => p.model.clone(),
        };
        let part = &mut b.rows[home.element].parts[(home.local - 1) as usize];
        part.model = model;
        part.meta = match usize::try_from(p.meta).ok().and_then(|m| m.checked_sub(1)) {
            Some(m) => local_meta[home.element].get(&m).copied().unwrap_or(0),
            None => 0,
        };
    }
    let mut target_homes: BTreeMap<Target, Vec<Home>> = BTreeMap::new();
    target_homes.insert(Target::Part, part_homes);
    if let Some(at) = models_at {
        let homes = (1..=whole.models.len())
            .map(|i| count_u32(i).map(|local| Home { element: at, local }))
            .collect::<Result<Vec<_>>>()?;
        target_homes.insert(Target::Model, homes);
    }
    for key in RowKey::ALL {
        let mut homes = Vec::new();
        for (i, row) in whole.rows(key).iter().enumerate() {
            let place = format!("{section} {} row {}", key.name(), i + 1);
            let at = anchor(key, row, &target_homes, &place)?;
            let mut cells = Vec::with_capacity(row.len());
            for ((_, col), cell) in key.fields().iter().chain(key.tail()).zip(row) {
                cells.push(match (col, cell) {
                    (Col::Ref(t), Cell::Ref(Ref::Local(g))) => {
                        let list = target_homes.get(t).map_or(&[][..], Vec::as_slice);
                        Cell::Ref(b.reference(at, home_of(list, *g, &place)?))
                    }
                    _ => cell.clone(),
                });
            }
            let local = b.rows[at].push_row(key, cells)?;
            homes.push(Home { element: at, local });
        }
        if let Some(t) = key.as_target() {
            target_homes.insert(t, homes);
        }
    }
    let mut out = b.rows;
    out.sort_by(|a, b| a.id.cmp(&b.id));
    Ok(out)
}

/// The element of the first part a per-part row names, else of the first model it names (a Scripts row's), else of
/// the attachment or the light it names (a mark's).
fn anchor(key: RowKey, row: &[Cell], homes: &BTreeMap<Target, Vec<Home>>, place: &str) -> Result<usize> {
    // A part or a model first; a mark (AttachTags to LightAttrs) names only its attachment or its light, and goes
    // with that row's element.
    for target in [Target::Part, Target::Model, Target::Attachment, Target::Light] {
        for ((_, col), cell) in key.fields().iter().zip(row) {
            if let (Col::Ref(t), Cell::Ref(Ref::Local(g))) = (col, cell)
                && *t == target
            {
                let list = homes.get(&target).map_or(&[][..], Vec::as_slice);
                return Ok(home_of(list, *g, place)?.element);
            }
        }
    }
    Err(row_error(place, "the row names no part, model, attachment or light"))
}

/// Each part's element id.
fn part_elements(section: &str, whole: &ElementRows, grouping: Grouping) -> Result<Vec<ElementId>> {
    let source = |meta: u32| -> Option<&str> {
        let m = usize::try_from(meta).ok()?.checked_sub(1)?;
        whole.meta.get(m).map(|m| m.source_id.as_str())
    };
    match grouping {
        Grouping::Source => whole
            .parts
            .iter()
            .map(|p| match source(p.meta) {
                Some(s) => ElementId::of(section, SOURCE_KIND, s),
                None => ElementId::of(section, NO_META_KIND, NO_META_KEY),
            })
            .collect(),
        Grouping::Runs => {
            let mut runs = Vec::with_capacity(whole.parts.len());
            let mut count = 0usize;
            for (i, p) in whole.parts.iter().enumerate() {
                if i == 0 || source(p.meta) != source(whole.parts[i - 1].meta) {
                    count += 1;
                }
                runs.push(count);
            }
            let width = count.to_string().len();
            runs.into_iter()
                .map(|r| ElementId::of(section, RUN_KIND, &format!("{RUN_PREFIX}{r:0width$}")))
                .collect()
        }
    }
}

/// Each Meta row's element: its first user's, else by the grouping's rule for an unused row (module doc).
fn meta_homes(
    section: &str,
    whole: &ElementRows,
    grouping: Grouping,
    users: &[Option<usize>],
    b: &mut Builder,
) -> Result<Vec<usize>> {
    let mut out = Vec::with_capacity(users.len());
    for (m, user) in users.iter().enumerate() {
        let at = match (user, grouping) {
            (Some(at), _) => *at,
            (None, Grouping::Source) => b.element(ElementId::of(section, SOURCE_KIND, &whole.meta[m].source_id)?),
            (None, Grouping::Runs) => match out.last() {
                Some(prev) => *prev,
                None => match users.iter().flatten().next() {
                    Some(first) => *first,
                    None => b.element(ElementId::of(section, RUN_KIND, &format!("{RUN_PREFIX}0"))?),
                },
            },
        };
        out.push(at);
    }
    Ok(out)
}
