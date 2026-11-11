//! A kit tower's joint with the stadium drum (`studio/context/seoul_towers_joint.py`, s4's `joint`; answers 88, 89,
//! 91, 96, 99, 105 and 106): read from its placed form (the collar's outline at grade is the base that meets the
//! drum), never from its stone spec. All three towers are kit towers (their modules exist), so the design-loft path
//! and `foot_ring` are not ported. Plan studs; angles plan degrees about the root.

use geom::Vec2;
use geom::pymath::{degrees, dist, hypot, isclose, radians};
use seoul_core::consts::drum::{ARCH_FROM, ARCH_TO};
use seoul_core::consts::stadium::{ARRIVAL, EXIT_CLEAR, EXIT_COUNT, GLAZING_R, OPENING_FRAME, exit_deg, gallery};
use seoul_core::facts::form::PlacedForm;
use seoul_core::facts::joint::{JointRecord, JointRing, JointTerrace, Opening};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::frames::Frames;

use crate::drum_line::{angle_of, archive_dir, between, outer_line, py_cmp_keyed, ray_hits, seam_line, wrap};
use crate::error::{Result, TowersError};
use crate::form_query::Form;
use crate::kit_form::GRADE_Z;
use crate::towers::{pad_gallery, row};

/// `SYMMETRY_TOL` (`seoul_towers_joint.py`): degrees, the exits either side of a gallery's axis sit at the same
/// offset.
/// Python: `seoul_towers_joint.py:69`.
pub const SYMMETRY_TOL: f64 = 1e-6;
/// `seoul_towers_loft.PLACE_TOL`: studs, the loft placement's bisection tolerance; `_near_chain` keeps a vertex whose
/// ray's near crossing is within ten of it (`TL.PLACE_TOL * 10`).
/// Python: `seoul_towers_loft.py:160`.
pub const LOFT_PLACE_TOL: f64 = 1e-6;
/// `_near_chain`'s multiple of [`LOFT_PLACE_TOL`].
/// Python: `seoul_towers_joint.py:111`.
const NEAR_CHAIN_TOLS: f64 = 10.0;
/// Halves the exit's clear width.
const HALF: f64 = 2.0;
/// The two end rays' sides, in the Python's order (`for s in (-1, 1)`).
const SIDES: [f64; 2] = [-1.0, 1.0];

/// `half_angle(ctx, bearing)`: from the bearing to the nearer exit on each side, plus the exit's half clear and frame
/// on the glazing radius (degrees); the two sides must agree within [`SYMMETRY_TOL`].
pub fn half_angle(ctx: &Frames, bearing: f64) -> Result<f64> {
    let offsets: Vec<f64> = (1..=EXIT_COUNT)
        .map(|n| wrap(archive_dir(ctx, exit_deg(n)) - bearing))
        .collect();
    let below = offsets
        .iter()
        .copied()
        .filter(|&o| o < 0.0)
        .reduce(|a, b| if b > a { b } else { a });
    let above = offsets
        .iter()
        .copied()
        .filter(|&o| o > 0.0)
        .reduce(|a, b| if b < a { b } else { a });
    let (Some(below), Some(above)) = (below.map(|b| -b), above) else {
        return Err(TowersError::value(format!(
            "seoul_towers_joint: no exit either side of bearing {bearing:?}"
        )));
    };
    if (below - above).abs() > SYMMETRY_TOL {
        return Err(TowersError::value(format!(
            "seoul_towers_joint: the exits sit {below:.3} and {above:.3} degrees either side of bearing {bearing:.3}, \
             not symmetric"
        )));
    }
    Ok(above + degrees((EXIT_CLEAR / HALF + OPENING_FRAME) / GLAZING_R))
}

/// `_point(ctx, deg, dist)`: the point `dist` from the root on plan `deg`.
fn point(ctx: &Frames, deg: f64, d: f64) -> Vec2 {
    let r = radians(deg);
    Vec2::new(ctx.root.x + d * r.cos(), ctx.root.y + d * r.sin())
}

/// `ray_hits(poly, root, deg)` or the Python's failure (it indexes None).
fn hits(ctx: &Frames, poly: &[Vec2], deg: f64, what: &str) -> Result<(f64, f64)> {
    ray_hits(poly, ctx.root.plan(), deg)
        .ok_or_else(|| TowersError::value(format!("seoul_towers_joint: the ray at {deg:?} misses the {what}")))
}

/// `_area(poly)`: the signed area, counter-clockwise positive.
fn area(poly: &[Vec2]) -> f64 {
    let n = poly.len();
    let mut sum = 0.0;
    for k in 0..n {
        let (a, b) = (poly[k], poly[(k + 1) % n]);
        sum += a.x * b.y - b.x * a.y;
    }
    sum / HALF
}

/// `_ccw(poly)`: the polygon counter-clockwise.
fn ccw(mut poly: Vec<Vec2>) -> Vec<Vec2> {
    if area(&poly) <= 0.0 {
        poly.reverse();
    }
    poly
}

/// `_near_chain(ctx, base, bearing, half)`: the base's drum-facing points between the end rays: the rays' near
/// crossings and the vertices between, sorted by their offset from the bearing.
fn near_chain(ctx: &Frames, base: &[Vec2], bearing: f64, half: f64) -> Result<Vec<Vec2>> {
    let mut out: Vec<(f64, Vec2)> = Vec::new();
    for &v in base {
        let off = wrap(angle_of(ctx, v) - bearing);
        if off.abs() < half {
            let near = hits(ctx, base, angle_of(ctx, v), "base")?.0;
            let reach = hypot(v.x - ctx.root.x, v.y - ctx.root.y);
            if isclose(near, reach, LOFT_PLACE_TOL * NEAR_CHAIN_TOLS) {
                out.push((off, v));
            }
        }
    }
    for s in SIDES {
        let deg = bearing + s * half;
        out.push((s * half, point(ctx, deg, hits(ctx, base, deg, "base")?.0)));
    }
    out.sort_by(|a, b| py_cmp_keyed(*a, *b));
    Ok(out.into_iter().map(|(_, v)| v).collect())
}

/// `seoul_towers_kit._one`: the one outline of `outlines`, or the Python's error.
fn one<'a>(outlines: &'a [Vec<Vec2>], what: &str, key: TowerKey) -> Result<&'a Vec<Vec2>> {
    match outlines {
        [o] => Ok(o),
        _ => Err(TowersError::value(format!(
            "seoul_towers_kit: {key:?} has {} {what} outlines at grade, not one",
            outlines.len()
        ))),
    }
}

/// `seoul_towers_kit.centre(ts)`: the grade outline's vertex mean (unrounded).
fn grade_centre(form: &PlacedForm, key: TowerKey) -> Result<Vec2> {
    let outlines = Form {
        blocks: form.blocks.clone(),
    }
    .outlines_at(GRADE_Z);
    let pts = one(&outlines, "form", key)?;
    let (mut sx, mut sy) = (0.0, 0.0);
    for p in pts {
        sx += p.x;
        sy += p.y;
    }
    // an outline's point count is small: the cast is exact
    #[allow(clippy::cast_precision_loss)]
    let n = pts.len() as f64;
    Ok(Vec2::new(sx / n, sy / n))
}

/// `joint(ctx, name)` for a kit tower: its record from its placed form, `LOBBY_TOP` (the ring's top,
/// `TERRACE_Z`) and the frame.
pub fn joint(ctx: &Frames, key: TowerKey, form: &PlacedForm, lobby_top: f64) -> Result<JointRecord> {
    let gallery_key = pad_gallery(key);
    let centre = grade_centre(form, key)?;
    let base = one(&form.collar_outline, "collar", key)?;
    let gallery_deg = gallery(gallery_key)
        .ok_or_else(|| TowersError::value(format!("seoul_towers_joint: no gallery {gallery_key}")))?
        .deg;
    let bearing = archive_dir(ctx, gallery_deg);
    let half = half_angle(ctx, bearing)?;
    let (seam, plinth) = (seam_line(ctx), outer_line(ctx));
    let mut edges = [Vec2::ZERO; 2];
    let mut gaps = [0.0; 2];
    for (i, s) in SIDES.into_iter().enumerate() {
        let deg = bearing + s * half;
        edges[i] = point(ctx, deg, hits(ctx, &seam, deg, "seam")?.1);
        gaps[i] = hits(ctx, base, deg, "collar")?.0 - hits(ctx, &plinth, deg, "plinth")?.1;
    }
    let face = near_chain(ctx, base, bearing, half)?;
    let mut crescent = vec![edges[0]];
    crescent.extend(between(ctx, &seam, edges[0], edges[1]));
    crescent.push(edges[1]);
    crescent.extend(face.iter().rev());
    let crescent = ccw(crescent);
    // _kit_joint: the ring is the collar's outline, the terrace the collar's top, the arch's point where the arrival
    // side's end ray meets the collar (computed for every tower, kept for the arch's galleries)
    let arrival = archive_dir(ctx, ARRIVAL.deg);
    let off = |s: f64| wrap(bearing + s * half - arrival).abs();
    let side = if off(SIDES[1]) < off(SIDES[0]) {
        SIDES[1]
    } else {
        SIDES[0]
    };
    let arch_deg = bearing + side * half;
    let arch_point = point(ctx, arch_deg, hits(ctx, base, arch_deg, "collar")?.0);
    let arch = [ARCH_FROM, ARCH_TO].contains(&gallery_key).then_some(arch_point);
    Ok(JointRecord {
        key,
        name: row(key).name.to_owned(),
        centre,
        face,
        opening: Opening {
            half_deg: half,
            edges,
            width: dist(edges[0], edges[1]),
        },
        seam,
        crescent,
        gaps,
        ring: JointRing {
            outline: base.clone(),
            top_z: lobby_top,
        },
        terrace: JointTerrace { z: form.collar.1 },
        arch,
    })
}

#[cfg(test)]
mod tests {
    use super::*;
    use seoul_core::consts::stadium::GALLERIES;

    #[test]
    fn the_half_angle_is_symmetric_about_each_gallery() {
        let ctx = Frames {
            // the plan helpers read no height
            root: Vec2::new(1700.0, -200.0).at_z(0.0),
            m_per_stud: 0.3,
            fall_z: 0.0,
        };
        // the Python's arithmetic on the same frame, run with the standard library alone (python3 -I)
        let want = [17.150_511_831_590_357, 17.150_511_831_590_18, 17.150_511_831_588_503];
        for (g, want) in GALLERIES.iter().zip(want) {
            assert_eq!(half_angle(&ctx, archive_dir(&ctx, g.deg)).unwrap(), want);
        }
        assert!(half_angle(&ctx, archive_dir(&ctx, 20.0)).is_err());
    }

    #[test]
    fn ccw_reverses_a_clockwise_ring() {
        let cw = vec![Vec2::new(0.0, 0.0), Vec2::new(0.0, 1.0), Vec2::new(1.0, 0.0)];
        let got = ccw(cw);
        assert!(area(&got) > 0.0);
    }
}
