//! `production.ring.<ring id>` (layer 1, package PR3): the Rig table's rings (`_rings`,
//! `seoul_production_rigtable.py:78-116`, with `seoul_production_rings.py`'s sections): the archive's three in
//! [`RING_ROLES`]' order, each section [`THICKEN`] times the archive's from one kept face and its top, then the
//! [`NEW_RINGS`] house rings outward, each the production ring's thickened section about a mid radius one archive step
//! (production mid less secondary mid) further out. A ring's `Segments` is the least count from 3 whose chord sags at
//! most the sag limit (`_segments`, kept operation for operation: it feeds the LED sample counts), on its unrounded
//! outer radius; the sag limit is [`RING_SAG_SHARE`] of the narrowest archive band, rounded (`_sag_limit`,
//! `seoul_production.py:582`). The node writes its ring's rows ([`crate::frame::ring`]) and reserves each band piece
//! as `stadium-rig-ring`, grown by `RING_CLEAR`.

use geom::Vec2;
use graph::{BuildInputs, Node, NodeId, SourceId};
use keepout::{Clearance, KeepOut};
use seoul_core::ElementId;
use seoul_core::archive::{Geometry, Object};
use seoul_core::consts::RoofDims;
use seoul_core::element::ElementRows;
use seoul_core::facts::peers::RigRing;
use seoul_core::frames::Frames;
use seoul_core::keepouts::{self, RIG_RING};
use seoul_core::rows::geometry::solid_of;
use seoul_core::sources::frames_from;

use crate::error::ProductionError;
use crate::frame::ring::ring_parts;
use crate::names::ids;
use crate::names::keepout::class;
use crate::names::kinds::{Layer, RING};
use crate::names::rows::{numbered, source};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::portal::r;
use crate::rig::{archive_objects, element_of, of_role, one};

/// The production ring's archive role (`Role.PRODUCTION_RING`, `seoul_production.py:79`).
pub const ROLE_PRODUCTION: &str = "production_annulus";
/// The secondary ring's (`Role.SECONDARY_RING`, `:80`).
pub const ROLE_SECONDARY: &str = "secondary_annulus";
/// The tertiary ring's (`Role.TERTIARY_RING`, `:81`).
pub const ROLE_TERTIARY: &str = "tertiary_annulus";
/// The archive rings in the table's order (`RING_ROLES`, `seoul_production.py:118`).
pub const RING_ROLES: [&str; 3] = [ROLE_PRODUCTION, ROLE_SECONDARY, ROLE_TERTIARY];
/// The rings whose inner face stays put as they thicken (`INNER_FACE_KEPT`, `seoul_production_rigtable.py:74`: the PA
/// hangs inside the production ring, so it grows outward); every other ring keeps its outer face.
pub const INNER_FACE_KEPT: [&str; 1] = [ROLE_PRODUCTION];
/// A ring's chord sags at most this share of the narrowest ring's band (`RING_SAG_SHARE`, `seoul_production.py:193`).
pub const RING_SAG_SHARE: f64 = 0.1;
/// Brief 43 answer 15's factor on the archive's section (`BRIEF43_THICKEN`, `seoul_production_rings.py:53`).
pub const BRIEF43_THICKEN: f64 = 3.0;
/// Brief 46 item 67's factor on that section (`THIN`, `seoul_production_rings.py:54`).
pub const THIN: f64 = 0.6;
/// Every ring's width and depth, times the archive's (`THICKEN`, `seoul_production_rings.py:55`, the product).
pub const THICKEN: f64 = BRIEF43_THICKEN * THIN;
/// House rings past the production ring (`NEW_RINGS`, `seoul_production_rings.py:56`).
pub const NEW_RINGS: u32 = 2;
/// The house rings' role (`NEW_RING_ROLE`, `seoul_production_rings.py:57`).
pub const NEW_RING_ROLE: &str = "outer_annulus";
/// The fewest pieces a ring has (`_segments`' start).
pub const MIN_SEGMENTS: u32 = 3;

/// A ring's section: inner and outer radius, bottom and top, studs.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Section {
    /// The inner radius.
    pub inner: f64,
    /// The outer radius.
    pub outer: f64,
    /// The bottom.
    pub z_min: f64,
    /// The top.
    pub z_max: f64,
}

/// `thickened`: the section [`THICKEN`] times as wide, from its inner face when `keep_inner`, else from its outer
/// face, and as deep, down from its top.
#[must_use]
pub fn thickened(s: Section, keep_inner: bool) -> Section {
    let width = THICKEN * (s.outer - s.inner);
    let (inner, outer) = if keep_inner {
        (s.inner, s.inner + width)
    } else {
        (s.outer - width, s.outer)
    };
    Section {
        inner,
        outer,
        z_min: s.z_max - THICKEN * (s.z_max - s.z_min),
        z_max: s.z_max,
    }
}

/// `new_mids`: the house rings' mid radii, inner first: `production_mid` plus k archive steps, k from 1.
#[must_use]
pub fn new_mids(step: f64, production_mid: f64) -> Vec<f64> {
    (1..=NEW_RINGS).map(|k| production_mid + f64::from(k) * step).collect()
}

/// `new_section`: [`THICKEN`] times the archive width about `mid`, [`THICKEN`] times the depth under `z_max`.
#[must_use]
pub fn new_section(mid: f64, width: f64, depth: f64, z_max: f64) -> Section {
    let half = THICKEN * width / 2.0;
    Section {
        inner: mid - half,
        outer: mid + half,
        z_min: z_max - THICKEN * depth,
        z_max,
    }
}

/// `_segments`: the least count from [`MIN_SEGMENTS`] whose chord on `radius` sags at most `sag`.
#[must_use]
pub fn segments(radius: f64, sag: f64) -> u32 {
    let mut n = MIN_SEGMENTS;
    while radius * (1.0 - (std::f64::consts::PI / f64::from(n)).cos()) > sag {
        n += 1;
    }
    n
}

/// An archive ring's annulus (metres): plan centre, inner and outer radius, bottom and top.
fn annulus(o: &Object) -> Result<([f64; 2], f64, f64, f64, f64), ProductionError> {
    match &o.geometry {
        Geometry::Annulus {
            center_xy,
            inner_radius_m,
            outer_radius_m,
            z_min,
            z_max,
        } => Ok((*center_xy, *inner_radius_m, *outer_radius_m, *z_min, *z_max)),
        _ => Err(ProductionError::Name(format!("{} isn't an annulus", o.id))),
    }
}

/// `_sag_limit`: [`RING_SAG_SHARE`] of the narrowest archive ring band in studs, rounded.
pub fn sag_limit(frames: &Frames, objects: &[Object]) -> Result<f64, ProductionError> {
    let mut least = f64::INFINITY;
    for role in RING_ROLES {
        for o in of_role(objects, role) {
            let (_, inner, outer, _, _) = annulus(o)?;
            least = least.min(outer - inner);
        }
    }
    Ok(r(frames.studs(least) * RING_SAG_SHARE))
}

/// `_ring_row`: a ring's row, every stud value rounded, its `Segments` from the unrounded outer radius.
#[must_use]
pub fn ring_row(id: &str, role: &str, material: &str, centre: Vec2, s: Section, sag: f64) -> RigRing {
    RigRing {
        id: id.to_owned(),
        role: role.to_owned(),
        material: material.to_owned(),
        centre: Vec2::new(r(centre.x), r(centre.y)),
        inner_r: r(s.inner),
        outer_r: r(s.outer),
        z_min: r(s.z_min),
        z_max: r(s.z_max),
        segments: segments(s.outer, sag),
    }
}

/// `_archive_mid`: an archive ring's mid radius in studs.
fn archive_mid(frames: &Frames, o: &Object) -> Result<f64, ProductionError> {
    let (_, inner, outer, _, _) = annulus(o)?;
    Ok(frames.studs((inner + outer) / 2.0))
}

/// `_rings`: the Rig table's rings, the archive's in [`RING_ROLES`]' order, then the house rings outward.
pub fn rig_rings(frames: &Frames, objects: &[Object]) -> Result<Vec<RigRing>, ProductionError> {
    let sag = sag_limit(frames, objects)?;
    let mut out = Vec::new();
    for role in RING_ROLES {
        let o = one(objects, role)?;
        let (c, inner, outer, z0, z1) = annulus(o)?;
        let archive = Section {
            inner: frames.studs(inner),
            outer: frames.studs(outer),
            z_min: frames.z(z0),
            z_max: frames.z(z1),
        };
        let s = thickened(archive, INNER_FACE_KEPT.contains(&role));
        out.push(ring_row(&o.id, role, &o.material, frames.xy(c[0], c[1]), s, sag));
    }
    let production = one(objects, ROLE_PRODUCTION)?;
    let (c, inner, outer, z0, z1) = annulus(production)?;
    let thick = out
        .iter()
        .find(|row| row.role == ROLE_PRODUCTION)
        .ok_or_else(|| ProductionError::Name("no production ring row".to_owned()))?;
    let step = archive_mid(frames, production)? - archive_mid(frames, one(objects, ROLE_SECONDARY)?)?;
    let mids = new_mids(step, (thick.inner_r + thick.outer_r) / 2.0);
    for (n, mid) in (1..).zip(mids) {
        let s = new_section(mid, frames.studs(outer - inner), frames.studs(z1 - z0), frames.z(z1));
        let id = numbered(source::OUTER_RING, n);
        out.push(ring_row(
            &id,
            NEW_RING_ROLE,
            &production.material,
            frames.xy(c[0], c[1]),
            s,
            sag,
        ));
    }
    Ok(out)
}

/// The ring element: its rows ([`ring_parts`]), each band piece reserved as `stadium-rig-ring` grown by `RING_CLEAR`
/// (owned by `owner`), and its row as its fact.
pub fn ring(owner: ElementId, row: &RigRing) -> Result<ElementOut<RigRing>, ProductionError> {
    let (rows, bands) = ring_parts(owner.clone(), row)?;
    let keep_outs = band_keep_outs(owner.node_id(), &rows, &bands)?;
    Ok(ElementOut {
        rows,
        keep_outs,
        facts: row.clone(),
        layout: (),
    })
}

/// The band pieces' parts as `stadium-rig-ring` keep-outs grown by `RING_CLEAR`.
fn band_keep_outs(owner: &NodeId, rows: &ElementRows, bands: &[u32]) -> Result<Vec<KeepOut>, ProductionError> {
    let class = class(RIG_RING)?;
    let name = keepouts::row(RIG_RING)
        .ok_or_else(|| ProductionError::Name(format!("no keep-out class {RIG_RING:?}")))?
        .clearance;
    let clearance = Clearance::new(name, RoofDims::RING_CLEAR)?;
    bands
        .iter()
        .map(|&i| {
            let part = usize::try_from(i)
                .ok()
                .and_then(|i| rows.parts.get(i.wrapping_sub(1)))
                .ok_or_else(|| ProductionError::Name(format!("band part {i} isn't written")))?;
            Ok(KeepOut::inflated(
                owner.clone(),
                class.clone(),
                &solid_of(part)?,
                clearance.clone(),
            )?)
        })
        .collect()
}

/// `production.ring.<ring id>`.
pub fn ring_id(ring: &str) -> Result<NodeId, ProductionError> {
    ids::production(RING, ring)
}

/// The ids of every ring node, in order.
pub fn ring_ids(rings: &[String]) -> Result<Vec<NodeId>, ProductionError> {
    rings.iter().map(|r| ring_id(r)).collect()
}

/// Ring `id`'s build: the frames and the archive rings from `sources`, the Rig table's rings, then its element.
pub fn build_ring(inputs: &BuildInputs, id: &str, sources: &[SourceId]) -> BuildResult<RigRing> {
    let frames = frames_from(inputs)?;
    let objects = archive_objects(inputs, sources)?;
    let rings = rig_rings(&frames, &objects)?;
    let row = rings
        .iter()
        .find(|row| row.id == id)
        .ok_or_else(|| ProductionError::Name(format!("the Rig table has no ring {id}")))?;
    Ok(ring(element_of(&ring_id(id)?)?, row)?)
}

/// `production.ring.<ring id>`: the source items it reads (the frames' datum items and the archive rings, for the sag
/// limit and the house rings' section).
pub fn ring_node(ctx: &NodeCtx, ring: &str, sources: &[SourceId]) -> Result<Node, ProductionError> {
    let inputs = Inputs::new(Layer::Interface).sources(sources);
    let (id, reads) = (ring.to_owned(), sources.to_vec());
    element_node(ctx, RING, ring, inputs, move |i| build_ring(i, &id, &reads))
}
