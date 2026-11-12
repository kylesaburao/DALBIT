//! The members' envelopes (`seoul_roof_envelopes`' member half): each member's line sampled into stations (a plan
//! point with its underside and top), the stations cut into runs ([`runs`]), each run boxed ([`run_box`]) and the box
//! cut along its length against the shoes' keep-outs (decision A10: `geom::cut_linear`, never halving): a box no shoe
//! cuts stands whole, and of a cut one the pieces shorter than `SHELL_TILE_MIN` are left out, as the Python leaves out
//! what is still in a shoe at that length.

use geom::cut::cut_linear;
use geom::pymath::{degrees, dist, radians};
use geom::solid::Block;
use geom::{Frame, Solid, Vec2, Vec3};
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;
use seoul_roofshell::plane::unit2;

use crate::error::RoofError;

/// A station along a member's line: plan x, y, its underside and its top (`Station`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Station {
    /// Plan x.
    pub x: f64,
    /// Plan y.
    pub y: f64,
    /// The underside.
    pub z0: f64,
    /// The top.
    pub z1: f64,
}

impl Station {
    fn plan(&self) -> Vec2 {
        Vec2::new(self.x, self.y)
    }
}

/// An upright box: centre, size (along yaw, across, up), plan yaw in degrees (`Box`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct UprightBox {
    /// The centre.
    pub c: Vec3,
    /// The size.
    pub s: Vec3,
    /// The yaw, degrees.
    pub yaw: f64,
}

impl UprightBox {
    /// The box as a solid (local `u` along the yaw, `w` up). An error for a size that isn't positive.
    pub fn block(&self) -> Result<Block, RoofError> {
        let t = radians(self.yaw);
        let frame = Frame::from_axes(self.c, Vec3::new(t.cos(), t.sin(), 0.0), Vec3::new(0.0, 0.0, 1.0))?;
        Ok(Block::new(frame, self.s)?)
    }
}

/// `seoul_roof_pieces.box_around(points, yaw, pad)`: the box turned `yaw` holding every point, grown by `pad` each
/// side (x along the yaw).
#[must_use]
pub fn box_around(points: &[Vec3], yaw: f64, pad: Vec3) -> UprightBox {
    let t = radians(yaw);
    let (c, s) = (t.cos(), t.sin());
    let span = |f: &dyn Fn(&Vec3) -> f64| {
        points
            .iter()
            .map(f)
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), v| (lo.min(v), hi.max(v)))
    };
    let (u0, u1) = span(&|p| p.x * c + p.y * s);
    let (v0, v1) = span(&|p| -p.x * s + p.y * c);
    let (z0, z1) = span(&|p| p.z);
    let (u0, u1, v0, v1) = (u0 - pad.x, u1 + pad.x, v0 - pad.y, v1 + pad.y);
    let (z0, z1) = (z0 - pad.z, z1 + pad.z);
    let (um, vm) = ((u0 + u1) / 2.0, (v0 + v1) / 2.0);
    UprightBox {
        c: Vec3::new(um * c - vm * s, um * s + vm * c, (z0 + z1) / 2.0),
        s: Vec3::new(u1 - u0, v1 - v0, z1 - z0),
        yaw,
    }
}

/// `_densify(points, step)`: the polyline with a point at least every `step` of plan length.
#[must_use]
pub fn densify(points: &[Vec3], step: f64) -> Vec<Vec3> {
    let Some(&first) = points.first() else {
        return Vec::new();
    };
    let mut out = vec![first];
    for w in points.windows(2) {
        let (a, b) = (w[0], w[1]);
        let n = (dist(plan(a), plan(b)) / step).ceil().max(1.0);
        let mut j = 1.0;
        while j <= n {
            out.push(Vec3::new(
                a.x + (b.x - a.x) * j / n,
                a.y + (b.y - a.y) * j / n,
                a.z + (b.z - a.z) * j / n,
            ));
            j += 1.0;
        }
    }
    out
}

/// A point's plan part.
fn plan(p: Vec3) -> Vec2 {
    Vec2::new(p.x, p.y)
}

/// A plan point with no height (`_densify`'s 2D points).
fn flat(p: Vec2) -> Vec3 {
    Vec3::new(p.x, p.y, 0.0)
}

/// `_runs(stations, near)`: the stations cut into runs no longer than `ENVELOPE_SEG`, each sharing its ends with its
/// neighbours; a run starting within `near` (plan) of the first station also closes before its centre rises more than
/// `RUN_RISE`.
#[must_use]
pub fn runs(stations: &[Station], near: f64) -> Vec<Vec<Station>> {
    let Some(&o) = stations.first() else {
        return Vec::new();
    };
    let (mut out, mut run, mut length) = (Vec::new(), vec![o], 0.0);
    for w in stations.windows(2) {
        let (a, b) = (w[0], w[1]);
        let step = dist(a.plan(), b.plan());
        let mid = run.iter().chain([&b]).map(|s| (s.z0 + s.z1) / 2.0);
        let (lo, hi) = mid.fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), v| (lo.min(v), hi.max(v)));
        let steep = dist(run[0].plan(), o.plan()) < near && hi - lo > RoofDims::RUN_RISE;
        if (length + step > RoofDims::ENVELOPE_SEG || steep) && run.len() > 1 {
            out.push(std::mem::replace(&mut run, vec![a]));
            length = 0.0;
        }
        run.push(b);
        length += step;
    }
    out.push(run);
    out
}

/// `_run_box(run, w)`: the run's box along its chord, `w` wide, from its undersides to its tops.
#[must_use]
pub fn run_box(run: &[Station], w: f64) -> UprightBox {
    let (first, last) = (run[0], run[run.len() - 1]);
    let yaw = degrees((last.y - first.y).atan2(last.x - first.x));
    let pts: Vec<Vec3> = run
        .iter()
        .flat_map(|s| [Vec3::new(s.x, s.y, s.z0), Vec3::new(s.x, s.y, s.z1)])
        .collect();
    box_around(&pts, yaw, Vec3::new(0.0, w / 2.0, 0.0))
}

/// The run's box cut against the shoes (module doc): the whole box when no shoe cuts it, however short, else its
/// pieces at least `SHELL_TILE_MIN` long, in order along it.
pub fn clear_boxes(run: &[Station], w: f64, shoes: &[Solid]) -> Result<Vec<UprightBox>, RoofError> {
    let whole = run_box(run, w);
    let cut = cut_linear(&whole.block()?, shoes, 0.0, 0.0)?;
    if cut.removed.is_empty() {
        return Ok(vec![whole]);
    }
    Ok(cut
        .kept
        .iter()
        .filter(|p| p.to - p.from >= RoofDims::SHELL_TILE_MIN)
        .map(|p| UprightBox {
            c: p.block.frame().position,
            s: p.block.size(),
            yaw: whole.yaw,
        })
        .collect())
}

/// `_on_shell(shell, line, depth)`: each plan point from S less `depth` to the skin's top.
pub fn on_shell(shell: &ShellData, line: &[Vec2], depth: f64) -> Result<Vec<Station>, RoofError> {
    line.iter()
        .map(|p| {
            let z = shell.height(*p)?;
            Ok(Station {
                x: p.x,
                y: p.y,
                z0: z - depth,
                z1: z + RoofDims::skin_up(),
            })
        })
        .collect()
}

/// `_spine_stations(shell, sp)`: the spine's centre line from its spring, every `RUN_STEP` within `zone` of the spring
/// and every half `ENVELOPE_SEG` beyond, each from its underside to its top or the skin's top over S (inside the
/// outline), whichever is higher.
pub fn spine_stations(shell: &ShellData, points: &[Vec3], h: f64, zone: f64) -> Result<Vec<Station>, RoofError> {
    let Some(&o) = points.first() else {
        return Ok(Vec::new());
    };
    let near: Vec<Vec3> = std::iter::once(o)
        .chain(points[1..].iter().copied().filter(|p| dist(plan(*p), plan(o)) <= zone))
        .collect();
    let far: Vec<Vec3> = points[1..]
        .iter()
        .copied()
        .filter(|p| dist(plan(*p), plan(o)) > zone)
        .collect();
    let mut pts = densify(&near, RoofDims::RUN_STEP);
    if let (false, Some(&last)) = (far.is_empty(), pts.last()) {
        let tail: Vec<Vec3> = std::iter::once(last).chain(far).collect();
        pts.extend(densify(&tail, RoofDims::ENVELOPE_SEG / 2.0).into_iter().skip(1));
    }
    let mut out = Vec::with_capacity(pts.len());
    for p in pts {
        let mut top = p.z + h / 2.0;
        if shell.inside(plan(p))? {
            top = top.max(shell.height(plan(p))? + RoofDims::skin_up());
        }
        out.push(Station {
            x: p.x,
            y: p.y,
            z0: p.z - h / 2.0,
            z1: top,
        });
    }
    Ok(out)
}

/// `_inset(shell, pts, d)`: the polyline moved `d` toward the root, square to it at each point.
pub fn inset(shell: &ShellData, pts: &[Vec2], d: f64) -> Result<Vec<Vec2>, RoofError> {
    let last = pts.len().saturating_sub(1);
    let mut out = Vec::with_capacity(pts.len());
    for (k, p) in pts.iter().enumerate() {
        let (a, b) = (pts[k.saturating_sub(1)], pts[(k + 1).min(last)]);
        let t = unit2(b - a, "an inset line's direction")?;
        let mut n = Vec2::new(-t.y, t.x);
        if n.x * (shell.root.x - p.x) + n.y * (shell.root.y - p.y) < 0.0 {
            n = Vec2::new(-n.x, -n.y);
        }
        out.push(Vec2::new(p.x + d * n.x, p.y + d * n.y));
    }
    Ok(out)
}

/// [`densify`] on plan points.
#[must_use]
pub fn densify_plan(points: &[Vec2], step: f64) -> Vec<Vec2> {
    let flat: Vec<Vec3> = points.iter().copied().map(flat).collect();
    densify(&flat, step).into_iter().map(plan).collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn station(x: f64) -> Station {
        Station {
            x,
            y: 0.0,
            z0: 0.0,
            z1: 2.0,
        }
    }

    fn shoe() -> Solid {
        let b = UprightBox {
            c: Vec3::new(10.0, 0.0, 1.0),
            s: Vec3::new(2.0, 4.0, 4.0),
            yaw: 0.0,
        };
        Solid::Block(b.block().unwrap())
    }

    #[test]
    fn a_run_through_a_shoe_keeps_the_pieces_either_side() {
        let run: Vec<Station> = [0.0, 10.0, 20.0].map(station).to_vec();
        let pieces = clear_boxes(&run, 1.0, &[shoe()]).unwrap();
        assert_eq!(pieces.len(), 2);
        let ends: Vec<(f64, f64)> = pieces
            .iter()
            .map(|b| (b.c.x - b.s.x / 2.0, b.c.x + b.s.x / 2.0))
            .collect();
        assert!(
            (ends[0].0 - 0.0).abs() < 1e-9 && (ends[0].1 - 9.0).abs() < 1e-9,
            "{ends:?}"
        );
        assert!(
            (ends[1].0 - 11.0).abs() < 1e-9 && (ends[1].1 - 20.0).abs() < 1e-9,
            "{ends:?}"
        );
    }

    #[test]
    fn an_uncut_run_stands_whole_however_short_and_a_cut_sliver_goes() {
        let short: Vec<Station> = [0.0, 0.5].map(station).to_vec();
        assert_eq!(clear_boxes(&short, 1.0, &[shoe()]).unwrap().len(), 1);
        let sliver: Vec<Station> = [8.5, 10.0].map(station).to_vec();
        assert!(clear_boxes(&sliver, 1.0, &[shoe()]).unwrap().is_empty());
    }
}
