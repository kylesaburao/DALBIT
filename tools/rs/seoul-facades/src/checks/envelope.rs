//! `towers.clear-stadium-envelope` (blocking; brief 60, "NEEDLE through the stadium roof": no tower part enters the
//! stadium's roof, bowl or rig volume), ported from b3's `seoul_towers_stadium_checks.check` (`b3-needle-roof`
//! 21c54a0e4) onto the reserved keep-outs. For each tower row near the stadium:
//! - volume: no sample of it (its corners, `TOWER_SAMPLES` points along each edge and each face's centre, b3's
//!   `samples`) more than `Kit.Detail.COPLANAR_SET` inside the stadium ([`crate::keep::Stadium::depth_in`]);
//! - rings: at least `RING_CLEAR` from every ring facet, by the exact convex distance;
//! - rig: at least its clearance from every rig envelope (`BEAM_GAP` exposed, else `FIXTURE_CLEAR`) and fixture
//!   (`FIXTURE_CLEAR` from its bounding ball). A housed envelope piece counts only against another tower's rows.
//!
//! The rig solids a row is measured against are the `stadium-rig-clearance` keep-outs the registry finds near it (each
//! grown by its clearance, so every solid nearer than its clearance is found). A row is near when its box meets the
//! stadium's or a rig solid's, grown by the largest clearance (b3's plan box and pad). Exempt everywhere, as b3: a row of a
//! roof seat class ([`RoofSeat`]: G2's bearer, shoes and collar eaves) standing wholly under the seat band's top. One
//! line per element with a row near the stadium, between the element and [`STADIUM`], so the tier table can accept one
//! element's line by name (`except towers.clear-stadium-envelope <element> seoul.stadium`).

use std::collections::BTreeSet;

use ::checks::Outcome;
use geom::gjk::distance;
use geom::solid::Polyhedron;
use geom::{Aabb3, Vec3};
use keepout::KeepOutSource;
use seoul_core::consts::RoofDims;

use crate::checks::{Rows, check_id, element, row_name, row_solid, worst};
use crate::keep::rig::RING_CLEAR;
use crate::keep::{KeepError, KeepOuts, Result, class};
use crate::lower::KeepOutClass;
use crate::names::{ElementId, check};

/// The line's partner: the stadium (its drum, roof, bowl and rig) every row is measured against.
pub const STADIUM: &str = "seoul.stadium";

/// The roof seat's rows b3 exempts: the elements holding the bearer, the shoes and the collar's eaves and edges (G2's
/// interface band), each row only while it stands wholly under `band_top` (the highest seat deck line).
#[derive(Clone, Copy, Debug)]
pub struct RoofSeat<'a> {
    /// The elements of the roof seat classes.
    pub elements: &'a BTreeSet<ElementId>,
    /// The seat band's top.
    pub band_top: f64,
}

/// What one element's rows found.
#[derive(Default)]
struct Found {
    inside: Vec<(String, f64)>,
    rings: Vec<(String, f64)>,
    rig: Vec<(String, f64)>,
    exempt: usize,
    near: usize,
}

/// A convex solid's samples (b3's `samples`): its corners, `TOWER_SAMPLES` points along each face's edges (their ends
/// among them) and each face's centre.
#[must_use]
pub fn samples(poly: &Polyhedron) -> Vec<Vec3> {
    let n = RoofDims::TOWER_SAMPLES;
    let steps = f64::from(n - 1);
    let mut out: Vec<Vec3> = poly.vertices().to_vec();
    for face in poly.faces() {
        let pts: Vec<Vec3> = face
            .vertices
            .iter()
            .filter_map(|&i| poly.vertices().get(i).copied())
            .collect();
        if pts.is_empty() {
            continue;
        }
        let k = pts.len() as f64;
        out.push(pts.iter().fold(Vec3::ZERO, |s, p| s + *p) * (1.0 / k));
        for (j, a) in pts.iter().enumerate() {
            let b = pts[(j + 1) % pts.len()];
            out.extend((1..n - 1).map(|t| a.lerp(b, f64::from(t) / steps)));
        }
    }
    out
}

/// The check over `rows` against `keep` (module doc), `set` being `Kit.Detail.COPLANAR_SET`.
pub fn clear_stadium_envelope(rows: &Rows<'_>, keep: &KeepOuts, seat: RoofSeat<'_>, set: f64) -> Result<Vec<Outcome>> {
    let rig_class = [class(KeepOutClass::StadiumRigClearance)?];
    let pad = keep
        .rig
        .iter()
        .map(|r| r.need)
        .fold(RoofDims::RING_CLEAR.max(RoofDims::FIXTURE_CLEAR), f64::max);
    let mut region = keep.stadium.bounds();
    for r in &keep.rig {
        region = region.union(&r.solid.aabb()?);
    }
    let region = region.expand(pad)?;
    let id = check_id(check::CLEAR_STADIUM_ENVELOPE)?;
    let stadium = ::checks::ElementId::new(STADIUM).map_err(KeepError::Check)?;
    let mut out = Vec::new();
    for (e, parts) in rows {
        let mut found = Found::default();
        for r in *parts {
            let solid = row_solid(r)?;
            let aabb: Aabb3 = solid.aabb()?;
            if !aabb.intersects(&region) {
                continue;
            }
            found.near += 1;
            if aabb.max().z <= seat.band_top && seat.elements.contains(e) {
                found.exempt += 1;
                continue;
            }
            let poly = solid.bounding_polyhedron()?;
            let mut depth = f64::NEG_INFINITY;
            for p in samples(&poly) {
                depth = depth.max(keep.stadium.depth_in(p)?);
            }
            if depth > set {
                found.inside.push((row_name(r), depth));
            }
            for hit in keep.registry.near(&aabb, &rig_class)? {
                let Some(rig) = keep.rig_solid(hit.index) else {
                    continue;
                };
                if rig.housed_by == Some(e.tower) {
                    continue;
                }
                let gap = distance(&solid, &rig.solid)?;
                if gap < rig.need {
                    let short = (format!("{} to {}", row_name(r), rig.id), rig.need - gap);
                    if rig.need_name == RING_CLEAR {
                        found.rings.push(short);
                    } else {
                        found.rig.push(short);
                    }
                }
            }
        }
        if found.near == 0 {
            continue;
        }
        let passed = found.inside.is_empty() && found.rings.is_empty() && found.rig.is_empty();
        let message = format!(
            "{} rows near the stadium, {} roof seat rows exempt under z {:.3}; {} more than SET {set} into the \
             stadium [{}]; {} nearer the rings than RING_CLEAR {} [{}]; {} short of the rig envelopes' and fixtures' \
             clearance, by [{}]",
            found.near,
            found.exempt,
            seat.band_top,
            found.inside.len(),
            worst(&found.inside),
            found.rings.len(),
            RoofDims::RING_CLEAR,
            worst(&found.rings),
            found.rig.len(),
            worst(&found.rig),
        );
        out.push(Outcome::between(
            id.clone(),
            element(e)?,
            stadium.clone(),
            passed,
            &message,
        )?);
    }
    Ok(out)
}
