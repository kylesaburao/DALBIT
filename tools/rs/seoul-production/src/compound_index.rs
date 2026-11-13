//! `production.compound_index.main` (layer 1, package PR1): each compound member (every `PRODUCTION_ROLES` object) with
//! its compound, the plinth nearest it, and the plan y its compound moves by (`COMPOUND_SHIFT_Y`): the one pass that
//! replaces the Python's `_role` and `_by_compound` re-scans (`seoul_production.py:436-465`).
//!
//! - [`compound_index`] and [`index_of`]: the index, from the archive or from any set of objects; a member's compound
//!   is the plinth nearest its middle ([`mid`]) in archive metres, the first of equals in id order (`min`'s);
//! - [`moved`]: a member moved by its compound's shift, through the archive step that moves a plan point by plan y
//!   ([`archive_step`], `_archive_step`), so the moved archive object reads as the Python's `_moved` copy;
//! - [`CompoundObjects`]: one compound's moved members by role, in id order (`_by_compound`'s lists).

use std::collections::BTreeMap;

use geom::Vec2;
use geom::pymath::dist_312;
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::archive::{Archive, Geometry, Object};
use seoul_core::facts::production::{CompoundIndex, CompoundMember};
use seoul_core::frames::Frames;
use seoul_core::{ElementId, ElementRows};

use crate::compounds::detail::{meta, role, shift_y};
use crate::error::{ProductionError, Result};
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{COMPOUND_INDEX, Layer};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};

/// Where an archive object read from a node's inputs comes from, in a parse error.
pub const SOURCE_PLACE: &str = "a compound node's input";

/// An error naming its reason.
fn name_error(reason: String) -> ProductionError {
    ProductionError::Name(reason)
}

/// `_mid`: a box's centre, a point's position, a beam's middle (metres); an error for another kind.
pub fn mid(obj: &Object) -> Result<[f64; 3]> {
    match &obj.geometry {
        Geometry::Box { center, .. } => Ok(*center),
        Geometry::Point { position_m } => Ok(*position_m),
        Geometry::Beam { start, end, .. } => Ok([
            (start[0] + end[0]) / 2.0,
            (start[1] + end[1]) / 2.0,
            (start[2] + end[2]) / 2.0,
        ]),
        _ => Err(name_error(format!("{}: no middle for a {} object", obj.id, obj.kind))),
    }
}

/// A box object's centre, size and turn (metres, degrees); an error for another kind.
pub fn box_of(obj: &Object) -> Result<([f64; 3], [f64; 3], f64)> {
    match &obj.geometry {
        Geometry::Box {
            center,
            size,
            rotation_z_deg,
        } => Ok((*center, *size, *rotation_z_deg)),
        _ => Err(name_error(format!("{}: not a box", obj.id))),
    }
}

/// A beam object's start, end, section width and height (metres); an error for another kind.
pub fn beam_of(obj: &Object) -> Result<([f64; 3], [f64; 3], f64, f64)> {
    match &obj.geometry {
        Geometry::Beam {
            start,
            end,
            section_width_m,
            section_height_m,
        } => Ok((*start, *end, *section_width_m, *section_height_m)),
        _ => Err(name_error(format!("{}: not a beam", obj.id))),
    }
}

/// An integer metadata value.
pub fn meta_u32(obj: &Object, key: &str) -> Result<u32> {
    obj.meta(key)
        .and_then(|v| v.as_u64())
        .and_then(|n| u32::try_from(n).ok())
        .ok_or_else(|| name_error(format!("{}: metadata {key} isn't a count", obj.id)))
}

/// A number metadata value.
pub fn meta_f64(obj: &Object, key: &str) -> Result<f64> {
    obj.meta(key)
        .and_then(|v| v.as_f64())
        .ok_or_else(|| name_error(format!("{}: metadata {key} isn't a number", obj.id)))
}

/// The compound (`tower_index`) of the plinth whose centre is nearest `m` in plan, the first of equals.
pub fn nearest_plinth(plinths: &[&Object], m: [f64; 3]) -> Result<u32> {
    let at = Vec2::new(m[0], m[1]);
    let mut best: Option<(f64, &Object)> = None;
    for &p in plinths {
        let (c, _, _) = box_of(p)?;
        let d = dist_312(at, Vec2::new(c[0], c[1]));
        if best.is_none_or(|(b, _)| d < b) {
            best = Some((d, p));
        }
    }
    let (_, p) = best.ok_or_else(|| name_error("no compound plinth".to_owned()))?;
    meta_u32(p, meta::TOWER_INDEX)
}

/// The index of `objects` (any order; those of no `PRODUCTION_ROLES` role ignored): by role in `PRODUCTION_ROLES`'
/// order, then by id.
pub fn index_of(objects: &[&Object]) -> Result<CompoundIndex> {
    let mut sorted: Vec<&Object> = objects.to_vec();
    sorted.sort_by(|a, b| a.id.cmp(&b.id));
    let plinths: Vec<&Object> = sorted.iter().copied().filter(|o| o.role == role::PLINTH).collect();
    let mut members = Vec::new();
    for r in role::PRODUCTION_ROLES {
        for obj in sorted.iter().filter(|o| o.role == r) {
            let compound = nearest_plinth(&plinths, mid(obj)?)?;
            members.push(CompoundMember {
                id: obj.id.clone(),
                role: obj.role.clone(),
                compound,
                shift_y: shift_y(compound),
            });
        }
    }
    Ok(CompoundIndex { members })
}

/// `compound_index(&Archive)`: every compound member of the archive with its compound and shift.
pub fn compound_index(archive: &Archive) -> Result<CompoundIndex> {
    let objects: Vec<&Object> = role::PRODUCTION_ROLES.iter().flat_map(|r| archive.role(r)).collect();
    index_of(&objects)
}

/// The compounds of an index, in order (`_plinths`' `tower_index` order).
#[must_use]
pub fn compounds(index: &CompoundIndex) -> Vec<u32> {
    let mut out: Vec<u32> = index
        .members
        .iter()
        .filter(|m| m.role == role::PLINTH)
        .map(|m| m.compound)
        .collect();
    out.sort_unstable();
    out
}

/// `_archive_step(ctx, dx, dy)`: the archive (x, y) step in metres that moves a point by plan (dx, dy) studs.
#[must_use]
pub fn archive_step(frames: &Frames, dx: f64, dy: f64) -> (f64, f64) {
    let o = frames.xy(0.0, 0.0);
    let (ax, ay) = (frames.xy(1.0, 0.0), frames.xy(0.0, 1.0));
    let (a, c) = (ax.x - o.x, ax.y - o.y);
    let (b, d) = (ay.x - o.x, ay.y - o.y);
    let det = a * d - b * c;
    ((d * dx - b * dy) / det, (a * dy - c * dx) / det)
}

/// `_moved`: a copy of `obj` with its centre, start and end moved by plan `dy` studs along plan y; `obj` as it is when
/// `dy` is 0 (`_role`'s `dy != 0`).
#[must_use]
pub fn moved(frames: &Frames, obj: &Object, dy: f64) -> Object {
    let mut out = obj.clone();
    if dy == 0.0 {
        return out;
    }
    let (sx, sy) = archive_step(frames, 0.0, dy);
    let step = |p: &mut [f64; 3]| {
        p[0] += sx;
        p[1] += sy;
    };
    match &mut out.geometry {
        Geometry::Box { center, .. } => step(center),
        Geometry::Beam { start, end, .. } => {
            step(start);
            step(end);
        }
        _ => {}
    }
    out
}

/// One compound's members, moved by its shift, by role, each list in id order (`_by_compound(ctx, role)[n]`).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct CompoundObjects {
    /// The compound.
    pub n: u32,
    by_role: BTreeMap<String, Vec<Object>>,
}

impl CompoundObjects {
    /// Compound `n`'s members among `objects` (any order, a superset allowed), as the index places them, moved.
    pub fn new(frames: &Frames, index: &CompoundIndex, objects: &[&Object], n: u32) -> Result<Self> {
        let mut by_role: BTreeMap<String, Vec<Object>> = BTreeMap::new();
        for m in index.members.iter().filter(|m| m.compound == n) {
            let obj = objects
                .iter()
                .find(|o| o.id == m.id)
                .ok_or_else(|| name_error(format!("compound {n}: no object {}", m.id)))?;
            by_role
                .entry(m.role.clone())
                .or_default()
                .push(moved(frames, obj, m.shift_y));
        }
        for list in by_role.values_mut() {
            list.sort_by(|a, b| a.id.cmp(&b.id));
        }
        Ok(Self { n, by_role })
    }

    /// Compound `n`'s members of the archive.
    pub fn from_archive(frames: &Frames, index: &CompoundIndex, archive: &Archive, n: u32) -> Result<Self> {
        let objects: Vec<&Object> = index
            .members
            .iter()
            .filter(|m| m.compound == n)
            .map(|m| archive.object(&m.id))
            .collect::<std::result::Result<_, _>>()?;
        Self::new(frames, index, &objects, n)
    }

    /// The members of `role`, in id order (none for a role it has none of).
    #[must_use]
    pub fn role(&self, role: &str) -> &[Object] {
        self.by_role.get(role).map_or(&[], Vec::as_slice)
    }

    /// The first member of `role` (`_members(..)[0]`); an error when it has none.
    pub fn one(&self, role: &str) -> Result<&Object> {
        self.role(role)
            .first()
            .ok_or_else(|| name_error(format!("compound {}: no {role}", self.n)))
    }
}

/// The archive objects of a node's source inputs, parsed.
pub fn objects_from(inputs: &BuildInputs, ids: &[SourceId]) -> Result<Vec<Object>> {
    ids.iter()
        .map(|id| {
            let line: String = inputs.source(id).map_err(|e| name_error(e.to_string()))?;
            Ok(Object::parse(&line, SOURCE_PLACE)?)
        })
        .collect()
}

/// `production.compound_index.main`.
pub fn compound_index_id() -> Result<NodeId> {
    ids::production(COMPOUND_INDEX, MAIN)
}

/// The index's build: the index of the archive objects its inputs list.
pub fn build_compound_index(inputs: &BuildInputs, objects: &[SourceId]) -> BuildResult<CompoundIndex> {
    let read = objects_from(inputs, objects)?;
    let refs: Vec<&Object> = read.iter().collect();
    Ok(ElementOut {
        rows: ElementRows::new(ElementId::new(compound_index_id()?.as_str()).map_err(ProductionError::from)?),
        keep_outs: Vec::new(),
        facts: index_of(&refs)?,
        layout: (),
    })
}

/// `production.compound_index.main`: the archive objects it reads (the plinths and every compound member).
pub fn compound_index_node(ctx: &NodeCtx, objects: &[SourceId]) -> Result<Node> {
    let inputs = Inputs::new(Layer::Interface).sources(objects);
    let list = objects.to_vec();
    element_node(ctx, COMPOUND_INDEX, MAIN, inputs, move |i| {
        build_compound_index(i, &list)
    })
}
