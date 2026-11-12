//! The park walk test's grid on SKY GATE's ledge: solids by their footprint and heights, and the grid of floor heights,
//! walks and blocked points they make.

use geom::frame::{RowAngles, row_rotation};
use seoul_facades::game::GameRow;
use seoul_facades::game::park::ParkBox;

/// The grid's step (the plan's section 14: a path has no gap over 0.5).
pub const G: f64 = 0.5;

/// One solid in the study's frame: its plan footprint (x, z), as a box or a polygon, and its heights.
pub enum Foot {
    Rect([f64; 2], [f64; 2]),
    Poly(Vec<[f64; 2]>),
}

pub struct Solid {
    pub foot: Foot,
    pub y: [f64; 2],
}

impl Solid {
    pub fn bounds(&self) -> ([f64; 2], [f64; 2]) {
        match &self.foot {
            Foot::Rect(lo, hi) => (*lo, *hi),
            Foot::Poly(p) => {
                let f = |k: usize, m: fn(f64, f64) -> f64, s: f64| p.iter().map(|q| q[k]).fold(s, m);
                (
                    [f(0, f64::min, f64::INFINITY), f(1, f64::min, f64::INFINITY)],
                    [f(0, f64::max, f64::NEG_INFINITY), f(1, f64::max, f64::NEG_INFINITY)],
                )
            }
        }
    }

    pub fn covers(&self, x: f64, z: f64) -> bool {
        match &self.foot {
            Foot::Rect(lo, hi) => x >= lo[0] && x <= hi[0] && z >= lo[1] && z <= hi[1],
            Foot::Poly(p) => {
                let mut inside = false;
                for i in 0..p.len() {
                    let (a, b) = (p[i], p[(i + 1) % p.len()]);
                    if (a[1] > z) != (b[1] > z) && x < a[0] + (z - a[1]) / (b[1] - a[1]) * (b[0] - a[0]) {
                        inside = !inside;
                    }
                }
                inside
            }
        }
    }
}

pub fn of_box(b: &ParkBox) -> Solid {
    Solid {
        foot: Foot::Rect([b.lo[0], b.lo[2]], [b.hi[0], b.hi[2]]),
        y: [b.lo[1], b.top()],
    }
}

/// A row's solid under [`unturned`]: plan (x, y, z) is study (x, -z, y).
pub fn of_row(row: &GameRow) -> Solid {
    let [yaw, pitch, roll] = row.part.angles;
    let r = row_rotation(RowAngles { yaw, pitch, roll });
    let s = row.part.size;
    let axes = [r.column(0) * s.x, r.column(1) * s.y, r.column(2) * s.z];
    let half = |k: usize| axes.iter().map(|a| [a.x, a.y, a.z][k].abs()).sum::<f64>() / 2.0;
    let c = row.part.centre;
    Solid {
        foot: Foot::Rect([c.x - half(0), -c.y - half(1)], [c.x + half(0), -c.y + half(1)]),
        y: [c.z - half(2), c.z + half(2)],
    }
}

/// The ledge's grid: each point's floor height and whether it is a walk, and whether a piece blocks it.
pub struct Grid {
    pub x0: f64,
    pub z0: f64,
    pub nx: usize,
    pub nz: usize,
    pub level: Vec<Option<f64>>,
    pub walk: Vec<bool>,
    pub blocked: Vec<bool>,
}

impl Grid {
    pub fn at(&self, i: usize, j: usize) -> [f64; 2] {
        [self.x0 + i as f64 * G, self.z0 + j as f64 * G]
    }

    pub fn index(&self, p: [f64; 2]) -> Option<usize> {
        let (i, j) = (((p[0] - self.x0) / G).round(), ((p[1] - self.z0) / G).round());
        (i >= 0.0 && j >= 0.0 && (i as usize) < self.nx && (j as usize) < self.nz)
            .then(|| j as usize * self.nx + i as usize)
    }

    /// Every grid point inside `s`'s footprint.
    pub fn points(&self, s: &Solid) -> Vec<usize> {
        let mut out = Vec::new();
        let (lo, hi) = s.bounds();
        let i0 = ((lo[0] - self.x0) / G).ceil().max(0.0) as usize;
        let j0 = ((lo[1] - self.z0) / G).ceil().max(0.0) as usize;
        let i1 = (((hi[0] - self.x0) / G).floor() as usize).min(self.nx - 1);
        let j1 = (((hi[1] - self.z0) / G).floor() as usize).min(self.nz - 1);
        for j in j0..=j1 {
            for i in i0..=i1 {
                let [x, z] = self.at(i, j);
                if s.covers(x, z) {
                    out.push(j * self.nx + i);
                }
            }
        }
        out
    }

    pub fn neighbours(&self, k: usize) -> impl Iterator<Item = Option<usize>> + '_ {
        let (i, j) = (k % self.nx, k / self.nx);
        [(1, 0), (-1, 0), (0, 1), (0, -1)]
            .into_iter()
            .map(move |(di, dj): (i64, i64)| {
                let (a, b) = (i as i64 + di, j as i64 + dj);
                (a >= 0 && b >= 0 && (a as usize) < self.nx && (b as usize) < self.nz)
                    .then(|| b as usize * self.nx + a as usize)
            })
    }
}
