//! The plan outline R(theta) and the edge height Z(theta) by sector (`Shell.sector`, `_radius_in`, `_height_in`,
//! `_mouth_range`, `_mouth_ends`, `_arch`, `_chain_radius`, `_return_radius`), with the sectors found through the
//! bearing index.

use geom::Vec2;
use geom::pymath::dist;
use seoul_core::facts::shell::{ChainFan, ShellData, ShellEdge, ShellReturn};

use crate::error::{Result, ShellError};
use crate::fan;
use crate::index;
use crate::plane::ray_hit;
use crate::turn::{ccw_from, wrap};

/// Where a bearing lies on the outline (`sector(theta)`'s (kind, index, share)).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Sector {
    /// On a tower's edge.
    Tower {
        /// The tower (seat) index.
        tower: usize,
    },
    /// On a mouth, at a share of its bearing from its clockwise end.
    Mouth {
        /// The mouth (from tower `mouth` to the next).
        mouth: usize,
        /// The share.
        share: f64,
    },
    /// On a mouth's return, at a share from E.
    Return {
        /// The mouth.
        mouth: usize,
        /// The share.
        share: f64,
    },
}

/// Edge `i`.
pub(crate) fn edge(s: &ShellData, i: usize) -> Result<&ShellEdge> {
    s.edges.get(i).ok_or(ShellError::Index {
        what: "tower edge",
        index: i,
    })
}

/// Mouth k's return, if it has one.
pub(crate) fn find_return(s: &ShellData, k: usize) -> Option<&ShellReturn> {
    s.returns.iter().find(|r| r.mouth == k)
}

/// The next index round the seats.
pub(crate) fn next(s: &ShellData, k: usize) -> usize {
    (k + 1) % s.edges.len().max(1)
}

/// `_mouth_range(k)`: (start, width), mouth k's bearings from tower k's edge's end to the next edge's start ray (E's
/// ray where the mouth has a return).
pub fn mouth_range(s: &ShellData, k: usize) -> Result<(f64, f64)> {
    let e = edge(s, k)?;
    let start = e.a0 + e.span;
    let end = match find_return(s, k) {
        None => edge(s, next(s, k))?.a0,
        Some(r) => r.ray,
    };
    Ok((start, ccw_from(start, end)))
}

/// Arc `id` of the sector index (towers, then mouths, then returns) tested at theta by the Python's predicate.
fn sector_test(s: &ShellData, id: usize, theta: f64) -> Result<Option<Sector>> {
    let n = s.edges.len();
    if id < n {
        let e = &s.edges[id];
        return Ok((ccw_from(e.a0, theta) <= e.span).then_some(Sector::Tower { tower: id }));
    }
    if id < 2 * n {
        let k = id - n;
        let (start, width) = mouth_range(s, k)?;
        let off = ccw_from(start, theta);
        return Ok((off <= width).then(|| Sector::Mouth {
            mouth: k,
            share: off / width,
        }));
    }
    let r = s.returns.get(id - 2 * n).ok_or(ShellError::Index {
        what: "return",
        index: id - 2 * n,
    })?;
    let off = ccw_from(r.ray, theta);
    Ok((off <= r.width).then(|| Sector::Return {
        mouth: r.mouth,
        share: off / r.width,
    }))
}

/// `sector(theta)` through the bearing index.
pub fn sector(s: &ShellData, theta: f64) -> Result<Sector> {
    for id in index::candidates(&s.sector_index, theta) {
        if let Some(found) = sector_test(s, *id as usize, theta)? {
            return Ok(found);
        }
    }
    Err(ShellError::NoSector { theta })
}

/// `sector(theta)` by the Python's linear scan (towers, mouths, returns), which the index answers as.
pub fn sector_linear(s: &ShellData, theta: f64) -> Result<Sector> {
    for id in 0..2 * s.edges.len() + s.returns.len() {
        if let Some(found) = sector_test(s, id, theta)? {
            return Ok(found);
        }
    }
    Err(ShellError::NoSector { theta })
}

/// `_chain_radius(chain, theta)`: the nearest crossing of the ray at theta with the chain, trying the fan's
/// candidates when it is a tower edge's.
pub fn chain_radius(root: Vec2, chain: &[Vec2], fan: Option<&ChainFan>, theta: f64) -> Result<f64> {
    let d = Vec2::new(theta.cos(), theta.sin());
    let ids = match fan {
        Some(f) => fan::candidates(f, theta),
        None => (0..chain.len().saturating_sub(1)).collect(),
    };
    let mut best: Option<f64> = None;
    for j in ids {
        let (Some(a), Some(b)) = (chain.get(j), chain.get(j + 1)) else {
            continue;
        };
        if let Some((t, _)) = ray_hit(root, d, *a, *b)
            && t > 0.0
            && best.is_none_or(|b| t < b)
        {
            best = Some(t);
        }
    }
    best.ok_or(ShellError::RayMisses { theta })
}

/// `_mouth_ends(k)`: (rA, rB, zA, zB), rB = rA where the mouth has a return.
pub fn mouth_ends(s: &ShellData, k: usize) -> Result<(f64, f64, f64, f64)> {
    let nx = next(s, k);
    let e = edge(s, k)?;
    let last = *e.chain.last().ok_or(ShellError::NoSeats)?;
    let ra = dist(s.root, last);
    let rb = if find_return(s, k).is_some() {
        ra
    } else {
        dist(s.root, *edge(s, nx)?.chain.first().ok_or(ShellError::NoSeats)?)
    };
    let seat = |i: usize| s.seats.get(i).ok_or(ShellError::Index { what: "seat", index: i });
    Ok((ra, rb, seat(k)?.deck_z, seat(nx)?.deck_z))
}

/// `_return_radius(k, theta)`: the return chord's radius on the ray at theta.
fn return_radius(s: &ShellData, k: usize, theta: f64) -> Result<f64> {
    let r = find_return(s, k).ok_or(ShellError::NoReturn { mouth: k })?;
    let (d, run) = (Vec2::new(theta.cos(), theta.sin()), r.j - r.e);
    Ok((r.e - s.root).cross(run) / d.cross(run))
}

/// `_radius_in(sector, theta)`: R at bearing theta (wrapped) in its sector.
pub fn radius_in(s: &ShellData, sector: Sector, theta: f64) -> Result<f64> {
    match sector {
        Sector::Tower { tower } => chain_radius(s.root, &edge(s, tower)?.chain, s.fans.get(tower), theta),
        Sector::Return { mouth, .. } => return_radius(s, mouth, theta),
        Sector::Mouth { mouth, share } => {
            let (ra, rb, _, _) = mouth_ends(s, mouth)?;
            let mid = (ra + rb) / 2.0;
            Ok(ra + (rb - ra) * share + (s.params.mouth_r - mid) * (std::f64::consts::PI * share).sin())
        }
    }
}

/// `_arch(s)`: A(s), 0 at the springs and 1 at the crown.
fn arch(s: &ShellData, share: f64) -> f64 {
    let (p, e) = (s.params.arch_power, s.params.arch_ease);
    ((0.0_f64.max((std::f64::consts::PI * share).sin()) + e).powf(p) - e.powf(p)) / ((1.0 + e).powf(p) - e.powf(p))
}

/// `_height_in(sector)`: Z in a sector.
pub fn height_in(s: &ShellData, sector: Sector) -> Result<f64> {
    let seat = |i: usize| s.seats.get(i).ok_or(ShellError::Index { what: "seat", index: i });
    match sector {
        Sector::Tower { tower } => Ok(seat(tower)?.deck_z),
        Sector::Return { mouth, .. } => Ok(seat(next(s, mouth))?.deck_z),
        Sector::Mouth { mouth, share } => {
            let (_, _, za, zb) = mouth_ends(s, mouth)?;
            let mid = (za + zb) / 2.0;
            Ok(za + (zb - za) * share + (s.params.mouth_crown_z - mid) * arch(s, share))
        }
    }
}

/// `edge_radius(theta)`: R.
pub fn edge_radius(s: &ShellData, theta: f64) -> Result<f64> {
    let t = wrap(theta);
    radius_in(s, sector(s, t)?, t)
}

/// `edge_height(theta)`: Z.
pub fn edge_height(s: &ShellData, theta: f64) -> Result<f64> {
    height_in(s, sector(s, wrap(theta))?)
}

/// `bearing(p)`: a plan point's wrapped bearing about the root.
#[must_use]
pub fn bearing(s: &ShellData, p: Vec2) -> f64 {
    wrap((p.y - s.root.y).atan2(p.x - s.root.x))
}
