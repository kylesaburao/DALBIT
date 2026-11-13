//! `production.cross.main` (layer 1, package PR3): the archive's cross members by id, each trimmed along its line to
//! the faces of the rings its ends stand in (`_cross_members`, `seoul_production_rigtable.py:119`, with
//! `seoul_production_rings.trimmed`): its inner end moved to the outer face of the band it stands in, its outer end to
//! the inner face of its band, an end in no band left; about the first ring's centre, on the rounded rows. The node's
//! fact is the trimmed `CrossMembers` rows; its rows are [`crate::frame::cross`]'s.

use geom::Vec3;
use geom::pymath::hypot;
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::archive::Object;
use seoul_core::facts::{RigBar, RigRing};
use seoul_core::frames::Frames;
use seoul_core::sources::frames_from;

use crate::error::ProductionError;
use crate::frame::cross::cross_parts;
use crate::names::ids::{self, MAIN};
use crate::names::kinds::{CROSS, Layer};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::portal::{portal_beam, v};
use crate::rig::rings::ring_ids;
use crate::rig::{archive_objects, by_id, element_of, rings_from};

/// The cross members' archive role (`Role.CROSS`, `seoul_production.py:82`).
pub const ROLE_CROSS: &str = "cross_member";

/// A plan radius about `centre` (`_radius`).
fn radius(p: Vec3, centre: geom::Vec2) -> f64 {
    hypot(p.x - centre.x, p.y - centre.y)
}

/// `_at`: the point at radius `r` on the radial member `a`-`b` (radii `ra` at `a`, `rb` at `b`).
fn at(a: Vec3, b: Vec3, ra: f64, rb: f64, r: f64) -> Vec3 {
    let t = (r - ra) / (rb - ra);
    Vec3::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
}

/// `_band_of`: the first band `(inner, outer)` holding radius `r`.
fn band_of(r: f64, bands: &[(f64, f64)]) -> Option<(f64, f64)> {
    bands.iter().copied().find(|&(lo, hi)| lo <= r && r <= hi)
}

/// `trimmed`: a radial member's ends moved along it to the faces of the bands its ends stand in, its ends in the
/// order given.
#[must_use]
pub fn trimmed(a: Vec3, b: Vec3, centre: geom::Vec2, bands: &[(f64, f64)]) -> (Vec3, Vec3) {
    let (ra, rb) = (radius(a, centre), radius(b, centre));
    if ra > rb {
        let (b2, a2) = trimmed(b, a, centre, bands);
        return (a2, b2);
    }
    let na = band_of(ra, bands).map_or(a, |(_, hi)| at(a, b, ra, rb, hi));
    let nb = band_of(rb, bands).map_or(b, |(lo, _)| at(a, b, ra, rb, lo));
    (na, nb)
}

/// `_cross_members`: the archive's cross members (`members`, their rows by id) trimmed to the rings' faces, rounded.
/// An error for no rings.
pub fn cross_members(members: &[RigBar], rings: &[RigRing]) -> Result<Vec<RigBar>, ProductionError> {
    let first = rings
        .first()
        .ok_or_else(|| ProductionError::Name("no rings to trim the cross members to".to_owned()))?;
    let bands: Vec<(f64, f64)> = rings.iter().map(|r| (r.inner_r, r.outer_r)).collect();
    Ok(members
        .iter()
        .map(|m| {
            let (a, b) = trimmed(m.a, m.b, first.centre, &bands);
            RigBar {
                a: v(a),
                b: v(b),
                ..m.clone()
            }
        })
        .collect())
}

/// The archive's cross members as rows, by id (`_all_of(ctx, Role.CROSS, _beam)`).
pub fn archive_cross(frames: &Frames, objects: &[Object]) -> Result<Vec<RigBar>, ProductionError> {
    by_id(objects, ROLE_CROSS)
        .into_iter()
        .map(|o| portal_beam(frames, o))
        .collect()
}

/// The cross element: the archive members trimmed to `rings` ([`cross_members`]), their rows, and the trimmed rows as
/// its fact.
pub fn cross(
    owner: ElementId,
    members: &[RigBar],
    rings: &[RigRing],
) -> Result<ElementOut<Vec<RigBar>>, ProductionError> {
    let rows = cross_members(members, rings)?;
    Ok(ElementOut {
        rows: cross_parts(owner, &rows)?,
        keep_outs: Vec::new(),
        facts: rows,
        layout: (),
    })
}

/// `production.cross.main`.
pub fn cross_id() -> Result<NodeId, ProductionError> {
    ids::production(CROSS, MAIN)
}

/// The cross members' build: the rings, the frames and the archive's cross members from `sources`.
pub fn build_cross(inputs: &BuildInputs, rings: &[String], sources: &[SourceId]) -> BuildResult<Vec<RigBar>> {
    let rows = rings_from(inputs, Layer::Interface, rings)?;
    let frames = frames_from(inputs)?;
    let members = archive_cross(&frames, &archive_objects(inputs, sources)?)?;
    Ok(cross(element_of(&cross_id()?)?, &members, &rows)?)
}

/// `production.cross.main`: every ring, then the source items it reads (the frames' datum items and the archive's
/// cross members).
pub fn cross_node(ctx: &NodeCtx, rings: &[String], sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).nodes(&ring_ids(rings)?)?.sources(sources);
    let (rings, reads) = (rings.to_vec(), sources.to_vec());
    element_node(ctx, CROSS, MAIN, inputs, move |i| build_cross(i, &rings, &reads))
}
