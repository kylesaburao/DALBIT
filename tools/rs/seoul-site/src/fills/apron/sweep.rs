//! The apron's exact decomposition: a convex outline less convex holes, cut into axis-aligned rects and right
//! triangles in the frame's own axes (plan `x` is `u`, `y` is `v`), with no tolerance and no bisection.
//!
//! - **Strips.** A horizontal sweep stops at every vertex's `v` and at every crossing of two sides; between two stops
//!   each side runs straight, so the region across a strip is a list of intervals, each bounded by one side on the
//!   left and one on the right.
//! - **Cells.** Intervals in consecutive strips bounded by the same two sides are one cell, a trapezoid with a
//!   horizontal top and bottom.
//! - **Pieces.** A trapezoid is a rect between its inner sides' ends plus a right triangle under each slanted side.
//!   One whose sides lean the same way past each other is first cut, at the height where one side reaches the
//!   other's end, into trapezoids that don't.
//!
//! Pieces with a side under [`LENGTH_EPS`] are degenerate and dropped.

use geom::Vec2;
use poly::eps::LENGTH_EPS;

/// One piece, in the frame's axes.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Piece {
    /// The rect `u0..u1` by `v0..v1`.
    Rect {
        /// Its least `u`.
        u0: f64,
        /// Its greatest `u`.
        u1: f64,
        /// Its least `v`.
        v0: f64,
        /// Its greatest `v`.
        v1: f64,
    },
    /// A right triangle, its right angle at the first corner.
    Tri([Vec2; 3]),
}

/// A side that isn't horizontal, from its lower end `a` to its upper end `b`.
#[derive(Clone, Copy, Debug)]
struct Side {
    a: Vec2,
    b: Vec2,
}

impl Side {
    fn new(p: Vec2, q: Vec2) -> Option<Self> {
        let (a, b) = if p.y <= q.y { (p, q) } else { (q, p) };
        (b.y - a.y > LENGTH_EPS).then_some(Self { a, b })
    }

    /// `u` per unit `v`.
    fn slope(&self) -> f64 {
        (self.b.x - self.a.x) / (self.b.y - self.a.y)
    }

    /// Its `u` at height `v`.
    fn u(&self, v: f64) -> f64 {
        self.a.x + (v - self.a.y) * self.slope()
    }

    /// Whether it runs across height `v`.
    fn spans(&self, v: f64) -> bool {
        self.a.y < v && v < self.b.y
    }
}

/// The sides of a closed polygon, by index into `out`, as one range.
fn sides_of(poly: &[Vec2], out: &mut Vec<Side>) -> std::ops::Range<usize> {
    let start = out.len();
    let n = poly.len();
    out.extend((0..n).filter_map(|k| Side::new(poly[k], poly[(k + 1) % n])));
    start..out.len()
}

/// The left and right side (by index) a horizontal line at `v` crosses a convex polygon's `sides` at.
fn across(sides: &[Side], range: std::ops::Range<usize>, v: f64) -> Option<(usize, usize)> {
    let mut lo: Option<(f64, usize)> = None;
    let mut hi: Option<(f64, usize)> = None;
    for i in range.filter(|&i| sides[i].spans(v)) {
        let u = sides[i].u(v);
        if lo.is_none_or(|(m, _)| u < m) {
            lo = Some((u, i));
        }
        if hi.is_none_or(|(m, _)| u > m) {
            hi = Some((u, i));
        }
    }
    match (lo, hi) {
        (Some((_, l)), Some((_, r))) if l != r => Some((l, r)),
        _ => None,
    }
}

/// Every stop of the sweep within `v0..v1`, sorted, one per height within [`LENGTH_EPS`].
fn stops(sides: &[Side], v0: f64, v1: f64) -> Vec<f64> {
    let mut out: Vec<f64> = vec![v0, v1];
    out.extend(sides.iter().flat_map(|s| [s.a.y, s.b.y]));
    for (i, s) in sides.iter().enumerate() {
        for t in &sides[i + 1..] {
            let (lo, hi) = (s.a.y.max(t.a.y), s.b.y.min(t.b.y));
            let ds = s.slope() - t.slope();
            if hi - lo <= LENGTH_EPS || ds.abs() <= LENGTH_EPS {
                continue;
            }
            // s.u(v) = t.u(v): the sides' lines meet at this height.
            let v = (t.u(0.0) - s.u(0.0)) / ds;
            if lo < v && v < hi {
                out.push(v);
            }
        }
    }
    out.retain(|v| (v0..=v1).contains(v));
    out.sort_by(f64::total_cmp);
    out.dedup_by(|b, a| *b - *a <= LENGTH_EPS);
    out
}

/// The region across a strip at `v`: each interval as its left and right side, left to right.
fn intervals(
    sides: &[Side],
    outer: std::ops::Range<usize>,
    holes: &[std::ops::Range<usize>],
    v: f64,
) -> Vec<(usize, usize)> {
    let Some((l, r)) = across(sides, outer, v) else {
        return Vec::new();
    };
    let mut cuts: Vec<(usize, usize)> = holes.iter().filter_map(|h| across(sides, h.clone(), v)).collect();
    cuts.sort_by(|x, y| sides[x.0].u(v).total_cmp(&sides[y.0].u(v)));
    let mut out = Vec::new();
    let mut from = l;
    for (hl, hr) in cuts {
        if sides[hl].u(v) > sides[from].u(v) {
            if sides[hl].u(v) >= sides[r].u(v) {
                break;
            }
            out.push((from, hl));
        }
        if sides[hr].u(v) > sides[from].u(v) {
            from = hr;
        }
    }
    if sides[from].u(v) < sides[r].u(v) {
        out.push((from, r));
    }
    out
}

/// The trapezoid `v0..v1` between `l` and `r` (each side's `u` at `v0`, then at `v1`) as pieces (module doc).
fn trapezoid(v0: f64, v1: f64, l: (f64, f64), r: (f64, f64), out: &mut Vec<Piece>) {
    let (mut v0, mut l, mut r) = (v0, l, r);
    loop {
        let at = |(x0, x1): (f64, f64), v: f64| x0 + (x1 - x0) * (v - v0) / (v1 - v0);
        // The height where the leaning side reaches the other's lower end, when they lean past each other.
        let split = if l.1 > l.0 && r.1 > r.0 && l.1 > r.0 {
            Some(v0 + (v1 - v0) * (r.0 - l.0) / (l.1 - l.0))
        } else if l.0 > l.1 && r.0 > r.1 && l.0 > r.1 {
            Some(v0 + (v1 - v0) * (r.0 - l.0) / (r.0 - r.1))
        } else {
            None
        };
        match split {
            Some(vs) if vs - v0 > LENGTH_EPS && v1 - vs > LENGTH_EPS => {
                let (ls, rs) = (at(l, vs), at(r, vs));
                plain(v0, vs, (l.0, ls), (r.0, rs), out);
                (v0, l, r) = (vs, (ls, l.1), (rs, r.1));
            }
            _ => {
                plain(v0, v1, l, r, out);
                return;
            }
        }
    }
}

/// A trapezoid whose sides don't lean past each other: a rect and a right triangle under each slanted side.
fn plain(v0: f64, v1: f64, l: (f64, f64), r: (f64, f64), out: &mut Vec<Piece>) {
    if v1 - v0 <= LENGTH_EPS {
        return;
    }
    let (u0, u1) = (l.0.max(l.1), r.0.min(r.1));
    if u1 - u0 > LENGTH_EPS {
        out.push(Piece::Rect { u0, u1, v0, v1 });
    }
    let p = |u: f64, v: f64| Vec2::new(u, v);
    if (l.1 - l.0).abs() > LENGTH_EPS {
        out.push(Piece::Tri(if l.0 < l.1 {
            [p(l.1, v0), p(l.0, v0), p(l.1, v1)]
        } else {
            [p(l.0, v1), p(l.1, v1), p(l.0, v0)]
        }));
    }
    if (r.1 - r.0).abs() > LENGTH_EPS {
        out.push(Piece::Tri(if r.0 > r.1 {
            [p(r.1, v0), p(r.0, v0), p(r.1, v1)]
        } else {
            [p(r.0, v1), p(r.1, v1), p(r.0, v0)]
        }));
    }
}

/// The convex `outer` less the convex `holes`, as pieces (module doc). Every polygon is in the frame's axes.
#[must_use]
pub fn pieces(outer: &[Vec2], holes: &[Vec<Vec2>]) -> Vec<Piece> {
    let mut sides = Vec::new();
    let outer_range = sides_of(outer, &mut sides);
    let hole_ranges: Vec<_> = holes.iter().map(|h| sides_of(h, &mut sides)).collect();
    let (v0, v1) = outer.iter().fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), p| {
        (lo.min(p.y), hi.max(p.y))
    });
    let stops = stops(&sides, v0, v1);
    let mut out = Vec::new();
    // Open cells: (left, right, from height).
    let mut open: Vec<(usize, usize, f64)> = Vec::new();
    let close = |cell: (usize, usize, f64), at: f64, out: &mut Vec<Piece>| {
        let (l, r, from) = cell;
        let (sl, sr) = (sides[l], sides[r]);
        trapezoid(from, at, (sl.u(from), sl.u(at)), (sr.u(from), sr.u(at)), out);
    };
    for w in stops.windows(2) {
        let (a, b) = (w[0], w[1]);
        let now = intervals(&sides, outer_range.clone(), &hole_ranges, (a + b) / 2.0);
        let mut next = Vec::with_capacity(now.len());
        for cell in open.drain(..) {
            if now.contains(&(cell.0, cell.1)) {
                next.push(cell);
            } else {
                close(cell, a, &mut out);
            }
        }
        for (l, r) in now {
            if !next.iter().any(|c| (c.0, c.1) == (l, r)) {
                next.push((l, r, a));
            }
        }
        open = next;
    }
    if let Some(&end) = stops.last() {
        for cell in open {
            close(cell, end, &mut out);
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::*;

    fn area(p: &Piece) -> f64 {
        match p {
            Piece::Rect { u0, u1, v0, v1 } => (u1 - u0) * (v1 - v0),
            Piece::Tri(t) => poly::polygon::area(t),
        }
    }

    fn square(c: Vec2, h: f64) -> Vec<Vec2> {
        vec![
            Vec2::new(c.x - h, c.y - h),
            Vec2::new(c.x + h, c.y - h),
            Vec2::new(c.x + h, c.y + h),
            Vec2::new(c.x - h, c.y + h),
        ]
    }

    #[test]
    fn a_square_less_a_diamond_is_rects_and_right_triangles_of_its_area() {
        let outer = square(Vec2::ZERO, 10.0);
        let diamond = vec![
            Vec2::new(0.0, -4.0),
            Vec2::new(4.0, 0.0),
            Vec2::new(0.0, 4.0),
            Vec2::new(-4.0, 0.0),
        ];
        let got = pieces(&outer, &[diamond]);
        let total: f64 = got.iter().map(area).sum();
        assert!((total - (400.0 - 32.0)).abs() < 1e-9, "{total}");
        for p in &got {
            if let Piece::Tri([c, a, b]) = p {
                assert!(((*a - *c).dot(*b - *c)).abs() < 1e-9, "{p:?}");
            }
        }
    }

    #[test]
    fn a_leaning_band_is_cut_where_its_sides_pass() {
        let band = vec![
            Vec2::new(0.0, 0.0),
            Vec2::new(1.0, 0.0),
            Vec2::new(6.0, 10.0),
            Vec2::new(5.0, 10.0),
        ];
        let got = pieces(&band, &[]);
        let total: f64 = got.iter().map(area).sum();
        assert!((total - 10.0).abs() < 1e-9, "{total} {got:?}");
        let mut flipped = band.clone();
        for p in &mut flipped {
            p.x = -p.x;
        }
        flipped.reverse();
        let total: f64 = pieces(&flipped, &[]).iter().map(area).sum();
        assert!((total - 10.0).abs() < 1e-9, "{total}");
    }

    #[test]
    fn a_hole_past_the_outline_and_two_overlapping_holes_cut_once() {
        let outer = square(Vec2::ZERO, 10.0);
        let holes = vec![
            square(Vec2::new(10.0, 0.0), 2.0),
            square(Vec2::new(-5.0, 0.0), 2.0),
            square(Vec2::new(-4.0, 1.0), 2.0),
        ];
        let total: f64 = pieces(&outer, &holes).iter().map(area).sum();
        assert!((total - (400.0 - 8.0 - 16.0 - 16.0 + 9.0)).abs() < 1e-9, "{total}");
    }
}
