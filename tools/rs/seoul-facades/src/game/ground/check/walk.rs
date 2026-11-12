//! The walk check (README section 4's flood, in two and a half dimensions): a grid of points [`STEP`] apart over the
//! walk's floors, each point standing on a floor top; a walker moves to a neighbouring point whose floor is within a
//! riser ([`RISER`]) of its own, kept half the walk's width clear of every obstacle between a riser and the headroom
//! ([`HEAD`]) over its floor. The floors are the rows' horizontal tops, the study floors the ground level names, and the
//! street at 0 outside block 0's outline; the obstacles are the colliding rows and the study walls. A point the walker
//! reaches whose neighbour has no floor within a riser and isn't blocked is an unguarded edge over a drop.

use geom::{Vec2, Vec3};

use super::{corners, distance};
use crate::game::ground::{Ground, Walk};
use crate::lower::section::hull;

/// The grid's spacing (README section 4: "a 0.5-stud point grid").
pub const STEP: f64 = 0.5;
/// The highest step a walker takes (`Plan.STAIR_RISER`).
pub const RISER: f64 = 1.0;
/// The headroom a walker needs over its floor (`Plan.LIFT_DOOR_H`, the house's lowest door head).
pub const HEAD: f64 = 8.5;
/// Heights within this are one top.
const SAME: f64 = 1e-6;
/// Half: a middle.
const HALF: f64 = 2.0;

/// What a flood found: which of its ends it reached, the points it visited, and the unguarded edges it met.
#[derive(Clone, Debug, PartialEq)]
pub struct WalkResult {
    /// Each end reached, in the order given.
    pub reached: Vec<bool>,
    /// The points visited.
    pub visited: usize,
    /// Points at the edge of a drop the walker reached with nothing guarding them.
    pub unguarded: Vec<Vec3>,
}

/// An obstacle: its plan footprint (convex) and its height span.
struct Obstacle {
    /// The footprint.
    poly: Vec<Vec2>,
    /// The foot and head.
    z: [f64; 2],
}

/// The grid over the window.
struct Grid {
    /// The window's low corner.
    lo: Vec2,
    /// Points along x and y.
    n: [usize; 2],
    /// Each point's floor tops.
    tops: Vec<Vec<f64>>,
}

impl Grid {
    /// The point of index `i`.
    fn at(&self, i: usize) -> Vec2 {
        self.lo + Vec2::new((i % self.n[0]) as f64 * STEP, (i / self.n[0]) as f64 * STEP)
    }

    /// The index nearest `p`, if inside.
    fn index(&self, p: Vec2) -> Option<usize> {
        let (fx, fy) = ((p.x - self.lo.x) / STEP, (p.y - self.lo.y) / STEP);
        if fx < 0.0 || fy < 0.0 {
            return None;
        }
        let (x, y) = (fx.round() as usize, fy.round() as usize);
        (x < self.n[0] && y < self.n[1]).then_some(y * self.n[0] + x)
    }

    /// Adds the floor `poly` at `z` to every point in it.
    fn floor(&mut self, poly: &[Vec2], z: f64) {
        let (lo, hi) = extent(poly);
        let (Some(a), Some(b)) = (self.clamped(lo), self.clamped(hi)) else {
            return;
        };
        for y in a[1]..=b[1] {
            for x in a[0]..=b[0] {
                let i = y * self.n[0] + x;
                if distance(self.at(i), poly) <= SAME && !self.tops[i].iter().any(|t| (t - z).abs() <= SAME) {
                    self.tops[i].push(z);
                }
            }
        }
    }

    /// The grid cell of `p`, clamped into the window.
    fn clamped(&self, p: Vec2) -> Option<[usize; 2]> {
        let c = |v: f64, lo: f64, n: usize| ((v - lo) / STEP).round().clamp(0.0, (n - 1) as f64) as usize;
        (self.n[0] > 0 && self.n[1] > 0).then(|| [c(p.x, self.lo.x, self.n[0]), c(p.y, self.lo.y, self.n[1])])
    }
}

/// A polygon's plan bounds.
fn extent(poly: &[Vec2]) -> (Vec2, Vec2) {
    poly.iter().fold(
        (
            Vec2::new(f64::INFINITY, f64::INFINITY),
            Vec2::new(f64::NEG_INFINITY, f64::NEG_INFINITY),
        ),
        |(lo, hi), p| {
            (
                Vec2::new(lo.x.min(p.x), lo.y.min(p.y)),
                Vec2::new(hi.x.max(p.x), hi.y.max(p.y)),
            )
        },
    )
}

/// The floors (each top face's outline and height) and obstacles of the ground level.
fn pieces(g: &Ground) -> (Vec<(Vec<Vec2>, f64)>, Vec<Obstacle>) {
    let mut floors: Vec<(Vec<Vec2>, f64)> = g.floors.iter().map(|f| (f.poly.clone(), f.z)).collect();
    let mut obstacles = Vec::new();
    for row in g.out.rows.values().flatten().filter(|r| r.flags.collide) {
        let pts = corners(&row.part);
        let top = pts.iter().map(|p| p.z).fold(f64::NEG_INFINITY, f64::max);
        let foot = pts.iter().map(|p| p.z).fold(f64::INFINITY, f64::min);
        let face: Vec<Vec2> = pts.iter().filter(|p| top - p.z <= SAME).map(|p| p.plan()).collect();
        let face = hull(&face);
        if face.len() >= 3 {
            floors.push((face, top));
        }
        obstacles.push(Obstacle {
            poly: hull(&pts.iter().map(|p| p.plan()).collect::<Vec<_>>()),
            z: [foot, top],
        });
    }
    for w in &g.walls {
        obstacles.push(Obstacle {
            poly: w.at.to_vec(),
            z: w.z,
        });
    }
    (floors, obstacles)
}

/// The obstacles in buckets [`BUCKET`] square over the window, each in every bucket its footprint grown by the
/// walker's half width touches.
struct Buckets<'a> {
    /// The obstacles.
    all: &'a [Obstacle],
    /// The window's low corner.
    lo: Vec2,
    /// Buckets along x and y.
    n: [usize; 2],
    /// Each bucket's obstacles.
    of: Vec<Vec<usize>>,
    /// The walker's half width.
    r: f64,
}

/// A bucket's side.
const BUCKET: f64 = 8.0;

impl<'a> Buckets<'a> {
    /// The buckets of `all` over the window from `lo` to `hi`.
    fn new(all: &'a [Obstacle], lo: Vec2, hi: Vec2, r: f64) -> Self {
        let n = [
            ((hi.x - lo.x) / BUCKET) as usize + 1,
            ((hi.y - lo.y) / BUCKET) as usize + 1,
        ];
        let mut of = vec![Vec::new(); n[0] * n[1]];
        let cell = |v: f64, lo: f64, n: usize| ((v - lo) / BUCKET).floor().clamp(0.0, (n - 1) as f64) as usize;
        for (k, o) in all.iter().enumerate() {
            let (a, b) = extent(&o.poly);
            if b.x + r < lo.x || b.y + r < lo.y || a.x - r > hi.x || a.y - r > hi.y {
                continue;
            }
            for y in cell(a.y - r, lo.y, n[1])..=cell(b.y + r, lo.y, n[1]) {
                for x in cell(a.x - r, lo.x, n[0])..=cell(b.x + r, lo.x, n[0]) {
                    of[y * n[0] + x].push(k);
                }
            }
        }
        Self { all, lo, n, of, r }
    }

    /// Whether the walker at `p` on a floor at `h` meets an obstacle.
    fn blocked(&self, p: Vec2, h: f64) -> bool {
        let x = (((p.x - self.lo.x) / BUCKET).floor().max(0.0) as usize).min(self.n[0] - 1);
        let y = (((p.y - self.lo.y) / BUCKET).floor().max(0.0) as usize).min(self.n[1] - 1);
        self.of[y * self.n[0] + x].iter().any(|&k| {
            let o = &self.all[k];
            o.z[1] > h + RISER && o.z[0] < h + HEAD && distance(p, &o.poly) < self.r
        })
    }
}

/// Floods `w` over `g`'s floors.
pub fn walk(g: &Ground, w: &Walk) -> WalkResult {
    walks(g, w.from, w.width, &[w.to])
}

/// Floods from `from` at the clear `width` over `g`'s floors, to each of `ends` (one flood for walks that share their
/// start and width).
pub fn walks(g: &Ground, from: Vec3, width: f64, ends: &[Vec3]) -> WalkResult {
    let (floors, obstacles) = pieces(g);
    let r = width / HALF;
    let (mut lo, mut hi) = (from.plan(), from.plan());
    for e in ends {
        lo = Vec2::new(lo.x.min(e.x), lo.y.min(e.y));
        hi = Vec2::new(hi.x.max(e.x), hi.y.max(e.y));
    }
    let levels: Vec<f64> = std::iter::once(from.z).chain(ends.iter().map(|e| e.z)).collect();
    for (poly, z) in &floors {
        let near = levels.iter().any(|l| (z - l).abs() <= HEAD);
        if near {
            let (a, b) = extent(poly);
            lo = Vec2::new(lo.x.min(a.x), lo.y.min(a.y));
            hi = Vec2::new(hi.x.max(b.x), hi.y.max(b.y));
        }
    }
    // The window reaches a walker's width and a step past the floors, so the street round them is walkable.
    let pad = width + STEP;
    lo -= Vec2::new(pad, pad);
    hi += Vec2::new(pad, pad);
    let n = [((hi.x - lo.x) / STEP) as usize + 1, ((hi.y - lo.y) / STEP) as usize + 1];
    let mut grid = Grid {
        lo,
        n,
        tops: vec![Vec::new(); n[0] * n[1]],
    };
    for (poly, z) in &floors {
        grid.floor(poly, *z);
    }
    let buckets = Buckets::new(&obstacles, lo, hi, r);
    // The street: at 0 outside block 0's outline.
    for i in 0..grid.tops.len() {
        if !g.outline.is_empty() && distance(grid.at(i), &g.outline) > SAME && !grid.tops[i].contains(&0.0) {
            grid.tops[i].push(0.0);
        }
    }
    let mut seen: Vec<Vec<f64>> = vec![Vec::new(); grid.tops.len()];
    let mut queue = std::collections::VecDeque::new();
    let mut out = WalkResult {
        reached: vec![false; ends.len()],
        visited: 0,
        unguarded: Vec::new(),
    };
    let Some(start) = grid.index(from.plan()) else {
        return out;
    };
    for t in grid.tops[start].clone() {
        if (t - from.z).abs() <= RISER && !buckets.blocked(grid.at(start), t) {
            seen[start].push(t);
            queue.push_back((start, t));
        }
    }
    let goals: Vec<Option<usize>> = ends.iter().map(|e| grid.index(e.plan())).collect();
    while let Some((i, h)) = queue.pop_front() {
        out.visited += 1;
        for (k, e) in ends.iter().enumerate() {
            if goals[k] == Some(i) && (h - e.z).abs() <= RISER {
                out.reached[k] = true;
            }
        }
        let (x, y) = (i % n[0], i / n[0]);
        let mut next = Vec::new();
        if x > 0 {
            next.push(i - 1);
        }
        if x + 1 < n[0] {
            next.push(i + 1);
        }
        if y > 0 {
            next.push(i - n[0]);
        }
        if y + 1 < n[1] {
            next.push(i + n[0]);
        }
        for j in next {
            let p = grid.at(j);
            let steps: Vec<f64> = grid.tops[j]
                .iter()
                .copied()
                .filter(|t| (t - h).abs() <= RISER)
                .collect();
            if steps.is_empty() {
                let here = grid.at(i);
                let way = g
                    .ways
                    .iter()
                    .any(|w| distance(p, w) <= SAME || distance(here, w) <= SAME);
                if !way && !buckets.blocked(p, h) {
                    out.unguarded.push(p.at_z(h));
                }
                continue;
            }
            for t in steps {
                if seen[j].iter().any(|s| (s - t).abs() <= SAME) || buckets.blocked(p, t) {
                    continue;
                }
                seen[j].push(t);
                queue.push_back((j, t));
            }
        }
    }
    out
}
