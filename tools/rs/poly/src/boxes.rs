//! Axis-aligned plan boxes and their algebra, as `district_plan.py` and `skygarden_plan.py` cut their slabs, beds and
//! walks: intersection, overlap, growth, a box less boxes (disjoint pieces, or maximal ones), and the union of boxes as
//! disjoint boxes or as outline loops (by coordinate compression).

use std::collections::{BTreeMap, BTreeSet};

use geom::Vec2;

/// Boxes overlapping by at most this on either axis don't overlap (`overlaps`' default `eps` in `district_plan.py` and
/// `skygarden_plan.py`), and a maximal piece narrower than this is no piece (`subtract_max`'s literal).
pub const OVERLAP_EPS: f64 = 1e-6;
/// A cell centre this far inside a box's edge still counts as inside (`g_union_rects`' `contains` slack, negative, in
/// `district_plan.py`).
pub const CELL_INSIDE_EPS: f64 = 1e-9;

/// An axis-aligned box `(x0, y0)..(x1, y1)` (a rect of the district and sky garden plans).
#[derive(Clone, Copy, Debug, Default, PartialEq)]
pub struct Box2 {
    /// The low x.
    pub x0: f64,
    /// The low y.
    pub y0: f64,
    /// The high x.
    pub x1: f64,
    /// The high y.
    pub y1: f64,
}

impl Box2 {
    /// A box from its corners' coordinates.
    #[must_use]
    pub const fn new(x0: f64, y0: f64, x1: f64, y1: f64) -> Self {
        Self { x0, y0, x1, y1 }
    }

    /// The box holding the points (`poly_box` of `seoul_landscape_geom.py`, `plan_box` of `seoul_roof_geom.py`,
    /// `bbox` of `seoul_stadium_geom.py`); `None` for no points.
    #[must_use]
    pub fn from_points(points: &[Vec2]) -> Option<Self> {
        let first = points.first()?;
        Some(
            points
                .iter()
                .fold(Self::new(first.x, first.y, first.x, first.y), |b, p| {
                    Self::new(b.x0.min(p.x), b.y0.min(p.y), b.x1.max(p.x), b.y1.max(p.y))
                }),
        )
    }

    /// The area, 0 for an inverted box (`area` of `district_plan.py`).
    #[must_use]
    pub fn area(&self) -> f64 {
        (self.x1 - self.x0).max(0.0) * (self.y1 - self.y0).max(0.0)
    }

    /// The intersection, inverted when they are apart (`inter` of `district_plan.py`).
    #[must_use]
    pub fn inter(&self, o: &Self) -> Self {
        Self::new(
            self.x0.max(o.x0),
            self.y0.max(o.y0),
            self.x1.min(o.x1),
            self.y1.min(o.y1),
        )
    }

    /// Whether the boxes overlap by more than `eps` both ways (`overlaps` of `district_plan.py`; [`OVERLAP_EPS`] is
    /// its default).
    #[must_use]
    pub fn overlaps(&self, o: &Self, eps: f64) -> bool {
        let i = self.inter(o);
        i.x1 - i.x0 > eps && i.y1 - i.y0 > eps
    }

    /// Whether the boxes overlap or touch (`bbox_meet` of `seoul_stadium_geom.py`).
    #[must_use]
    pub fn meets(&self, o: &Self) -> bool {
        self.x0 <= o.x1 && o.x0 <= self.x1 && self.y0 <= o.y1 && o.y0 <= self.y1
    }

    /// The box grown by `d` each side (`grow` of `district_plan.py`, `grow_box` of `seoul_landscape_geom.py`).
    #[must_use]
    pub fn grow(&self, d: f64) -> Self {
        Self::new(self.x0 - d, self.y0 - d, self.x1 + d, self.y1 + d)
    }

    /// Whether `p` lies in the box grown by `eps` (`contains` of `district_plan.py`).
    #[must_use]
    pub fn contains(&self, p: Vec2, eps: f64) -> bool {
        self.x0 - eps <= p.x && p.x <= self.x1 + eps && self.y0 - eps <= p.y && p.y <= self.y1 + eps
    }

    /// The corners, counter-clockwise from `(x0, y0)` (`box_poly` of `seoul_landscape_geom.py`, `rect_poly` of
    /// `skygarden_plan.py`).
    #[must_use]
    pub fn corners(&self) -> [Vec2; 4] {
        [
            Vec2::new(self.x0, self.y0),
            Vec2::new(self.x1, self.y0),
            Vec2::new(self.x1, self.y1),
            Vec2::new(self.x0, self.y1),
        ]
    }
}

/// The box less the cuts, as disjoint boxes: per cut overlapping a piece by more than [`OVERLAP_EPS`], the piece's
/// strips below and above the cut, then left and right of it between them (`subtract` of `district_plan.py`;
/// `skygarden_plan.py`'s also leaves out pieces of area at most [`OVERLAP_EPS`], a `retain` on this).
#[must_use]
pub fn subtract(r: &Box2, cuts: &[Box2]) -> Vec<Box2> {
    let mut out = vec![*r];
    for c in cuts {
        let mut next = Vec::with_capacity(out.len() + 3);
        for p in &out {
            if !p.overlaps(c, OVERLAP_EPS) {
                next.push(*p);
                continue;
            }
            let i = p.inter(c);
            if p.y0 < i.y0 {
                next.push(Box2::new(p.x0, p.y0, p.x1, i.y0));
            }
            if i.y1 < p.y1 {
                next.push(Box2::new(p.x0, i.y1, p.x1, p.y1));
            }
            if p.x0 < i.x0 {
                next.push(Box2::new(p.x0, i.y0, i.x0, i.y1));
            }
            if i.x1 < p.x1 {
                next.push(Box2::new(i.x1, i.y0, p.x1, i.y1));
            }
        }
        out = next;
    }
    out
}

/// The box less the cuts as maximal boxes, which may overlap: a piece narrowed on one side by a cut keeps its full
/// width beside it, and a piece inside another (the earlier, on a tie) is left out (`subtract_max` of
/// `district_plan.py`).
#[must_use]
pub fn subtract_max(r: &Box2, cuts: &[Box2]) -> Vec<Box2> {
    let mut out = vec![*r];
    for c in cuts {
        let mut next = Vec::new();
        for p in &out {
            if !p.overlaps(c, OVERLAP_EPS) {
                next.push(*p);
                continue;
            }
            for q in [
                Box2::new(p.x0, p.y0, c.x0, p.y1),
                Box2::new(c.x1, p.y0, p.x1, p.y1),
                Box2::new(p.x0, p.y0, p.x1, c.y0),
                Box2::new(p.x0, c.y1, p.x1, p.y1),
            ] {
                if q.x1 - q.x0 > OVERLAP_EPS && q.y1 - q.y0 > OVERLAP_EPS {
                    next.push(q);
                }
            }
        }
        let inside = |i: usize, q: &Box2| {
            next.iter().enumerate().any(|(j, o)| {
                j != i && o.x0 <= q.x0 && o.y0 <= q.y0 && o.x1 >= q.x1 && o.y1 >= q.y1 && (o != q || j < i)
            })
        };
        out = next
            .iter()
            .enumerate()
            .filter(|(i, q)| !inside(*i, q))
            .map(|(_, q)| *q)
            .collect();
    }
    out
}

/// The compressed grid of boxes: the sorted distinct x and y edges, and the covered cells `(i, j)` (`g_union` of
/// `district_plan.py`).
#[must_use]
pub fn union_cells(rects: &[Box2]) -> (Vec<f64>, Vec<f64>, BTreeSet<(usize, usize)>) {
    let sorted = |f: &dyn Fn(&Box2) -> [f64; 2]| {
        let mut v: Vec<f64> = rects.iter().flat_map(f).collect();
        v.sort_by(f64::total_cmp);
        v.dedup();
        v
    };
    let xs = sorted(&|r| [r.x0, r.x1]);
    let ys = sorted(&|r| [r.y0, r.y1]);
    let mut cells = BTreeSet::new();
    for r in rects {
        let (i0, i1) = (xs.partition_point(|x| *x < r.x0), xs.partition_point(|x| *x < r.x1));
        let (j0, j1) = (ys.partition_point(|y| *y < r.y0), ys.partition_point(|y| *y < r.y1));
        for i in i0..i1 {
            for j in j0..j1 {
                cells.insert((i, j));
            }
        }
    }
    (xs, ys, cells)
}

/// Covered cells merged into disjoint boxes: runs along each row, then equal runs stacked upward
/// (`g_cells_to_rects` of `district_plan.py`).
#[must_use]
pub fn cells_to_rects(xs: &[f64], ys: &[f64], cells: &BTreeSet<(usize, usize)>) -> Vec<Box2> {
    let mut runs = BTreeSet::new();
    for j in 0..ys.len().saturating_sub(1) {
        let mut i = 0;
        while i + 1 < xs.len() {
            if cells.contains(&(i, j)) {
                let mut k = i;
                while cells.contains(&(k + 1, j)) {
                    k += 1;
                }
                runs.insert((j, i, k));
                i = k + 1;
            } else {
                i += 1;
            }
        }
    }
    let mut used = BTreeSet::new();
    let mut out = Vec::new();
    for &(j, i, k) in &runs {
        if used.contains(&(j, i, k)) {
            continue;
        }
        let mut j1 = j;
        while runs.contains(&(j1 + 1, i, k)) && !used.contains(&(j1 + 1, i, k)) {
            j1 += 1;
            used.insert((j1, i, k));
        }
        if let (Some(&x0), Some(&y0), Some(&x1), Some(&y1)) = (xs.get(i), ys.get(j), xs.get(k + 1), ys.get(j1 + 1)) {
            out.push(Box2::new(x0, y0, x1, y1));
        }
    }
    out
}

/// The union of the boxes less the cuts, as disjoint boxes: the cells of all of them whose centre lies in a box and in
/// no cut (each within [`CELL_INSIDE_EPS`] of the edge), merged (`g_union_rects` of `district_plan.py`).
#[must_use]
pub fn union_rects(rects: &[Box2], cuts: &[Box2]) -> Vec<Box2> {
    let all: Vec<Box2> = rects.iter().chain(cuts).copied().collect();
    let (xs, ys, cells) = union_cells(&all);
    let keep: BTreeSet<(usize, usize)> = cells
        .into_iter()
        .filter(|&(i, j)| {
            let (Some(x0), Some(x1), Some(y0), Some(y1)) = (xs.get(i), xs.get(i + 1), ys.get(j), ys.get(j + 1)) else {
                return false;
            };
            let c = Vec2::new(0.5 * (x0 + x1), 0.5 * (y0 + y1));
            rects.iter().any(|r| r.contains(c, -CELL_INSIDE_EPS))
                && !cuts.iter().any(|r| r.contains(c, -CELL_INSIDE_EPS))
        })
        .collect();
    cells_to_rects(&xs, &ys, &keep)
}

/// The outline loops of the union of the boxes, counter-clockwise (inside on the left), straight-run corners dropped
/// (`g_outline` of `district_plan.py`). Loops start at the lowest boundary corner left, in `(x, y)` order, where the
/// Python starts at its dict's first entry; each loop is the same cycle.
#[must_use]
pub fn outline(rects: &[Box2]) -> Vec<Vec<Vec2>> {
    let (xs, ys, cells) = union_cells(rects);
    let key = |i: usize, j: usize| (i, j);
    let mut next: BTreeMap<(usize, usize), (usize, usize)> = BTreeMap::new();
    for &(i, j) in &cells {
        if j == 0 || !cells.contains(&(i, j - 1)) {
            next.insert(key(i, j), key(i + 1, j));
        }
        if !cells.contains(&(i + 1, j)) {
            next.insert(key(i + 1, j), key(i + 1, j + 1));
        }
        if !cells.contains(&(i, j + 1)) {
            next.insert(key(i + 1, j + 1), key(i, j + 1));
        }
        if i == 0 || !cells.contains(&(i - 1, j)) {
            next.insert(key(i, j + 1), key(i, j));
        }
    }
    let point =
        |(i, j): (usize, usize)| Vec2::new(xs.get(i).copied().unwrap_or(0.0), ys.get(j).copied().unwrap_or(0.0));
    let mut loops = Vec::new();
    while let Some((&a, _)) = next.iter().next() {
        let mut ring = vec![a];
        let mut b = next.remove(&a);
        while let Some(c) = b {
            if c == a {
                break;
            }
            ring.push(c);
            b = next.remove(&c);
        }
        let n = ring.len();
        let pts: Vec<Vec2> = (0..n)
            .filter(|&k| {
                let (p, q, r) = (point(ring[(k + n - 1) % n]), point(ring[k]), point(ring[(k + 1) % n]));
                crate::polygon::turn_cross(p, q, r) != 0.0
            })
            .map(|k| point(ring[k]))
            .collect();
        loops.push(pts);
    }
    loops
}
