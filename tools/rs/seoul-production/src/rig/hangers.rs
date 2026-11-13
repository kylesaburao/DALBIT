//! `production.hangers.main` (layer 2, package PR3): the ring hangers under the Roof's spine curves (`ring_hangers`
//! and `curve_spine`, `seoul_production_spines.py:194-302`, with the Rig table's rounding, `_rounded_spine` and
//! `_rounded_hanger`, `seoul_production_rigtable.py:149-155`, `257-263`), answer 139: every ring hangs from every spine.
//!
//! - A spine hangs from its soffit ([`hang_line`]): its curve less half its depth, each point rounded as the table's.
//!   The spines are taken in the Rig table's truss order ([`truss_order`]: ascending archive azimuth about the rings'
//!   centre).
//! - For every ring, then every spine, one hanger ([`ring_hangers`]): plumb from the soffit point over the ring's band
//!   nearest its mid radius (`_over_band`'s 60 bisections, kept: they feed the RingGaps), or raked from the soffit's
//!   inner end to the band's mid radius under that end's bearing; its foot the archive primary hanger's reach
//!   (`engage`) under the ring's top; its section the first archive hanger's. The production ring's hangers keep the
//!   archive hangers' ids (each the one whose top stands nearest in plan), the rest take house ids in ring then spine
//!   order.
//! - Under a sloped soffit a hanger stops short by the slope over its half diagonal and carries a Saddle (`_saddle`):
//!   a wedge in the hanger's finish, a square of its diagonal along the soffit's bearing, its flat underside on the
//!   hanger's top, numbered from 1 in ring then spine order.
//!
//! The rows are [`crate::frame::hanger`]'s. The hangers follow the Rust spine curves, which have no byte parity with
//! the Python's (design section 11): `tests/hangers_page.rs` holds every hanger and saddle to the page by id, and a
//! move goes to the director first.

use geom::pymath::{degrees, dist, hypot, py_mod};
use geom::{Vec2, Vec3};
use graph::{BuildInputs, Node, NodeId, SourceId};
use seoul_core::ElementId;
use seoul_core::archive::Object;
use seoul_core::facts::peers::{Hanger, Saddle};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{RigBar, RigRing, SpineCurve};
use seoul_core::frames::{FULL_TURN, Frames, PLAN_FROM_ARCHIVE};
use seoul_core::sources::frames_from;

use crate::error::ProductionError;
use crate::frame::hanger::hanger_parts;
use crate::names::ids::{self, MAIN, link};
use crate::names::kinds::{HANGERS, Layer};
use crate::names::rows::{numbered, source};
use crate::node::{BuildResult, ElementOut, Inputs, NodeCtx, element_node};
use crate::portal::{portal_beam, v};
use crate::rig::rings::{ROLE_PRODUCTION, ring_ids};
use crate::rig::{archive_objects, by_id, element_of, rings_from};

/// The archive's primary hangers' role (`Role.PRIMARY_HANGER`, `seoul_production.py:78`).
pub const ROLE_PRIMARY_HANGER: &str = "primary_hanger";
/// A soffit point this far past a ring's band edge still lies over the band (`HANG_TOL`,
/// `seoul_production_spines.py:104`), studs.
pub const HANG_TOL: f64 = 1e-3;
/// A soffit flatter than this takes no saddle (`SADDLE_SLOPE_MIN`, `seoul_production_spines.py:101`).
pub const SADDLE_SLOPE_MIN: f64 = 1e-6;
/// A saddle's sloped top stands this under the soffit line (`SADDLE_SET`, `seoul_production_spines.py:102`), studs.
pub const SADDLE_SET: f64 = 0.01;
/// The bisections that find a segment's point at a band's mid radius (`_over_band`'s `range(60)`).
pub const BISECTIONS: u32 = 60;
/// A turned axis this close to plumb takes yaw 0 (`PARALLEL`, `seoul_roof_ribs_layout.py:89`, which `angles` reads).
pub const PARALLEL: f64 = 1e-9;

/// `_radius`: a plan radius about `c`.
fn radius(p: Vec3, c: Vec2) -> f64 {
    hypot(p.x - c.x, p.y - c.y)
}

/// `a + (b - a) t` per coordinate.
fn lerp(a: Vec3, b: Vec3, t: f64) -> Vec3 {
    Vec3::new(a.x + (b.x - a.x) * t, a.y + (b.y - a.y) * t, a.z + (b.z - a.z) * t)
}

/// `curve_spine`'s `Hang`, rounded (`_rounded_spine`): the curve's soffit, each point less half the spine's depth.
#[must_use]
pub fn hang_line(curve: &SpineCurve) -> Vec<Vec3> {
    curve
        .points
        .iter()
        .map(|p| v(Vec3::new(p.x, p.y, p.z - curve.section.h / 2.0)))
        .collect()
}

/// The curves in the Rig table's truss order: ascending archive azimuth (plan bearing less `PLAN_FROM_ARCHIVE`, in
/// [0, 360)) of each curve's spring about `centre`.
#[must_use]
pub fn truss_order(curves: &[SpineCurve], centre: Vec2) -> Vec<SpineCurve> {
    let azimuth = |c: &SpineCurve| {
        let p = c.points.first().copied().unwrap_or(c.spring);
        py_mod(
            degrees((p.y - centre.y).atan2(p.x - centre.x)) - PLAN_FROM_ARCHIVE,
            FULL_TURN,
        )
    };
    let mut out = curves.to_vec();
    out.sort_by(|a, b| azimuth(a).total_cmp(&azimuth(b)));
    out
}

/// `_over_band`: the soffit point over the band `lo..hi` (plan radius about `c`) nearest its mid radius, if any.
fn over_band(hang: &[Vec3], c: Vec2, lo: f64, hi: f64) -> Option<Vec3> {
    let want = (lo + hi) / 2.0;
    let mut best: Option<Vec3> = None;
    for w in hang.windows(2) {
        let (a, b) = (w[0], w[1]);
        let (ra, rb) = (radius(a, c), radius(b, c));
        let mut pts = vec![a, b];
        if (ra - want) * (rb - want) < 0.0 {
            let (mut t0, mut t1) = (0.0, 1.0);
            for _ in 0..BISECTIONS {
                let tm = (t0 + t1) / 2.0;
                if (radius(lerp(a, b, tm), c) - want) * (ra - want) > 0.0 {
                    t0 = tm;
                } else {
                    t1 = tm;
                }
            }
            pts.push(lerp(a, b, t0));
        }
        for p in pts {
            let r = radius(p, c);
            let nearer = best.is_none_or(|q| (r - want).abs() < (radius(q, c) - want).abs());
            if lo - HANG_TOL <= r && r <= hi + HANG_TOL && nearer {
                best = Some(p);
            }
        }
    }
    best
}

/// `_hanger_ends`: a hanger's top and foot on `ring` under the soffit `hang`, its foot `engage` under the ring's top.
fn hanger_ends(ring: &RigRing, hang: &[Vec3], engage: f64) -> Result<(Vec3, Vec3), ProductionError> {
    let (c, lo, hi) = (ring.centre, ring.inner_r, ring.outer_r);
    let foot = ring.z_max - engage;
    if let Some(top) = over_band(hang, c, lo, hi) {
        return Ok((top, Vec3::new(top.x, top.y, foot)));
    }
    let tip = *hang
        .last()
        .ok_or_else(|| ProductionError::Name("a spine with no soffit".to_owned()))?;
    let r = radius(tip, c);
    let mid = (lo + hi) / 2.0;
    let foot_at = Vec3::new(c.x + (tip.x - c.x) * mid / r, c.y + (tip.y - c.y) * mid / r, foot);
    Ok((tip, foot_at))
}

/// `_nearest_archive`: the id of the archive hanger whose top end stands nearest `tip` in plan.
fn nearest_archive(archive: &[RigBar], tip: Vec3) -> Result<String, ProductionError> {
    let mut best: Option<(&RigBar, f64)> = None;
    for h in archive {
        let top = if h.b.z > h.a.z { h.b } else { h.a };
        let gap = dist(tip.plan(), top.plan());
        if best.is_none_or(|(_, g)| gap < g) {
            best = Some((h, gap));
        }
    }
    best.map(|(h, _)| h.id.clone())
        .ok_or_else(|| ProductionError::Name("no archive primary hangers".to_owned()))
}

/// `_slope_at`: the soffit segment nearest a plan point's rise per plan stud (its size) and uphill plan direction.
fn slope_at(hang: &[Vec3], point: Vec3) -> (f64, Vec2) {
    let (mut best, mut out) = (f64::INFINITY, (0.0, Vec2::new(1.0, 0.0)));
    for w in hang.windows(2) {
        let (a, b) = (w[0], w[1]);
        let length = dist(a.plan(), b.plan());
        if length <= 0.0 {
            continue;
        }
        let d = Vec2::new((b.x - a.x) / length, (b.y - a.y) / length);
        let t = length.min((point.x - a.x) * d.x + (point.y - a.y) * d.y).max(0.0);
        let gap = hypot(a.x + d.x * t - point.x, a.y + d.y * t - point.y);
        if gap < best {
            let rise = (b.z - a.z) / length;
            let up = if rise >= 0.0 { d } else { Vec2::new(-d.x, -d.y) };
            (best, out) = (gap, (rise.abs(), up));
        }
    }
    out
}

/// `seoul_roof_ribs_layout.angles`: the row angles (yaw, pitch, roll), degrees, whose local +X is `ex` and local +Y is
/// `ey` (plan unit vectors, square to each other).
fn angles(ex: Vec3, ey: Vec3) -> Vec3 {
    let (xw, yw) = ([ex.x, ex.z, -ex.y], [ey.x, ey.z, -ey.y]);
    let pitch = xw[1].clamp(-1.0, 1.0).asin();
    let yaw = if hypot(xw[0], xw[2]) > PARALLEL {
        (-xw[2]).atan2(xw[0])
    } else {
        0.0
    };
    let y0 = [-pitch.sin() * yaw.cos(), pitch.cos(), pitch.sin() * yaw.sin()];
    let z0 = [yaw.sin(), 0.0, yaw.cos()];
    let dot = |a: [f64; 3], b: [f64; 3]| a[0] * b[0] + a[1] * b[1] + a[2] * b[2];
    let roll = dot(yw, z0).atan2(dot(yw, y0));
    Vec3::new(degrees(yaw), degrees(pitch), degrees(roll))
}

/// `_saddle`: the saddle over a hanger whose top sits at `seat` on the soffit, numbered `number`, or none under a
/// level soffit. Local +Z (the wedge's flat face) points down and local +Y downhill, so its upright face stands uphill.
fn saddle(hang: &[Vec3], seat: Vec3, width: f64, number: u32) -> Option<Saddle> {
    let (slope, up) = slope_at(hang, seat);
    if slope < SADDLE_SLOPE_MIN {
        return None;
    }
    let side = width * 2.0_f64.sqrt();
    let ey = Vec3::new(-up.x, -up.y, 0.0);
    let ex = Vec3::new(-ey.y, ey.x, 0.0);
    Some(Saddle {
        id: numbered(source::HANGER_SADDLE, number),
        seat,
        c: Vec3::new(seat.x, seat.y, seat.z - SADDLE_SET),
        size: Vec3::new(side, slope * side, side),
        angles: angles(ex, ey),
    })
}

/// `_rounded_hanger`: the ends, and a saddle's seat and centre, rounded as the table's.
fn rounded(h: Hanger) -> Hanger {
    Hanger {
        bar: RigBar {
            a: v(h.bar.a),
            b: v(h.bar.b),
            ..h.bar
        },
        saddle: h.saddle.map(|s| Saddle {
            seat: v(s.seat),
            c: v(s.c),
            ..s
        }),
    }
}

/// `ring_hangers` with the table's rounding: every ring's hangers, one per soffit in `spines` (each a [`hang_line`],
/// in truss order); `archive` the archive primary hanger rows by id (the section, the reach into the production ring
/// and the production ring's ids).
pub fn ring_hangers(
    rings: &[RigRing],
    spines: &[Vec<Vec3>],
    archive: &[RigBar],
) -> Result<Vec<Hanger>, ProductionError> {
    let production = rings
        .iter()
        .find(|r| r.role == ROLE_PRODUCTION)
        .ok_or_else(|| ProductionError::Name("no production ring".to_owned()))?;
    let first = archive
        .first()
        .ok_or_else(|| ProductionError::Name("no archive primary hangers".to_owned()))?;
    let engage = production.z_max - first.a.z.min(first.b.z);
    let (mut out, mut house, mut saddles) = (Vec::new(), 0, 0);
    for ring in rings {
        for hang in spines {
            let (a, b) = hanger_ends(ring, hang, engage)?;
            let id = if std::ptr::eq(ring, production) {
                nearest_archive(archive, a)?
            } else {
                house += 1;
                numbered(source::RING_HANGER, house)
            };
            let mut bar = RigBar {
                id,
                a,
                b,
                w: first.w,
                h: first.h,
            };
            let seat = saddle(hang, a, first.w, saddles + 1);
            if let Some(s) = &seat {
                saddles += 1;
                bar.a = Vec3::new(a.x, a.y, s.c.z - s.size.y / 2.0);
            }
            out.push(rounded(Hanger { bar, saddle: seat }));
        }
    }
    Ok(out)
}

/// The archive's primary hangers as rows, by id (`_all_of(ctx, Role.PRIMARY_HANGER, _beam)`).
pub fn archive_hangers(frames: &Frames, objects: &[Object]) -> Result<Vec<RigBar>, ProductionError> {
    by_id(objects, ROLE_PRIMARY_HANGER)
        .into_iter()
        .map(|o| portal_beam(frames, o))
        .collect()
}

/// The hangers element: the hangers under `curves` (any order: taken in [`truss_order`] about the first ring's
/// centre) on `rings`, their rows, and the hangers as its fact.
pub fn hangers(
    owner: ElementId,
    curves: &[SpineCurve],
    rings: &[RigRing],
    archive: &[RigBar],
) -> Result<ElementOut<Vec<Hanger>>, ProductionError> {
    let centre = rings
        .first()
        .ok_or_else(|| ProductionError::Name("no rings to hang".to_owned()))?
        .centre;
    let spines: Vec<Vec<Vec3>> = truss_order(curves, centre).iter().map(hang_line).collect();
    let rows = ring_hangers(rings, &spines, archive)?;
    Ok(ElementOut {
        rows: hanger_parts(owner, &rows)?,
        keep_outs: Vec::new(),
        facts: rows,
        layout: (),
    })
}

/// `production.hangers.main`.
pub fn hangers_id() -> Result<NodeId, ProductionError> {
    ids::production(HANGERS, MAIN)
}

/// The hangers' build: each tower's spine curve, the rings, then the frames and the archive's primary hangers from
/// `sources`.
pub fn build_hangers(
    inputs: &BuildInputs,
    towers: &[TowerKey],
    rings: &[String],
    sources: &[SourceId],
) -> BuildResult<Vec<Hanger>> {
    let curves = towers
        .iter()
        .map(|&t| {
            let id = ids::spine_curve(t)?;
            Ok(inputs.get::<ElementOut<SpineCurve>>(&link(Layer::Primary, &id)?)?.facts)
        })
        .collect::<Result<Vec<_>, graph::BuildError>>()?;
    let rows = rings_from(inputs, Layer::Primary, rings)?;
    let frames = frames_from(inputs)?;
    let archive = archive_hangers(&frames, &archive_objects(inputs, sources)?)?;
    Ok(hangers(element_of(&hangers_id()?)?, &curves, &rows, &archive)?)
}

/// `production.hangers.main`: each tower's spine curve, every ring, then the source items it reads (the frames'
/// datum items and the archive's primary hangers).
pub fn hangers_node(
    ctx: &NodeCtx,
    towers: &[TowerKey],
    rings: &[String],
    sources: &[SourceId],
) -> Result<Node, ProductionError> {
    let curves = towers
        .iter()
        .map(|&t| ids::spine_curve(t))
        .collect::<Result<Vec<_>, _>>()?;
    let inputs = Inputs::new(Layer::Primary)
        .nodes(&curves)?
        .nodes(&ring_ids(rings)?)?
        .sources(sources);
    let (towers, rings, reads) = (towers.to_vec(), rings.to_vec(), sources.to_vec());
    element_node(ctx, HANGERS, MAIN, inputs, move |i| {
        build_hangers(i, &towers, &rings, &reads)
    })
}
