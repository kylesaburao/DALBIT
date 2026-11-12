//! S's crease lines (design decision 4; b5's ruling 2): the boundaries between S's analytic pieces, found exactly from
//! the Shell's own breakpoints, never by a curvature threshold.
//!
//! S = centre_z + K(theta, r) r^p. Across a bearing theta0 S's slope can jump only where a piece of what the window
//! reads changes there: R(theta) and Z(theta) change their formula at the sector ends (a tower edge's two ends, E) and
//! R at each inner vertex of a tower edge chain (K's chord changes); the window's R changes at each bridge's two ends
//! and at the end of E's ease. A kink in the window's R reaches S through the outline window's half-width, which reads
//! it while the outline term `outline_slope min(outline_band, reach) / r` governs and reach (the window's R less r)
//! is under `outline_band`; a kink in R or Z itself reaches S through K(theta), blended in while the half-width is under
//! the blend (`BLEND_STEPS` grid steps). So each crease is the ray at its breakpoint from the outline inward to where
//! the last of those stops, each end solved by bisection to the last float (the predicates are monotone along the ray
//! while outline_slope exceeds smooth_max / 3, as the roof dims' 2 exceeds pi / 3). The K table's own grid steps are
//! not creases (its second integral is C1 in bearing). Its points are the outline point, the blend's end where it lies
//! inside, and the inner end; the bend at each is S's second difference across the ray over TANGENT_STEP
//! (`seoul_roof_window.corner_rise`'s idiom), per stud of arc.
//!
//! Not emitted: the curves where the window's half-width changes branch along a ray (reach reaching `outline_band`, the
//! radial term taking over, the blend's end), which run round the outline about `outline_band` in; a crease's inner
//! point and blend point lie on them.

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::shell::{BridgeKind, CreaseKind, CreaseLine, ShellData};

use crate::consts::SMOOTH_POWER;
use crate::consts::TANGENT_STEP;
use crate::error::Result;
use crate::outline::{Sector, bearing, edge_radius, radius_in, sector};
use crate::surface::{blend, height, window_in, window_radius};
use crate::turn::{ccw_from, wrap};

/// Every breakpoint bearing with the pieces it bounds, in the Shell's order.
fn breakpoints(s: &ShellData) -> Vec<(f64, CreaseKind)> {
    let mut out = Vec::new();
    for (i, e) in s.edges.iter().enumerate() {
        out.push((e.a0, CreaseKind::TowerStart { tower: i }));
        out.push((e.a0 + e.span, CreaseKind::TowerEnd { tower: i }));
        let inner = e.chain.len().saturating_sub(1);
        for (v, p) in e.chain.iter().enumerate().take(inner).skip(1) {
            out.push((bearing(s, *p), CreaseKind::ChainVertex { tower: i, vertex: v }));
        }
    }
    for r in &s.returns {
        out.push((r.ray, CreaseKind::ReturnE { mouth: r.mouth }));
        let e_bridged = s
            .bridges
            .iter()
            .any(|b| b.kind == BridgeKind::ReturnE { mouth: r.mouth });
        let eased = s.eases.iter().any(|e| e.mouth == r.mouth && e.jump > 0.0);
        if eased && !e_bridged {
            out.push((r.ray + r.width / 2.0, CreaseKind::EaseEnd { mouth: r.mouth }));
        }
    }
    for b in &s.bridges {
        out.push((b.start, CreaseKind::BridgeStart(b.kind)));
        out.push((b.start + b.width, CreaseKind::BridgeEnd(b.kind)));
    }
    out
}

/// Whether a kink of this kind lives in R or Z themselves (and so shows through K's blend near the outline).
fn in_k(kind: CreaseKind) -> bool {
    !matches!(
        kind,
        CreaseKind::BridgeStart(_) | CreaseKind::BridgeEnd(_) | CreaseKind::EaseEnd { .. }
    )
}

/// The lobe a bearing lies in: lobe k from spine k counter-clockwise to spine k + 1, so the spine the bearing lies
/// least far counter-clockwise of (the first on a tie).
fn lobe_of(s: &ShellData, theta: f64) -> usize {
    let mut best = (0, f64::INFINITY);
    for (k, seat) in s.seats.iter().enumerate() {
        let off = ccw_from(wrap(seat.truss.angle), theta);
        if off < best.1 {
            best = (k, off);
        }
    }
    best.0
}

/// The radius on [lo, hi] where `inner` turns true going inward (true at lo, false at hi), bisected until the
/// midpoint is one of the ends.
fn boundary(mut lo: f64, mut hi: f64, inner: &impl Fn(f64) -> Result<bool>) -> Result<f64> {
    loop {
        let mid = lo + (hi - lo) / 2.0;
        if mid <= lo || mid >= hi {
            return Ok(hi);
        }
        if inner(mid)? {
            lo = mid;
        } else {
            hi = mid;
        }
    }
}

/// One ray's crease: the outline point, the blend's end and the inner end, with the bend at each.
fn ray_crease(s: &ShellData, theta: f64, kind: CreaseKind) -> Result<CreaseLine> {
    let t = wrap(theta);
    let sec: Sector = sector(s, t)?;
    let radius = radius_in(s, sec, t)?;
    let r_out = edge_radius(s, t)?;
    let p = &s.params;
    let rw = |r: f64| window_radius(s, sec, t, radius, r);
    let smooth = |r: f64| {
        if r < s.r_in {
            p.smooth_max * (1.0 - r / s.r_in).powf(SMOOTH_POWER)
        } else {
            0.0
        }
    };
    // Past the window's reading of its R: no outline window, reach at or over the band, or the radial term governing
    // (`_window_in`: the outline term is read only while reach is positive).
    let past_window = |r: f64| -> Result<bool> {
        let reach = rw(r)? - r;
        if p.outline_band <= 0.0 || p.outline_slope <= 0.0 || reach >= p.outline_band {
            return Ok(true);
        }
        Ok(reach > 0.0 && p.outline_slope * p.outline_band.min(reach) / r < smooth(r))
    };
    let past_blend = |r: f64| -> Result<bool> { Ok(window_in(s, rw(r)?, r) >= blend(s)) };
    let r_window = boundary(0.0, r_out, &past_window)?;
    let r_blend = boundary(0.0, r_out, &past_blend)?;
    let inner = if in_k(kind) { r_window.min(r_blend) } else { r_window };
    let mut radii = vec![r_out];
    if r_blend < r_out && r_blend > inner {
        radii.push(r_blend);
    }
    if inner < r_out {
        radii.push(inner);
    }
    let at = |a: f64, r: f64| Vec2::new(s.root.x + r * a.cos(), s.root.y + r * a.sin());
    let mut polyline = Vec::new();
    let mut bend = Vec::new();
    for r in radii {
        let (h0, hp, hm) = (
            height(s, at(t, r))?,
            height(s, at(t + TANGENT_STEP, r))?,
            height(s, at(t - TANGENT_STEP, r))?,
        );
        polyline.push(at(t, r));
        bend.push((hp - 2.0 * h0 + hm) / (r * TANGENT_STEP));
    }
    Ok(CreaseLine {
        lobe: lobe_of(s, t),
        kind,
        bearing: t,
        polyline,
        bend,
    })
}

/// S's crease lines, sorted by bearing (ties in the Shell's order).
pub fn creases(s: &ShellData) -> Result<Vec<CreaseLine>> {
    let mut out = breakpoints(s)
        .into_iter()
        .map(|(a, kind)| ray_crease(s, a, kind))
        .collect::<Result<Vec<_>>>()?;
    out.sort_by(|a, b| a.bearing.total_cmp(&b.bearing));
    Ok(out)
}

/// A crease near a plan point: its index in `ShellData::creases` and the point's distance from its polyline.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct CreaseNear {
    /// The crease's index.
    pub index: usize,
    /// The plan distance from the point to the crease's polyline.
    pub distance: f64,
}

/// The Shell's creases by their distance from a plan point, nearest first (ties by index).
#[must_use]
pub fn creases_near(s: &ShellData, p: Vec2) -> Vec<CreaseNear> {
    let mut out: Vec<CreaseNear> = s
        .creases
        .iter()
        .enumerate()
        .map(|(index, c)| {
            let distance = match c.polyline.as_slice() {
                [only] => dist(p, *only),
                line => line
                    .windows(2)
                    .map(|w| poly::locate::point_segment_distance(p, w[0], w[1]))
                    .fold(f64::INFINITY, f64::min),
            };
            CreaseNear { index, distance }
        })
        .collect();
    out.sort_by(|a, b| a.distance.total_cmp(&b.distance).then(a.index.cmp(&b.index)));
    out
}
