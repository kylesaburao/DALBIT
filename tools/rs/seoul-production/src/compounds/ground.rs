//! The ground (`seoul_production_compounds.py:396-603`): the pad and the plinth cut round the riser well, the brass
//! lines on the plinth's top edges, and round the well (answers 108, 111) the hatch propped open as the barrier on its
//! hatch side and the riser guard on each side neither the access side, the hatch side, the plinth's edge nor closed
//! by the fence, broken where a floor item ([`floor_items`]) closes it.

use geom::Vec3;
use seoul_core::facts::peers::RigBar;
use seoul_core::rows::{Ref, Shape};

use crate::compounds::detail::{
    ACCESS_SIDE, ALIGN_TOL, EPS, FENCE_BAR_W, FENCE_FOOT, FENCE_POST_W, GUARD_POST, HATCH_GAP, HATCH_HANDLE,
    HATCH_HANDLE_DROP, HATCH_KNUCKLE, HATCH_KNUCKLE_AT, HATCH_T, Mat, PLINTH_BRASS, QUARTER, TOUCHING_BAR_PITCH, part,
};
use crate::compounds::fence::bars;
use crate::compounds::floor::floor_items;
use crate::compounds::ladder::HouseValues;
use crate::compounds::pieces::{EdgeLine, edge_lines, pieces};
use crate::compounds::plan::{Rect, Turn, box_corners, frame, hole_in, stations, top};
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{Local, Look, Writer};
use crate::error::{ProductionError, Result};
use crate::names::rows::{numbered, source};
use seoul_core::facts::peers::RigBox;
use seoul_core::facts::production::RiserBox;

/// A side of the well's hole: whether it runs along u, its outward normal's sign, its coordinate across and its span
/// along (`_hole_sides`' tuples).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Side {
    /// It runs along u.
    pub along_u: bool,
    /// Its outward normal's sign.
    pub sign: f64,
    /// Its coordinate across.
    pub at: f64,
    /// Its span's start.
    pub lo: f64,
    /// Its span's end.
    pub hi: f64,
}

/// A side by its axis and sign, as `_riser_sides` names one.
type SideKey = (bool, f64);

/// `_riser_sides`: the well's access side and hatch side in the plinth's frame.
fn riser_sides(riser: &RiserBox, plinth: &RigBox) -> (SideKey, SideKey) {
    let turn = geom::pymath::py_mod(riser.yaw - plinth.yaw, 4.0 * QUARTER) / QUARTER;
    let k = geom::pymath::py_mod(pyround_half_even(turn), 4.0);
    let along_u = geom::pymath::py_mod(k, 2.0) == 1.0;
    let plus = if k < 2.0 { 1.0 } else { -1.0 };
    ((along_u, plus * ACCESS_SIDE), (along_u, -plus * ACCESS_SIDE))
}

/// Python's `round(x)` on a float: to the nearest integer, ties to even.
fn pyround_half_even(x: f64) -> f64 {
    x.round_ties_even()
}

/// `_side_at`: a hole side's coordinate across it and its span along it.
fn side_at(hole: Rect, side: SideKey) -> (f64, f64, f64) {
    let [u0, u1, v0, v1] = hole;
    let (along_u, sign) = side;
    if along_u {
        (if sign > 0.0 { v1 } else { v0 }, u0, u1)
    } else {
        (if sign > 0.0 { u1 } else { u0 }, v0, v1)
    }
}

/// `_hole_sides`.
fn hole_sides(hole: Rect) -> [Side; 4] {
    let [u0, u1, v0, v1] = hole;
    let side = |along_u, sign, at, lo, hi| Side {
        along_u,
        sign,
        at,
        lo,
        hi,
    };
    [
        side(true, -1.0, v0, u0, u1),
        side(true, 1.0, v1, u0, u1),
        side(false, -1.0, u0, v0, v1),
        side(false, 1.0, u1, v0, v1),
    ]
}

/// `_guard_rail`: the landing guard whose section the riser guard's top rail takes.
fn guard_rail(c: &CompoundParts) -> Result<&RigBar> {
    c.pylon.guards.first().ok_or_else(|| {
        ProductionError::Name(format!(
            "seoul_production_compounds: compound {} has no landing guard to take the riser guard's rail section from",
            c.index
        ))
    })
}

/// `well_guard_depth`: the riser guard's depth outside the well's edge, its thickest member's.
#[must_use]
pub fn well_guard_depth(rail_w: f64) -> f64 {
    GUARD_POST[0].max(rail_w).max(FENCE_BAR_W)
}

/// `_guard_depth`.
fn guard_depth(c: &CompoundParts) -> Result<f64> {
    Ok(well_guard_depth(guard_rail(c)?.w))
}

/// `_fence_reach`: where the fence reaches toward the hole across `side` (its posts' and feet's inner faces,
/// `ALIGN_TOL` clear) when a panel parallel to the side leaves less than `room` between its inner face and the edge.
fn fence_reach(c: &CompoundParts, side: Side, room: f64) -> Option<f64> {
    let f = frame(&c.plinth);
    for fb in &c.fences {
        let (a, b) = (f.to_local((fb.a.x, fb.a.y)), f.to_local((fb.b.x, fb.b.y)));
        let (ak, bk, a_along, b_along) = if side.along_u {
            (a.1, b.1, a.0, b.0)
        } else {
            (a.0, b.0, a.1, b.1)
        };
        if (ak - bk).abs() > ALIGN_TOL {
            continue;
        }
        let (s0, s1) = if a_along <= b_along {
            (a_along, b_along)
        } else {
            (b_along, a_along)
        };
        if s1 <= side.lo + EPS || side.hi - EPS <= s0 {
            continue;
        }
        let line = (ak + bk) / 2.0;
        let face = line - side.sign * fb.w / 2.0;
        if side.sign * (line - side.at) > 0.0 && side.sign * (face - side.at) < room {
            let reach = fb.w.max(FENCE_POST_W).max(FENCE_FOOT[0]) / 2.0 + ALIGN_TOL;
            return Some(line - side.sign * reach);
        }
    }
    None
}

/// `_hatch`: the well's hatch, propped open as the barrier on its hatch side.
fn hatch(w: &mut Writer, parts: &CompoundParts, riser: &RiserBox, hole: Rect, model: &Ref) -> Result<()> {
    let hid = numbered(source::RISER_HATCH, parts.index);
    let f = frame(&parts.plinth);
    let ptop = top(&parts.plinth);
    let (_, hatch_side) = riser_sides(riser, &parts.plinth);
    let (along_u, sign) = hatch_side;
    let (at, lo, hi) = side_at(hole, hatch_side);
    let [u0, u1, v0, v1] = hole;
    let depth = if along_u { v1 - v0 } else { u1 - u0 };
    let mid = (lo + hi) / 2.0;
    let hinge = if along_u {
        f.to_plan(mid, at)
    } else {
        f.to_plan(at, mid)
    };
    let edge = Turn::new(hinge.0, hinge.1, f.yaw + if along_u { 0.0 } else { QUARTER });
    let out = if along_u { sign } else { -sign };
    let (plate_l, plate_h) = (hi - lo - 2.0 * HATCH_GAP, depth - 2.0 * HATCH_GAP);
    let side = Side {
        along_u,
        sign,
        at,
        lo,
        hi,
    };
    let back = fence_reach(parts, side, guard_depth(parts)?).map_or(0.0, |reach| 0.0f64.min(sign * (reach - at)));
    let plate_v = out * (back - HATCH_T / 2.0);
    let well_v = plate_v - out * HATCH_T / 2.0;
    let at_plate = Local::at(edge, 0.0, plate_v, ptop + plate_h / 2.0);
    w.local(
        Look::of(&hid, Mat::Steel),
        model,
        Shape::Box,
        at_plate,
        Vec3::new(plate_l, HATCH_T, plate_h),
    )?;
    let [knuckle_d, knuckle_l] = HATCH_KNUCKLE;
    for share in HATCH_KNUCKLE_AT {
        let at = Local::at(
            edge,
            plate_l * (share - 0.5),
            well_v - out * knuckle_d / 2.0,
            ptop + knuckle_d / 2.0,
        );
        let look = Look::detail(&hid, part::KNUCKLE, Mat::Steel, true);
        w.local(look, model, Shape::Cyl, at, Vec3::new(knuckle_l, knuckle_d, knuckle_d))?;
    }
    let [handle_along, handle_proud, handle_tall] = HATCH_HANDLE;
    let at = Local::at(
        edge,
        0.0,
        well_v - out * handle_proud / 2.0,
        ptop + plate_h - HATCH_HANDLE_DROP,
    );
    let look = Look::detail(&hid, part::HANDLE, Mat::Steel, true);
    w.local(
        look,
        model,
        Shape::Box,
        at,
        Vec3::new(handle_along, handle_proud, handle_tall),
    )
    .map(|_| ())
}

/// A riser guard run: its side's axis and sign, its members' outer plane and its ends (post centres).
struct Run {
    along_u: bool,
    sign: f64,
    plane: f64,
    lo: f64,
    hi: f64,
}

/// `_well_guard_runs`.
fn well_guard_runs(parts: &CompoundParts, riser: &RiserBox, hole: Rect) -> Result<Vec<Run>> {
    let (hu, hv) = (parts.plinth.s.x / 2.0, parts.plinth.s.y / 2.0);
    let (access, hatch_side) = riser_sides(riser, &parts.plinth);
    let depth = guard_depth(parts)?;
    let post_half = GUARD_POST[0] / 2.0;
    let off = depth - post_half;
    let mut stop: Vec<(SideKey, f64)> = Vec::new();
    let mut open = Vec::new();
    for side in hole_sides(hole) {
        let key = (side.along_u, side.sign);
        let edge = if side.along_u { hv } else { hu };
        let reach = fence_reach(parts, side, depth);
        if (side.at.abs() - edge).abs() <= EPS {
            stop.push((key, side.sign * edge - side.sign * post_half));
        } else if let Some(r) = reach {
            stop.push((key, r - side.sign * post_half));
        } else {
            stop.push((key, side.at + side.sign * off));
            if key != access && key != hatch_side {
                open.push(side);
            }
        }
    }
    let stop_at = |key: SideKey| {
        stop.iter()
            .find(|(k, _)| *k == key)
            .map(|&(_, s)| s)
            .ok_or_else(|| ProductionError::Name(format!("compound {}: a well side without its stop", parts.index)))
    };
    open.iter()
        .map(|s| {
            Ok(Run {
                along_u: s.along_u,
                sign: s.sign,
                plane: s.at + s.sign * depth,
                lo: stop_at((!s.along_u, -1.0))?,
                hi: stop_at((!s.along_u, 1.0))?,
            })
        })
        .collect()
}

/// `_item_spans`: the spans along a line at `at` where a floor item stands within `reach` of it, each widened by
/// `reach` and `ALIGN_TOL`.
fn item_spans(parts: &CompoundParts, along_u: bool, at: f64, reach: f64) -> Vec<(f64, f64)> {
    floor_items(parts)
        .into_iter()
        .filter_map(|item| {
            let [u0, u1, v0, v1] = item.rect;
            let (lo_a, hi_a, lo_x, hi_x) = if along_u { (u0, u1, v0, v1) } else { (v0, v1, u0, u1) };
            (lo_x < at + reach && at - reach < hi_x).then_some((lo_a - reach - ALIGN_TOL, hi_a + reach + ALIGN_TOL))
        })
        .collect()
}

/// `_free_spans`: [lo, hi] less the blocked spans, as the pieces longer than `shortest`.
fn free_spans(lo: f64, hi: f64, mut blocked: Vec<(f64, f64)>, shortest: f64) -> Vec<(f64, f64)> {
    blocked.sort_by(|a, b| a.0.total_cmp(&b.0).then(a.1.total_cmp(&b.1)));
    let (mut pieces, mut start) = (Vec::new(), lo);
    for (a, b) in blocked {
        if a > start {
            pieces.push((start, a.min(hi)));
        }
        start = start.max(b);
    }
    if start < hi {
        pieces.push((start, hi));
    }
    pieces.into_iter().filter(|(a, b)| b - a > shortest).collect()
}

/// `_well_guard`: the riser guard on its runs, broken where a floor item closes the run.
fn well_guard(
    w: &mut Writer,
    parts: &CompoundParts,
    riser: &RiserBox,
    hole: Rect,
    house: HouseValues,
    model: &Ref,
) -> Result<()> {
    let gid = numbered(source::RISER_GUARD, parts.index);
    let (f, ptop) = (frame(&parts.plinth), top(&parts.plinth));
    let (g, depth) = (guard_rail(parts)?, guard_depth(parts)?);
    let rail = ptop + house.balustrade_h - g.h / 2.0;
    let foot = rail - g.h / 2.0;
    let post_w = GUARD_POST[0];
    for run in well_guard_runs(parts, riser, hole)? {
        let origin = if run.along_u {
            f.to_plan(0.0, run.plane)
        } else {
            f.to_plan(run.plane, 0.0)
        };
        let rf = Turn::new(origin.0, origin.1, f.yaw + if run.along_u { 0.0 } else { QUARTER });
        let out = if run.along_u { run.sign } else { -run.sign };
        let flush = |d: f64| -out * d / 2.0;
        let plan = |s: f64, z: f64| {
            let (x, y) = rf.to_plan(s, flush(g.w));
            Vec3::new(x, y, z)
        };
        let spans = item_spans(parts, run.along_u, run.plane - run.sign * depth / 2.0, depth / 2.0);
        for (lo, hi) in free_spans(run.lo, run.hi, spans, GUARD_POST[0]) {
            let posts = stations(lo, hi, GUARD_POST[1]);
            for &s in &posts {
                let at = Local::at(rf, s, flush(post_w), (ptop + foot) / 2.0);
                let look = Look::detail(&gid, part::POST, Mat::Fence, false);
                w.local(look, model, Shape::Box, at, Vec3::new(post_w, post_w, foot - ptop))?;
            }
            w.member(
                Look::of(&gid, Mat::Fence),
                model,
                Shape::Box,
                plan(lo, rail),
                plan(hi, rail),
                g.w,
                g.h,
            )?;
            bars(
                w,
                &gid,
                rf,
                &posts,
                (ptop, foot),
                post_w,
                model,
                TOUCHING_BAR_PITCH,
                flush(FENCE_BAR_W),
            )?;
        }
    }
    Ok(())
}

/// `_ground`: the pad and the plinth cut round the riser well, the plinth's brass lines, and the hatch and the riser
/// guard when the well opens the plinth.
pub fn ground(w: &mut Writer, c: &CompoundParts, riser: &RiserBox, house: HouseValues, model: &Ref) -> Result<()> {
    let corners = box_corners(&RigBox {
        id: riser.id.clone(),
        c: riser.c,
        s: riser.s,
        yaw: riser.yaw,
    });
    pieces(w, &c.pad, hole_in(&c.pad, &corners), Mat::Concrete, model)?;
    let hole = hole_in(&c.plinth, &corners);
    pieces(w, &c.plinth, hole, Mat::Concrete, model)?;
    let brass = EdgeLine {
        id: &c.plinth.id,
        detail: part::BRASS,
        mat: Mat::Bronze,
        size: PLINTH_BRASS,
        z_base: top(&c.plinth),
    };
    edge_lines(w, &c.plinth, hole, brass, model)?;
    if let Some(hole) = hole {
        hatch(w, c, riser, hole, model)?;
        well_guard(w, c, riser, hole, house, model)?;
    }
    Ok(())
}
