//! The fence (`seoul_production_compounds.py:606-660`): each panel's posts with foot plates (a corner's post once),
//! three rails and the mesh bars between its posts; [`posts`] and [`free_ends`] are the floor items' too, and
//! [`bars`] the gate's and the riser guard's.

use geom::Vec2;
use geom::Vec3;
use geom::pymath::degrees;
use geom::pymath::{dist_312, hypot_312};
use seoul_core::facts::peers::RigBar;
use seoul_core::rows::{Ref, Shape};

use crate::compounds::detail::{
    EPS, FENCE_BAR_PITCH, FENCE_BAR_W, FENCE_FOOT, FENCE_POST_PITCH, FENCE_POST_W, FENCE_RAIL_H, FENCE_RAIL_LIFT, Mat,
    part,
};
use crate::compounds::plan::{Turn, stations, top};
use crate::compounds::table::CompoundParts;
use crate::compounds::writer::{Local, Look, Writer};
use crate::error::Result;

/// A plan point of a 3-D one.
fn plan(p: Vec3) -> Vec2 {
    Vec2::new(p.x, p.y)
}

/// `_free_ends`: the panel ends no other end meets (the gap's).
#[must_use]
pub fn free_ends(fences: &[RigBar]) -> Vec<Vec3> {
    let ends: Vec<Vec3> = fences.iter().flat_map(|f| [f.a, f.b]).collect();
    ends.iter()
        .copied()
        .filter(|&p| ends.iter().filter(|&&q| dist_312(plan(p), plan(q)) <= EPS).count() == 1)
        .collect()
}

/// `_is_free`.
fn is_free(p: Vec3, free: &[Vec3]) -> bool {
    free.iter().any(|&q| dist_312(plan(p), plan(q)) <= EPS)
}

/// `_posts`: a panel's frame (at its start, u along it) and its posts' stations, at most `FENCE_POST_PITCH` apart, a
/// free end's post standing inside the panel.
#[must_use]
pub fn posts(f: &RigBar, free: &[Vec3]) -> (Turn, Vec<f64>) {
    let length = dist_312(plan(f.a), plan(f.b));
    let yaw = degrees((f.b.y - f.a.y).atan2(f.b.x - f.a.x));
    let s0 = if is_free(f.a, free) { FENCE_POST_W / 2.0 } else { 0.0 };
    let s1 = if is_free(f.b, free) {
        length - FENCE_POST_W / 2.0
    } else {
        length
    };
    (Turn::new(f.a.x, f.a.y, yaw), stations(s0, s1, FENCE_POST_PITCH))
}

/// `_bars`: bars from `zs.0` to `zs.1` along a frame's u at its `v`, between neighbouring posts, at most `pitch` apart,
/// the first and last against each post's face.
#[allow(clippy::too_many_arguments)]
pub fn bars(
    w: &mut Writer,
    id: &str,
    frame: Turn,
    posts: &[f64],
    zs: (f64, f64),
    post_w: f64,
    model: &Ref,
    pitch: f64,
    v: f64,
) -> Result<()> {
    let clear = (post_w + FENCE_BAR_W) / 2.0;
    let look = Look::detail(id, part::BAR, Mat::Fence, false);
    for pair in posts.windows(2) {
        for s in stations(pair[0] + clear, pair[1] - clear, pitch) {
            let at = Local::at(frame, s, v, (zs.0 + zs.1) / 2.0);
            w.local(
                look,
                model,
                Shape::Box,
                at,
                Vec3::new(FENCE_BAR_W, FENCE_BAR_W, zs.1 - zs.0),
            )?;
        }
    }
    Ok(())
}

/// `_panel`: one panel's posts with foot plates, three rails and mesh bars; `placed` the posts already standing.
fn panel(
    w: &mut Writer,
    f: &RigBar,
    base: f64,
    free: &[Vec3],
    placed: &mut Vec<(f64, f64)>,
    model: &Ref,
) -> Result<()> {
    let (frame, stops) = posts(f, free);
    let top = f.a.z + f.h / 2.0;
    let [foot_side, foot_t] = FENCE_FOOT;
    for &s in &stops {
        let (x, y) = frame.to_plan(s, 0.0);
        if placed.iter().any(|q| hypot_312(x - q.0, y - q.1) <= FENCE_POST_W / 2.0) {
            continue;
        }
        placed.push((x, y));
        let post = Look::detail(&f.id, part::POST, Mat::Fence, false);
        let at = Local::at(frame, s, 0.0, (base + top) / 2.0);
        w.local(
            post,
            model,
            Shape::Box,
            at,
            Vec3::new(FENCE_POST_W, FENCE_POST_W, top - base),
        )?;
        let foot = Look::detail(&f.id, part::FOOT, Mat::Fence, true);
        let at = Local::at(frame, s, 0.0, base + foot_t / 2.0);
        w.local(foot, model, Shape::Box, at, Vec3::new(foot_side, foot_side, foot_t))?;
    }
    let rails = [top - FENCE_RAIL_H / 2.0, base + FENCE_RAIL_LIFT, (base + top) / 2.0];
    for (i, z) in rails.into_iter().enumerate() {
        let look = if i == 0 {
            Look::of(&f.id, Mat::Fence)
        } else {
            Look::detail(&f.id, part::RAIL, Mat::Fence, false)
        };
        let (a, b) = (Vec3::new(f.a.x, f.a.y, z), Vec3::new(f.b.x, f.b.y, z));
        w.member(look, model, Shape::Box, a, b, f.w, FENCE_RAIL_H)?;
    }
    let zs = (base + FENCE_RAIL_LIFT, top - FENCE_RAIL_H);
    bars(w, &f.id, frame, &stops, zs, FENCE_POST_W, model, FENCE_BAR_PITCH, 0.0)
}

/// `_fence`: every panel, on the plinth's top.
pub fn fence(w: &mut Writer, c: &CompoundParts, model: &Ref) -> Result<()> {
    let base = top(&c.plinth);
    let free = free_ends(&c.fences);
    let mut placed = Vec::new();
    for f in &c.fences {
        panel(w, f, base, &free, &mut placed, model)?;
    }
    Ok(())
}
