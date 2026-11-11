//! The eaves as the face query reads them (`seoul_towerkit_face.py`'s `_eave_holds`, `_held`, `_trim`, `_runs`,
//! `_eave_at`, `_band_eaves` and `_collar_eave`): where every segment holds z the eave is the closed ring of its outer
//! points; above its level top each run of held segments is a polygon from its outer points back along its wall
//! points, a segment the top line crosses cut there, so only the lifted corners show.

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::stone::{FaceKit, Proud, TowerStoneSpec};

use crate::eave::{EaveOutline, EaveSegment, eave_ring};
use crate::eave_split::split;
use crate::error::{Result, TowerKitError};
use crate::form::{blocks_at, shape_at};
use crate::law::{edge_kind, outlines};
use crate::plan::{EPS, edges, py_max, signed_area};
use crate::rhythm::Span;
use crate::union::{Piece, corners, union};
use crate::values::band_law;

/// The share of a segment held whole.
const WHOLE: Span = (0.0, 1.0);

/// `_eave_holds(top, z)`: whether an eave with its level top at `top` can hold `z`.
#[must_use]
pub fn eave_holds(kit: &FaceKit, top: f64, z: f64) -> bool {
    top - kit.band_h <= z && z < top + kit.band_lift
}

/// `_held(seg, z)`: the share `(t0, t1)` of `seg` holding `z`, or `None`.
fn held(seg: &EaveSegment, z: f64) -> Option<Span> {
    let (h0, h1) = (seg.top[0].z, seg.top[1].z);
    if z < seg.bottom_inner[0].z || (h0 <= z && h1 <= z) {
        return None;
    }
    if h0 > z && h1 > z {
        return Some(WHOLE);
    }
    let t = (z - h0) / (h1 - h0);
    let tol = EPS / dist(seg.inner[0], seg.inner[1]);
    let share = if h0 > z { (0.0, t) } else { (t, 1.0) };
    if share.1 - share.0 < tol {
        return None;
    }
    if t <= tol || t >= 1.0 - tol {
        return Some(WHOLE);
    }
    Some(share)
}

/// `_trim(seg, held)`: `seg` cut to its held share.
fn trim(seg: &EaveSegment, share: Span) -> Result<EaveSegment> {
    if share == WHOLE {
        return Ok(seg.clone());
    }
    if share.0 == 0.0 {
        Ok(split(seg, share.1)?.0)
    } else {
        Ok(split(seg, share.0)?.1)
    }
}

/// `_runs(ring, held)`: the runs of held segments round a ring that isn't held whole, each trimmed.
fn runs(ring: &[EaveSegment], shares: &[Option<Span>]) -> Result<Vec<Vec<EaveSegment>>> {
    let n = ring.len();
    let k0 = shares
        .iter()
        .position(|h| h.is_none_or(|h| h.1 < 1.0))
        .ok_or_else(|| TowerKitError::Eave {
            reason: "a ring held in part has no segment ending short of its end".to_owned(),
        })?;
    let mut out: Vec<Vec<EaveSegment>> = Vec::new();
    let mut joined = false;
    for j in 1..=n {
        let k = (k0 + j) % n;
        let Some(h) = shares[k] else {
            joined = false;
            continue;
        };
        let piece = trim(&ring[k], h)?;
        match out.last_mut() {
            Some(run) if joined && h.0 == 0.0 => run.push(piece),
            _ => out.push(vec![piece]),
        }
        joined = h.1 == 1.0;
    }
    Ok(out)
}

/// `_eave_at(ring, z)`: the eave's plan polygons at `z`, counter-clockwise.
pub fn eave_at(ring: &[EaveSegment], z: f64) -> Result<Vec<Vec<Vec2>>> {
    let shares: Vec<Option<Span>> = ring.iter().map(|seg| held(seg, z)).collect();
    if shares.iter().all(|h| *h == Some(WHOLE)) {
        return Ok(vec![ring.iter().map(|seg| seg.bottom[0].plan()).collect()]);
    }
    let mut out = Vec::new();
    for run in runs(ring, &shares)? {
        let Some(last) = run.last() else { continue };
        let mut outline: Vec<Vec2> = run.iter().map(|s| s.bottom[0].plan()).collect();
        outline.push(last.bottom[1].plan());
        outline.push(last.inner[1]);
        outline.extend(run.iter().rev().map(|s| s.inner[0]));
        out.push(outline);
    }
    Ok(out)
}

/// `band_eave(shape, top)`: the band's eave ring with its level top at `top`.
pub fn band_eave(kit: &FaceKit, outline: EaveOutline<'_>, top: f64) -> Result<Vec<EaveSegment>> {
    eave_ring(outline, top - kit.band_h, &band_law(kit))
}

/// `_band_eaves(spec, z)`: each band's eave at `z`, a ring round the Shape at its top of each block covering its
/// bottom.
pub fn band_eaves(spec: &TowerStoneSpec, z: f64) -> Result<Vec<Vec<Vec2>>> {
    let mut out = Vec::new();
    for &top in &spec.bands {
        if !eave_holds(&spec.kit, top, z) {
            continue;
        }
        for bi in blocks_at(&spec.form, top - spec.kit.band_h) {
            let shape = shape_at(&spec.form.blocks[bi], top);
            out.extend(eave_at(&band_eave(&spec.kit, EaveOutline::Shape(&shape), top)?, z)?);
        }
    }
    Ok(out)
}

/// `_collar_eave(solid, z)`: a collar's eave at `z`, a ring round its outer outline (the union of its outlines at
/// `max(z0, z1 - BAND_H)`) from its top.
pub fn collar_eave(solid: &Proud, kit: &FaceKit, z: f64) -> Result<Vec<Vec<Vec2>>> {
    if !eave_holds(kit, solid.z1, z) {
        return Ok(Vec::new());
    }
    let mut rings = outlines(solid, py_max(solid.z0, solid.z1 - kit.band_h))?;
    if rings.len() > 1 {
        let kind = edge_kind(solid.kind);
        let owned: Vec<Vec<Piece>> = rings
            .iter()
            .map(|o| edges(o).map(|(a, b)| Piece { a, b, kind, depth: 0.0 }).collect())
            .collect();
        let mut outer = Vec::new();
        for lp in union(&rings, &owned)? {
            let o = corners(&lp)?;
            if signed_area(&o) > 0.0 {
                outer.push(o);
            }
        }
        rings = outer;
    }
    let mut out = Vec::new();
    for o in &rings {
        out.extend(eave_at(&band_eave(kit, EaveOutline::Plain(o), solid.z1)?, z)?);
    }
    Ok(out)
}
