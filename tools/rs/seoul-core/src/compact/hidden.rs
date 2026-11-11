//! The compaction's rows and its hidden-row step (`seoul_rows_compact` step 3): [`CRow`] (a part as written, its
//! corners, box and frame), the container grid, `_inside` and `_hides`.

use std::collections::BTreeMap;

use geom::Vec3;

use crate::compact::EPS;
use crate::rows::geometry::{AXIS_CORNER, AXIS_SIZE, corners};
use crate::rows::names::FLAG_DECOR;
use crate::rows::{Part, Shape};
use crate::tolerance::HIDDEN_TOL;

/// A row's corners on one container face that put a face of the row on it (`FACE_CORNERS`).
pub const FACE_CORNERS: usize = 3;
/// The most grid cells a container's box may cover at the level it is filed under (`GRID_CELLS`).
pub const GRID_CELLS: i64 = 27;
/// The finest grid level's cell, studs (`GRID_BASE`).
pub const GRID_BASE: f64 = 4.0;
/// Each level after is this many times coarser (`GRID_STEP`).
pub const GRID_STEP: f64 = 8.0;
/// The grid's levels (`GRID_LEVELS`).
pub const GRID_LEVELS: usize = 6;

/// The geometry key of a row (`near_key`): shape, centre, size, angles and finish as written.
pub type NearKey = (Shape, [i64; 3], [i64; 3], [i64; 3], String);

/// One part as the compaction reads it (`_Row`).
#[derive(Clone, Debug)]
pub struct CRow {
    /// Its 1-based index.
    pub index: usize,
    /// The part.
    pub part: Part,
    /// Its component (the Meta row's), "" without one.
    pub component: String,
    /// Its geometry key.
    pub near_key: NearKey,
    /// The corners (none for a degenerate row).
    pub corners: Vec<Vec3>,
    /// sx * sy * sz.
    pub volume: f64,
    /// Its box's low corner.
    pub lo: [f64; 3],
    /// Its box's high corner.
    pub hi: [f64; 3],
}

/// A box row's frame: centre, unit axes and half sizes, from its own corners (`_frame`).
pub type BoxFrame = ([f64; 3], [[f64; 3]; 3], [f64; 3]);

impl CRow {
    /// The row (its corners placed unless it is degenerate).
    #[must_use]
    pub fn new(index: usize, part: Part, component: String) -> Self {
        let near_key = (
            part.shape,
            part.centre.map(|m| m.0),
            part.size.map(|m| m.0),
            part.angles.map(|m| m.0),
            part.finish.as_str().to_owned(),
        );
        let s = part.size_f64();
        let mut row = Self {
            index,
            volume: s[0] * s[1] * s[2],
            part,
            component,
            near_key,
            corners: Vec::new(),
            lo: [0.0; 3],
            hi: [0.0; 3],
        };
        if !row.degenerate() {
            row.corners = corners(&row.part);
            for a in 0..3 {
                let v = row.corners.iter().map(|p| p.to_array()[a]);
                row.lo[a] = v.clone().fold(f64::INFINITY, f64::min);
                row.hi[a] = v.fold(f64::NEG_INFINITY, f64::max);
            }
        }
        row
    }

    /// A size that isn't positive.
    #[must_use]
    pub fn degenerate(&self) -> bool {
        self.part.size.iter().any(|m| m.0 <= 0)
    }

    /// A size within HIDDEN_TOL: never hidden (`thin`).
    #[must_use]
    pub fn thin(&self) -> bool {
        self.part.size_f64().iter().fold(f64::INFINITY, |a, b| a.min(*b)) <= HIDDEN_TOL + EPS
    }

    /// A box row's frame (`_frame`).
    #[must_use]
    pub fn frame(&self) -> BoxFrame {
        let c = &self.corners;
        #[allow(clippy::cast_precision_loss)]
        let n = c.len() as f64;
        let mut centre = [0.0; 3];
        for (a, slot) in centre.iter_mut().enumerate() {
            *slot = c.iter().map(|p| p.to_array()[a]).sum::<f64>() / n;
        }
        let size = self.part.size_f64();
        let mut axes = [[0.0; 3]; 3];
        let mut halves = [0.0; 3];
        for a in 0..3 {
            let d = (c[AXIS_CORNER[a]] - c[0]).to_array();
            let s = size[AXIS_SIZE[a]];
            axes[a] = [d[0] / s, d[1] / s, d[2] / s];
            halves[a] = s / 2.0;
        }
        (centre, axes, halves)
    }
}

/// `a . b`.
pub fn dot(a: [f64; 3], b: [f64; 3]) -> f64 {
    a[0] * b[0] + a[1] * b[1] + a[2] * b[2]
}

/// None when a corner of `row` lies outside the frame's box beyond HIDDEN_TOL; else whether a face of `row` lies on
/// the box's surface (`_inside`).
#[must_use]
pub fn inside(row: &CRow, frame: &BoxFrame) -> Option<bool> {
    let (centre, axes, halves) = frame;
    let mut on: BTreeMap<(usize, bool), usize> = BTreeMap::new();
    let tol = HIDDEN_TOL + EPS;
    for p in &row.corners {
        let p = p.to_array();
        let d = [p[0] - centre[0], p[1] - centre[1], p[2] - centre[2]];
        for a in 0..3 {
            let u = dot(d, axes[a]);
            if u.abs() > halves[a] + tol {
                return None;
            }
            if (u - halves[a]).abs() <= tol {
                *on.entry((a, true)).or_default() += 1;
            } else if (u + halves[a]).abs() <= tol {
                *on.entry((a, false)).or_default() += 1;
            }
        }
    }
    Some(on.values().any(|n| *n >= FACE_CORNERS))
}

/// Whether container `boxed` hides `row` (`_hides`).
#[must_use]
pub fn hides(boxed: &CRow, frame: &BoxFrame, row: &CRow) -> bool {
    if boxed.index == row.index || bigger_or_equal(row, boxed) {
        return false;
    }
    if boxed.near_key == row.near_key {
        return false;
    }
    if boxed.part.flags.has(FLAG_DECOR) && !row.part.flags.has(FLAG_DECOR) {
        return false;
    }
    let tol = HIDDEN_TOL + EPS;
    if (0..3).any(|a| row.lo[a] < boxed.lo[a] - tol || row.hi[a] > boxed.hi[a] + tol) {
        return false;
    }
    match inside(row, frame) {
        None => false,
        Some(flush) => !(flush && row.part.finish != boxed.part.finish),
    }
}

/// `(box.volume, -box.index) <= (row.volume, -row.index)`: the box isn't the larger (by volume, then the earlier).
fn bigger_or_equal(row: &CRow, boxed: &CRow) -> bool {
    match boxed.volume.partial_cmp(&row.volume) {
        Some(std::cmp::Ordering::Less) => true,
        Some(std::cmp::Ordering::Greater) => false,
        _ => boxed.index >= row.index,
    }
}

/// Container boxes filed by cells, each at the finest level where it covers at most GRID_CELLS cells (`_Grid`).
#[derive(Default)]
pub struct Grid {
    cells: BTreeMap<(usize, i64, i64, i64), Vec<usize>>,
}

/// Level `k`'s cell size.
fn cell_size(k: usize) -> f64 {
    let mut s = GRID_BASE;
    for _ in 0..k {
        s *= GRID_STEP;
    }
    s
}

/// The cell of `v` at cell size `size`.
fn cell(v: f64, size: f64) -> i64 {
    // Plan coordinates are a few thousand studs, so the cell fits easily.
    #[allow(clippy::cast_possible_truncation)]
    let c = (v / size).floor() as i64;
    c
}

impl Grid {
    /// Files a container (its position in the row list).
    pub fn add(&mut self, at: usize, row: &CRow) {
        for level in 0..GRID_LEVELS {
            let size = cell_size(level);
            let lo = row.lo.map(|v| cell(v, size));
            let hi = row.hi.map(|v| cell(v, size));
            let count = (hi[0] - lo[0] + 1) * (hi[1] - lo[1] + 1) * (hi[2] - lo[2] + 1);
            if count <= GRID_CELLS || level == GRID_LEVELS - 1 {
                for x in lo[0]..=hi[0] {
                    for y in lo[1]..=hi[1] {
                        for z in lo[2]..=hi[2] {
                            self.cells.entry((level, x, y, z)).or_default().push(at);
                        }
                    }
                }
                return;
            }
        }
    }

    /// The containers filed at a point's cell on every level.
    #[must_use]
    pub fn near(&self, point: [f64; 3]) -> Vec<usize> {
        let mut out = Vec::new();
        for level in 0..GRID_LEVELS {
            let size = cell_size(level);
            let key = (level, cell(point[0], size), cell(point[1], size), cell(point[2], size));
            if let Some(v) = self.cells.get(&key) {
                out.extend(v);
            }
        }
        out
    }
}
