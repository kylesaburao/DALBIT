//! The plan grid the walks, guards and junction checks sample on, and the walkable areas they read: the Sky Garden's
//! own (`studio/context/skygarden_plan.py`, whose garden moves to SKY GATE: b6's answer 8 to C1), ported over any
//! area's walks ([`Walk`]), standing surfaces ([`Surface`]) and obstacles.

use geom::Vec2;

use crate::keep::stadium::plan_depth;
use crate::keep::{KeepError, Result};

/// The grid's step, studs (`G`, `skygarden_plan.py:1056`; README section 4's 0.5-stud point grid).
pub const GRID: f64 = 0.5;
/// A level difference within this of a limit counts as at it (`skygarden_plan.py:1267`, `:1359`, `:1369`).
pub const LEVEL_SLACK: f64 = 1e-6;
/// A distance within this of a reach counts as at it (`skygarden_plan.py:1209`; and a point on an outline is in it).
pub const REACH_SLACK: f64 = 1e-9;
/// A stair's tread count rounds up past this (`stair_level`, `skygarden_plan.py:1073`).
pub const TREAD_SLACK: f64 = 1e-9;
/// A target is reached when the flood reaches a grid point this near it on each axis (`reached_in`'s `tol`,
/// `skygarden_plan.py:1219`).
pub const REACHED_TOL: f64 = 1.5;
/// The flood starts at the walk points within half the start's walk width and this of the start
/// (`skygarden_plan.py:1254`).
pub const START_REACH: f64 = 1.0;

/// A walk's level: flat, or a stair rising one riser per tread from its low side (`stair_level`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Level {
    /// One level.
    Flat(f64),
    /// A stair.
    Stair {
        /// The level below its first riser.
        base: f64,
        /// A point on its low side.
        low: Vec2,
        /// The unit plan direction it rises in.
        up: Vec2,
        /// Its riser count.
        risers: u32,
        /// Its tread.
        tread: f64,
    },
}

impl Level {
    /// The level at `p`, a riser being `riser` (`stair_level`: the base plus one riser per tread begun, at most the
    /// riser count).
    #[must_use]
    pub fn at(&self, p: Vec2, riser: f64) -> f64 {
        match *self {
            Self::Flat(z) => z,
            Self::Stair {
                base,
                low,
                up,
                risers,
                tread,
            } => {
                let d = (p.x - low.x) * up.x + (p.y - low.y) * up.y;
                base + f64::from(risers).min((d / tread + TREAD_SLACK).floor() + 1.0) * riser
            }
        }
    }
}

/// A walk: its plan outline (convex, counter-clockwise), level and least clear width.
#[derive(Clone, Debug, PartialEq)]
pub struct Walk {
    /// Its name.
    pub name: String,
    /// Its outline.
    pub outline: Vec<Vec2>,
    /// Its level.
    pub level: Level,
    /// Its least clear width (the clearance standard: `Plan.CLEAR_PRIMARY` for a primary route).
    pub width: f64,
}

/// A standing surface beside the walks (a bed, the street): its outline (convex, counter-clockwise) and level.
#[derive(Clone, Debug, PartialEq)]
pub struct Surface {
    /// Its outline.
    pub outline: Vec<Vec2>,
    /// Its level.
    pub level: f64,
}

/// A walkable area: its walks, the surfaces beside them, the obstacles standing on them (convex plan outlines), where
/// the flood starts and the targets it must reach.
#[derive(Clone, Debug, PartialEq, Default)]
pub struct Area {
    /// The walks, in order (a later walk's level wins where two meet).
    pub walks: Vec<Walk>,
    /// The surfaces.
    pub surfaces: Vec<Surface>,
    /// The obstacles.
    pub obstacles: Vec<Vec<Vec2>>,
    /// The flood's start (a lift's door, an entrance).
    pub start: Vec2,
    /// The targets, by name.
    pub targets: Vec<(String, Vec2)>,
}

/// Whether `p` lies in the convex counter-clockwise `poly` (on its outline counts).
#[must_use]
pub fn inside(poly: &[Vec2], p: Vec2) -> bool {
    poly.len() >= 3 && plan_depth(poly, p) >= -REACH_SLACK
}

/// A plan grid of [`GRID`] steps on multiples of the step, one step past a box each way.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Grid {
    /// The first point's x.
    pub x0: f64,
    /// Its y.
    pub y0: f64,
    /// Points along x.
    pub nx: usize,
    /// Points along y.
    pub ny: usize,
}

impl Grid {
    /// The grid over every point of `outlines`, one step past them each way. An error when there are none.
    pub fn over<'a>(outlines: impl IntoIterator<Item = &'a [Vec2]>) -> Result<Self> {
        let pts: Vec<Vec2> = outlines.into_iter().flatten().copied().collect();
        let Some(first) = pts.first() else {
            return Err(KeepError::Input {
                what: "a grid",
                reason: "no outline points".to_owned(),
            });
        };
        let (lo, hi) = pts.iter().fold((*first, *first), |(lo, hi), p| {
            (
                Vec2::new(lo.x.min(p.x), lo.y.min(p.y)),
                Vec2::new(hi.x.max(p.x), hi.y.max(p.y)),
            )
        });
        let x0 = (lo.x / GRID).floor() * GRID - GRID;
        let y0 = (lo.y / GRID).floor() * GRID - GRID;
        let count = |a: f64, b: f64| -> usize {
            // Non-negative and small: the box's span in steps.
            #[allow(clippy::cast_possible_truncation, clippy::cast_sign_loss)]
            let n = ((b - a) / GRID).ceil() as usize;
            n + 2
        };
        Ok(Self {
            x0,
            y0,
            nx: count(x0, hi.x),
            ny: count(y0, hi.y),
        })
    }

    /// The point count.
    #[must_use]
    pub fn len(&self) -> usize {
        self.nx * self.ny
    }

    /// Whether it has no points.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.len() == 0
    }

    /// Point `(i, j)`'s index.
    #[must_use]
    pub fn idx(&self, i: usize, j: usize) -> usize {
        j * self.nx + i
    }

    /// Point `(i, j)`.
    #[must_use]
    pub fn point(&self, i: usize, j: usize) -> Vec2 {
        Vec2::new(self.x0 + i as f64 * GRID, self.y0 + j as f64 * GRID)
    }

    /// The 4 neighbours of `(i, j)` on the grid.
    pub fn neighbours(&self, i: usize, j: usize) -> impl Iterator<Item = (usize, usize)> {
        let (nx, ny) = (self.nx, self.ny);
        [
            (i.checked_add(1), Some(j)),
            (i.checked_sub(1), Some(j)),
            (Some(i), j.checked_add(1)),
            (Some(i), j.checked_sub(1)),
        ]
        .into_iter()
        .filter_map(move |(a, b)| Some((a?, b?)))
        .filter(move |&(a, b)| a < nx && b < ny)
    }
}

/// Each point's squared distance, in grid steps, to the nearest `blocked` point (an exact Euclidean distance
/// transform, separable: columns, then rows); infinite when none is blocked.
#[must_use]
pub fn distance2(g: &Grid, blocked: &[bool]) -> Vec<f64> {
    let mut d: Vec<f64> = blocked.iter().map(|&b| if b { 0.0 } else { f64::INFINITY }).collect();
    for i in 0..g.nx {
        let col: Vec<f64> = (0..g.ny).map(|j| d[g.idx(i, j)]).collect();
        for (j, v) in lower_envelope(&col).into_iter().enumerate() {
            d[g.idx(i, j)] = v;
        }
    }
    for j in 0..g.ny {
        let row: Vec<f64> = (0..g.nx).map(|i| d[g.idx(i, j)]).collect();
        for (i, v) in lower_envelope(&row).into_iter().enumerate() {
            d[g.idx(i, j)] = v;
        }
    }
    d
}

/// The 1D squared distance transform of `f` (Felzenszwalb and Huttenlocher): `min over q of (p - q)^2 + f(q)`.
fn lower_envelope(f: &[f64]) -> Vec<f64> {
    let n = f.len();
    let sites: Vec<usize> = (0..n).filter(|&q| f[q].is_finite()).collect();
    if sites.is_empty() {
        return vec![f64::INFINITY; n];
    }
    let meet = |q: usize, r: usize| -> f64 {
        let (qf, rf) = (q as f64, r as f64);
        ((f[q] + qf * qf) - (f[r] + rf * rf)) / (2.0 * qf - 2.0 * rf)
    };
    let mut v: Vec<usize> = Vec::with_capacity(sites.len());
    let mut z: Vec<f64> = Vec::with_capacity(sites.len() + 1);
    for &q in &sites {
        while let (Some(&r), Some(&zr)) = (v.last(), z.last()) {
            if meet(q, r) <= zr {
                v.pop();
                z.pop();
            } else {
                break;
            }
        }
        z.push(v.last().map_or(f64::NEG_INFINITY, |&r| meet(q, r)));
        v.push(q);
    }
    let mut out = vec![0.0; n];
    let mut k = 0;
    for (p, o) in out.iter_mut().enumerate() {
        let pf = p as f64;
        while k + 1 < v.len() && z.get(k + 1).is_some_and(|&b| b < pf) {
            k += 1;
        }
        let q = v[k];
        let d = pf - q as f64;
        *o = d * d + f[q];
    }
    out
}
