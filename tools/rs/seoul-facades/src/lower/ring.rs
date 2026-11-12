//! Ring segments (`Tower.prototype.ring`): one segment's section at two sample rows, lowered by the first rule that
//! fits it exactly; a segment no exact solid fits takes its profile's route.
//!
//! 1. **An extrusion along the segment:** every corner of row j + 1 is its row-j corner moved by one vector square to
//!    the section (a flat run, or a lifted run whose lift doesn't change). The section is cut and extruded: a
//!    rectangle is one box, the eave's trapezoid a box and a wedge, lifted a box and two wedges.
//! 2. **An upright extrusion:** a rectangle section between two heights whose rows differ in plan only (a mitred
//!    end): the plan outline is cut and extruded up.
//! 3. **No exact solid** (a loft, a mitred trapezoid, a section too thin for a solid's parts): the route its profile
//!    kind takes ([`crate::lower::route`]). One solid is the mid section extruded along the line through the two rows'
//!    centres, spanning every corner. Plates put each of the four faces on plates [`MIN_THICKNESS`] deep, set inward
//!    (`face_plates`): one rectangle plate where it stays within [`PLATE_FIT`] of the face, else the face cut exactly
//!    (in its plane, or as the study's two triangles). A one-solid route whose part would be too thin takes plates.

use geom::Vec3;

use crate::lower::error::{LowerError, Result};
use crate::lower::limits::{EPS, MIN_THICKNESS, PLATE_FIT, SECTION_CORNERS};
use crate::lower::place::Placement;
use crate::lower::report::{Family, Gap, Lowering};
use crate::lower::route::{RingRoute, profile_kind, route};
use crate::lower::section::{Cut, Piece2, bounding_rect, cut, widen};
use crate::lower::solid::{Plane, Solid, extrude};
use crate::names::Mat;
use crate::study::PieceTag;

/// The mean of points.
fn centroid(points: &[Vec3]) -> Vec3 {
    let sum = points.iter().fold(Vec3::ZERO, |acc, p| acc + *p);
    sum * (1.0 / points.len() as f64)
}

/// The family the solid rules give a segment by its mid section: a rectangle, else a flat or a lifted trapezoid.
pub fn section_family(corners: &[[f64; 3]; 8], lifted: bool, place: &Placement) -> Option<Family> {
    let pts: Vec<Vec3> = corners.iter().map(|c| place.point(*c)).collect();
    let (r0, r1) = pts.split_at(SECTION_CORNERS);
    let mid: Vec<Vec3> = r0.iter().zip(r1).map(|(a, b)| a.lerp(*b, 0.5)).collect();
    let plane = Plane::through(&mid)?;
    let shape = cut(&mid.iter().map(|p| plane.local(*p)).collect::<Vec<_>>());
    Some(match shape.pieces.as_slice() {
        [Piece2::Rect { .. }] => Family::RingRect,
        _ if lifted => Family::RingLifted,
        _ => Family::RingFlat,
    })
}

/// Lowers one segment of `mat` from its eight corners (the section at row j, then at row j + 1, in the study's frame).
pub fn segment(mat: Mat, corners: &[[f64; 3]; 8], lifted: bool, tag: PieceTag, place: &Placement) -> Result<Lowering> {
    let degenerate = |what| LowerError::Degenerate { tag, what };
    let family = section_family(corners, lifted, place).ok_or_else(|| degenerate("the section"))?;
    let pts: Vec<Vec3> = corners.iter().map(|c| place.point(*c)).collect();
    let (r0, r1) = pts.split_at(SECTION_CORNERS);
    let exact = along(r0, r1).or_else(|| upright(r0, r1)).filter(|(s, _)| thick(s));
    let (family, (solids, gap)) = match exact {
        Some(solid) => (family, solid),
        None => {
            let one = match route(profile_kind(r0, r1)) {
                RingRoute::OneSolid => approximate(r0, r1).filter(|(s, _)| thick(s)),
                RingRoute::Plates => None,
            };
            match one {
                Some(solid) => (Family::RingOneSolid, solid),
                None => (
                    Family::RingPlates,
                    plates(r0, r1).ok_or_else(|| degenerate("the segment"))?,
                ),
            }
        }
    };
    Ok(Lowering {
        family,
        parts: solids.into_iter().map(|s| (mat, s)).collect(),
        gap,
    })
}

/// Rule 1: the section of row j extruded to row j + 1.
fn along(r0: &[Vec3], r1: &[Vec3]) -> Option<(Vec<Solid>, Gap)> {
    let t = r1[0] - r0[0];
    if r0.iter().zip(r1).any(|(a, b)| ((*b - *a) - t).length() > EPS) {
        return None;
    }
    let plane = Plane::through(r0)?;
    let h = plane.height(r0[0] + t);
    if (h.abs() - t.length()).abs() > EPS {
        return None;
    }
    let c = cut(&r0.iter().map(|p| plane.local(*p)).collect::<Vec<_>>());
    let span = if h > 0.0 { [0.0, h] } else { [h, 0.0] };
    let gap = Gap {
        section: c.gap,
        overshoot: 0.0,
    };
    Some((extrude(&plane, &c, span), gap))
}

/// Rule 2: a rectangle section between two heights, the plan outline extruded up.
fn upright(r0: &[Vec3], r1: &[Vec3]) -> Option<(Vec<Solid>, Gap)> {
    let all: Vec<Vec3> = r0.iter().chain(r1).copied().collect();
    let low = all.iter().map(|p| p.z).fold(f64::INFINITY, f64::min);
    let high = all.iter().map(|p| p.z).fold(f64::NEG_INFINITY, f64::max);
    if high - low <= EPS || all.iter().any(|p| (p.z - low).abs() > EPS && (p.z - high).abs() > EPS) {
        return None;
    }
    for row in [r0, r1] {
        let (lows, highs): (Vec<Vec3>, Vec<Vec3>) = row.iter().partition(|p| (p.z - low).abs() <= EPS);
        let paired = lows.len() == highs.len()
            && lows
                .iter()
                .all(|l| highs.iter().any(|h| (h.plan() - l.plan()).length() <= EPS));
        if !paired {
            return None;
        }
    }
    let base: Vec<Vec3> = all.iter().filter(|p| (p.z - low).abs() <= EPS).copied().collect();
    let plane = Plane::horizontal(Vec3::new(base[0].x, base[0].y, low));
    let c = cut(&base.iter().map(|p| plane.local(*p)).collect::<Vec<_>>());
    let gap = Gap {
        section: c.gap,
        overshoot: 0.0,
    };
    Some((extrude(&plane, &c, [0.0, high - low]), gap))
}

/// Rule 3, one solid ([`RingRoute::OneSolid`]): the mid section along the centres' line, spanning every corner.
fn approximate(r0: &[Vec3], r1: &[Vec3]) -> Option<(Vec<Solid>, Gap)> {
    let (c0, c1) = (centroid(r0), centroid(r1));
    let axis = (c1 - c0).normalise().ok()?;
    let origin = c0.lerp(c1, 0.5);
    let flat = |p: Vec3| p - axis * (p - origin).dot(axis);
    let mid: Vec<Vec3> = r0.iter().zip(r1).map(|(a, b)| flat(a.lerp(*b, 0.5))).collect();
    let plane = Plane::through(&mid)?;
    let c = cut(&mid.iter().map(|p| plane.local(*p)).collect::<Vec<_>>());
    let heights = |row: &[Vec3]| row.iter().map(|p| plane.height(*p)).collect::<Vec<f64>>();
    let (h0, h1) = (heights(r0), heights(r1));
    let all = h0.iter().chain(&h1);
    let lo = all.clone().copied().fold(f64::INFINITY, f64::min);
    let hi = all.copied().fold(f64::NEG_INFINITY, f64::max);
    // The row nearer each end: row j sits at the end the centres' line leaves from.
    let (near_lo, near_hi) = if plane.height(c0) <= plane.height(c1) {
        (&h0, &h1)
    } else {
        (&h1, &h0)
    };
    let overshoot = near_lo
        .iter()
        .map(|h| h - lo)
        .chain(near_hi.iter().map(|h| hi - h))
        .fold(0.0, f64::max);
    let section = r0
        .iter()
        .zip(r1)
        .zip(&mid)
        .flat_map(|((a, b), m)| [(flat(*a) - *m).length(), (flat(*b) - *m).length()])
        .fold(c.gap, f64::max);
    Some((extrude(&plane, &c, [lo, hi]), Gap { section, overshoot }))
}

/// Rule 3, plates ([`RingRoute::Plates`]): a plate on each face, set inward (toward the segment's centre).
fn plates(r0: &[Vec3], r1: &[Vec3]) -> Option<(Vec<Solid>, Gap)> {
    let all: Vec<Vec3> = r0.iter().chain(r1).copied().collect();
    let inside = centroid(&all);
    let mut solids = Vec::new();
    let mut gap = Gap::default();
    for q in 0..SECTION_CORNERS {
        let next = (q + 1) % SECTION_CORNERS;
        let (s, g) = face_plates(&[r0[q], r1[q], r1[next], r0[next]], inside);
        solids.extend(s);
        gap.section = gap.section.max(g);
    }
    (!solids.is_empty()).then_some((solids, gap))
}

/// Whether every part is at least [`MIN_THICKNESS`] every way.
fn thick(solids: &[Solid]) -> bool {
    solids.iter().all(|s| s.size.iter().all(|v| *v >= MIN_THICKNESS))
}

/// One face's plates, with how far they miss it, by the first that fits:
/// one rectangle plate within [`PLATE_FIT`]; the face cut in its plane (within [`PLATE_FIT`] of it); the study's two
/// triangles, each cut in its own plane, a piece of the cut thinner than [`MIN_THICKNESS`] widened to it (by less than
/// [`MIN_THICKNESS`], the widening its miss).
fn face_plates(face: &[Vec3; 4], inside: Vec3) -> (Vec<Solid>, f64) {
    let Some(plane) = inward(face, inside) else {
        return (Vec::new(), 0.0);
    };
    let dev = face.iter().map(|p| plane.height(*p).abs()).fold(0.0, f64::max);
    let local: Vec<_> = face.iter().map(|p| plane.local(*p)).collect();
    let rect = bounding_rect(&local);
    let one = |piece| {
        extrude(
            &plane,
            &Cut {
                pieces: vec![piece],
                gap: 0.0,
            },
            [-MIN_THICKNESS, 0.0],
        )
    };
    if let Some((piece, poke)) = rect {
        let plate = one(piece);
        if dev.max(poke) <= PLATE_FIT && thick(&plate) {
            return (plate, dev.max(poke));
        }
    }
    if dev <= PLATE_FIT {
        let c = cut(&local);
        let parts = extrude(&plane, &c, [-MIN_THICKNESS, 0.0]);
        if thick(&parts) {
            return (parts, dev.max(c.gap));
        }
    }
    let mut halves = Vec::new();
    let mut grown = 0.0f64;
    for tri in [[face[0], face[1], face[2]], [face[0], face[2], face[3]]] {
        let Some(p) = inward(&tri, inside) else {
            continue;
        };
        let mut c = cut(&tri.map(|v| p.local(v)));
        for piece in &mut c.pieces {
            // EPS over the minimum, so the widened size still reaches it after the part's frame is made.
            let (wide, by) = widen(*piece, MIN_THICKNESS + EPS);
            *piece = wide;
            grown = grown.max(by);
        }
        halves.extend(extrude(&p, &c, [-MIN_THICKNESS, 0.0]));
    }
    (halves, grown)
}

/// The plane of `points`, its normal turned away from `inside`; `None` for points with no area.
fn inward(points: &[Vec3], inside: Vec3) -> Option<Plane> {
    let plane = Plane::through(points)?;
    Some(if plane.height(inside) > 0.0 {
        plane.flipped()
    } else {
        plane
    })
}
