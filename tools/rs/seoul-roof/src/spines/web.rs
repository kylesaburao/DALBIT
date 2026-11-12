//! A spine's web (`seoul_roof_spines`' "the web"): the plumb verticals at the inner panel points, each panel point's
//! node, the work points settled in at most `FIT_STEPS` passes (rule A9: an error when they don't settle), the
//! diagonals cut square on their ends' plumb faces with a wedge filling each cut, and the bolt caps at a panel point.

use geom::pymath::dist;
use geom::{Vec2, Vec3};

use crate::spines::consts::{
    BOLT_SPREAD, BOLTS_PER_SIDE, CHORD_H, DIAGONAL_D, EPS, FIT_STEPS, JOINT_W, SOFFIT_BOLT_AT, SpineRules, VERTICAL_W,
};
use crate::spines::error::{Result, SpineError};
use crate::spines::layout::{Bay, Spine};
use crate::spines::solids::{PartSolid, Tri, box_solid, tri};

/// A diagonal end's node: `t` its work point's line, `hv` the vertical's half-width (0 at a spine end), `top` whether
/// the diagonals meet it under the top chord, `edge` the plumb z it is set in from.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Node {
    /// The line.
    pub t: f64,
    /// The vertical's half-width.
    pub hv: f64,
    /// Under the top chord.
    pub top: bool,
    /// The plumb z it is set in from.
    pub edge: f64,
}

/// The web's half-width across: inside the chords' sides by `COPLANAR_SET`.
fn web_half(sp: &Spine, rules: &SpineRules) -> f64 {
    sp.section.wc - rules.coplanar_set
}

/// The z at `t - hv` and `t + hv` of a straight line on the near side of a chord face that may turn at `t`
/// (`_kinked_line`).
fn kinked_line(face: impl Fn(f64) -> f64, t: f64, hv: f64, sign: f64) -> (f64, f64) {
    let (z0, zt, z1) = (face(t - hv), face(t), face(t + hv));
    let (sl, sr) = ((zt - z0) / hv, (z1 - zt) / hv);
    if sign * (sr - sl) >= -EPS {
        let s = (sl + sr) / 2.0;
        return (zt - s * hv, zt + s * hv);
    }
    (z0, z1)
}

/// The vertical's profile corners at an inner panel point (bottom left, top left, bottom right, top right).
fn vertical_ends(sp: &Spine, t: f64) -> (Vec2, Vec2, Vec2, Vec2) {
    let (hv, chord) = (VERTICAL_W / 2.0, sp.section.ht - CHORD_H);
    let (tl, tr) = kinked_line(|x| sp.centre(x) + chord, t, hv, 1.0);
    let (bl, br) = kinked_line(|x| sp.centre(x) - chord, t, hv, -1.0);
    (
        Vec2::new(t - hv, bl),
        Vec2::new(t - hv, tl),
        Vec2::new(t + hv, br),
        Vec2::new(t + hv, tr),
    )
}

/// The plumb vertical at an inner panel point, chord to chord (`vertical_solids`).
#[must_use]
pub fn vertical_solids(sp: &Spine, t: f64, rules: &SpineRules) -> Vec<PartSolid> {
    let (bl, tl, br, tr) = vertical_ends(sp, t);
    let (lo, hi) = (bl.y.max(br.y), tl.y.min(tr.y));
    let (f, thick) = (sp.frame, 2.0 * web_half(sp, rules));
    let size = Vec3::new(VERTICAL_W, thick, hi - lo);
    let axis = Vec3::new(f.u.x, f.u.y, 0.0);
    let mut out = vec![box_solid(
        f.at(t, 0.0, (lo + hi) / 2.0),
        axis,
        Vec3::new(0.0, 0.0, 1.0),
        size,
    )];
    let (high, low) = if tl.y > tr.y { (tl, tr) } else { (tr, tl) };
    let (deep, shallow) = if bl.y < br.y { (bl, br) } else { (br, bl) };
    let tris: [Tri; 2] = [
        (Vec2::new(high.x, hi), high, low),
        (Vec2::new(deep.x, lo), deep, shallow),
    ];
    out.extend(
        tris.into_iter()
            .filter_map(|x| tri(sp, 0.0, thick, x, rules.coplanar_tol)),
    );
    out
}

/// Each panel point's node in order, the spine's ends included (`_nodes`).
#[must_use]
pub fn nodes(sp: &Spine) -> Vec<Node> {
    let chord = sp.section.ht - CHORD_H;
    let mut stations: Vec<f64> = sp.bays.first().map(|b| b.ta).into_iter().collect();
    stations.extend(sp.bays.iter().map(|b| b.tb));
    let last = stations.len().saturating_sub(1);
    stations
        .iter()
        .enumerate()
        .map(|(k, &t)| {
            let top = k % 2 == 1;
            if 0 < k && k < last {
                let (bl, tl, br, tr) = vertical_ends(sp, t);
                let edge = if top { tl.y.min(tr.y) } else { bl.y.max(br.y) };
                Node {
                    t,
                    hv: VERTICAL_W / 2.0,
                    top,
                    edge,
                }
            } else {
                let edge = sp.centre(t) + if top { chord } else { -chord };
                Node { t, hv: 0.0, top, edge }
            }
        })
        .collect()
}

fn pitch(a: Vec2, b: Vec2) -> f64 {
    (b.y - a.y).atan2(b.x - a.x)
}

/// The web's work points, one a node (`work_points`, rule A9): an error when `FIT_STEPS` passes don't settle them.
pub fn work_points(sp: &Spine, rules: &SpineRules) -> Result<Vec<Vec2>> {
    let ns = nodes(sp);
    let sign: Vec<f64> = ns.iter().map(|n| if n.top { -1.0 } else { 1.0 }).collect();
    let clear = DIAGONAL_D / 2.0 + rules.coplanar_set;
    let mut zs: Vec<f64> = ns.iter().zip(&sign).map(|(n, sg)| n.edge + sg * clear).collect();
    for _ in 0..FIT_STEPS {
        let pts: Vec<Vec2> = ns.iter().zip(&zs).map(|(n, &z)| Vec2::new(n.t, z)).collect();
        let cos: Vec<f64> = pts.windows(2).map(|w| pitch(w[0], w[1]).cos().abs()).collect();
        let steep: Vec<f64> = (0..ns.len())
            .map(|k| {
                let from = k.saturating_sub(1);
                let to = (k + 1).min(cos.len());
                cos.get(from..to)
                    .unwrap_or_default()
                    .iter()
                    .copied()
                    .fold(f64::INFINITY, f64::min)
            })
            .collect();
        let moved: Vec<f64> = ns
            .iter()
            .zip(&zs)
            .zip(sign.iter().zip(&steep))
            .map(|((n, &z), (sg, c))| {
                let x = n.edge + sg * clear / c;
                if n.top { z.min(x) } else { z.max(x) }
            })
            .collect();
        if moved.iter().zip(&zs).all(|(x, z)| (x - z).abs() <= EPS) {
            return Ok(ns.iter().zip(&zs).map(|(n, &z)| Vec2::new(n.t, z)).collect());
        }
        zs = moved;
    }
    Err(SpineError::WorkPoints(sp.tower))
}

/// Where a diagonal (centre line `p + s d`, half-depth `hw`) stops square on the plumb face at `t = face`
/// (`_diagonal_end`).
fn diagonal_end(p: Vec2, d: Vec2, face: f64, hw: f64) -> (f64, Tri) {
    let n = Vec2::new(-d.y, d.x);
    let [h0, h1] = [1.0_f64, -1.0].map(|k| ((face - p.x - k * hw * n.x) / d.x, k));
    let ((s_end, lead), (s_far, _)) = if h0 <= h1 { (h0, h1) } else { (h1, h0) };
    let at = |s: f64, k: f64| Vec2::new(p.x + s * d.x + k * hw * n.x, p.y + s * d.y + k * hw * n.y);
    (s_end, (at(s_end, -lead), at(s_end, lead), at(s_far, -lead)))
}

/// The bay's diagonal through its two work points, cut square on its ends' plumb faces with one wedge an end; `None`
/// when the bay is too short for it (the Python's WARN, `spine-web-short`'s fact).
#[must_use]
pub fn diagonal_solids(
    sp: &Spine,
    bay: &Bay,
    points: &[Vec2],
    ns: &[Node],
    rules: &SpineRules,
) -> Option<Vec<PartSolid>> {
    let i = usize::try_from(bay.index).ok()?;
    let h = i.checked_sub(1)?;
    let (a, b) = (*points.get(h)?, *points.get(i)?);
    let (fa, fb) = (a.x + ns.get(h)?.hv, b.x - ns.get(i)?.hv);
    let (th, run) = (pitch(a, b), dist(a, b));
    let d = Vec2::new(th.cos(), th.sin());
    let hw = DIAGONAL_D / 2.0;
    let (back, tri0) = diagonal_end(b, Vec2::new(-d.x, -d.y), fa, hw);
    let (ahead, tri1) = diagonal_end(a, d, fb, hw);
    let s0 = run - back;
    let length = ahead - s0;
    if length <= rules.coplanar_tol {
        return None;
    }
    let f = sp.frame;
    let mid = Vec2::new(a.x + d.x * (s0 + ahead) / 2.0, a.y + d.y * (s0 + ahead) / 2.0);
    let axis = Vec3::new(f.u.x * d.x, f.u.y * d.x, d.y);
    let up = Vec3::new(-f.u.x * d.y, -f.u.y * d.y, d.x);
    let thick = 2.0 * web_half(sp, rules);
    let mut out = vec![box_solid(
        f.at(mid.x, 0.0, mid.y),
        axis,
        up,
        Vec3::new(length, thick, DIAGONAL_D),
    )];
    out.extend(
        [tri0, tri1]
            .into_iter()
            .filter_map(|x| tri(sp, 0.0, thick, x, rules.coplanar_tol)),
    );
    Some(out)
}

/// The bolt caps at an inner panel point `t` (`bolt_points`): each its base on its face and its unit direction out
/// of the face; `bays` the bay before and the bay after.
#[must_use]
pub fn bolt_points(sp: &Spine, t: f64, bays: (&Bay, &Bay)) -> Vec<(Vec3, Vec3)> {
    let (f, s) = (sp.frame, sp.section);
    let c = sp.centre(t);
    let mut out = Vec::new();
    let spread = (BOLTS_PER_SIDE - 1) as f64;
    for side in [1.0, -1.0] {
        for k in 0..BOLTS_PER_SIDE {
            let q = if BOLTS_PER_SIDE > 1 {
                BOLT_SPREAD * (2.0 * k as f64 / spread - 1.0)
            } else {
                0.0
            };
            out.push((
                f.at(t, side * s.wh, c + q * s.ht),
                Vec3::new(side * f.p.x, side * f.p.y, 0.0),
            ));
        }
    }
    for (bay, sign) in [(bays.0, -1.0), (bays.1, 1.0)] {
        let tb = t + sign * SOFFIT_BOLT_AT * JOINT_W;
        let th = (sp.centre(bay.tb) - sp.centre(bay.ta)).atan2(bay.tb - bay.ta);
        let down = Vec3::new(f.u.x * th.sin(), f.u.y * th.sin(), -th.cos());
        out.push((f.at(tb, 0.0, sp.centre(tb) - s.ht), down));
    }
    out
}
