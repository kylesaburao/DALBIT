//! A convex plane section cut into rectangles and right triangles, the shapes a box and a wedge extrude.
//!
//! The cut runs in slabs: lines square to one direction through every corner split the outline into trapezoids whose
//! parallel sides run square to it. A trapezoid is a rectangle between its lower side's highest end and its upper
//! side's lowest end, with a right triangle under a sloped lower side and over a sloped upper side. Every edge
//! direction of the outline (and its square) is tried, and the cut with the fewest pieces wins, the first on a tie.
//! A chamfered rectangle cut along its sides is seven pieces (a centre rectangle, two side rectangles, four corner
//! triangles); a right trapezoid is two.

use geom::Vec2;

use crate::lower::limits::{EPS, MIN_THICKNESS};

/// One piece of a cut section.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Piece2 {
    /// A rectangle: `a` along the unit direction `d`, `b` along `d.perp()`.
    Rect {
        /// The slab direction.
        d: Vec2,
        /// Its extent along `d`.
        a: [f64; 2],
        /// Its extent along `d.perp()`.
        b: [f64; 2],
    },
    /// A right triangle, its right angle at `r`, its legs `r -> p` and `r -> q`.
    Tri {
        /// The right-angle corner.
        r: Vec2,
        /// One leg's end.
        p: Vec2,
        /// The other leg's end.
        q: Vec2,
    },
}

/// A cut section: its pieces, and the largest distance by which they miss the outline (a slope thinner than
/// [`MIN_THICKNESS`] laid flat moves by half its rise; 0 for an exact cut).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Cut {
    /// The pieces.
    pub pieces: Vec<Piece2>,
    /// The largest miss.
    pub gap: f64,
}

/// Twice the signed area (positive counter-clockwise).
fn area2(poly: &[Vec2]) -> f64 {
    (0..poly.len()).map(|i| poly[i].cross(poly[(i + 1) % poly.len()])).sum()
}

/// The convex hull, counter-clockwise, without collinear points (Andrew's monotone chain).
pub fn hull(points: &[Vec2]) -> Vec<Vec2> {
    let mut pts = points.to_vec();
    pts.sort_by(|a, b| a.x.total_cmp(&b.x).then(a.y.total_cmp(&b.y)));
    pts.dedup_by(|a, b| (*a - *b).length() <= EPS);
    if pts.len() < 3 {
        return pts;
    }
    let turn = |o: Vec2, a: Vec2, b: Vec2| (a - o).cross(b - o);
    let mut lower: Vec<Vec2> = Vec::new();
    for &p in &pts {
        while lower.len() >= 2 && turn(lower[lower.len() - 2], lower[lower.len() - 1], p) <= EPS * EPS {
            lower.pop();
        }
        lower.push(p);
    }
    let mut upper: Vec<Vec2> = Vec::new();
    for &p in pts.iter().rev() {
        while upper.len() >= 2 && turn(upper[upper.len() - 2], upper[upper.len() - 1], p) <= EPS * EPS {
            upper.pop();
        }
        upper.push(p);
    }
    lower.pop();
    upper.pop();
    lower.extend(upper);
    lower
}

/// Whether `points` (an outline in order) bound the same area as their hull: a convex outline.
pub fn is_convex(points: &[Vec2]) -> bool {
    (area2(points).abs() - area2(&hull(points))).abs() <= EPS * area2(&hull(points)).abs().max(1.0)
}

/// The section's area.
pub fn area(points: &[Vec2]) -> f64 {
    area2(&hull(points)) / 2.0
}

/// The thinnest side of any piece of `c` (a rectangle's two extents, a right triangle's two legs).
fn thinnest(c: &Cut) -> f64 {
    c.pieces
        .iter()
        .map(|p| match p {
            Piece2::Rect { a, b, .. } => (a[1] - a[0]).min(b[1] - b[0]),
            Piece2::Tri { r, p, q } => (*p - *r).length().min((*q - *r).length()),
        })
        .fold(f64::INFINITY, f64::min)
}

/// Cuts a convex outline (its points in any order) into rectangles and right triangles; no pieces when it has no area.
/// The cut with the fewest pieces wins; when it leaves a piece thinner than [`MIN_THICKNESS`] (a skewed sliver no part
/// can be), the fewest-piece cut that leaves none does, if any direction gives one.
pub fn cut(points: &[Vec2]) -> Cut {
    let poly = hull(points);
    if poly.len() < 3 || area2(&poly) <= EPS {
        return Cut::default();
    }
    let mut best: Option<Cut> = None;
    let mut whole: Option<Cut> = None;
    for i in 0..poly.len() {
        let Ok(d) = (poly[(i + 1) % poly.len()] - poly[i]).normalise() else {
            continue;
        };
        for dir in [d, d.perp()] {
            let c = slabs(&poly, dir);
            let thick = thinnest(&c) >= MIN_THICKNESS;
            if thick && whole.as_ref().is_none_or(|b| c.pieces.len() < b.pieces.len()) {
                whole = Some(c.clone());
            }
            if best.as_ref().is_none_or(|b| c.pieces.len() < b.pieces.len()) {
                best = Some(c);
            }
        }
    }
    match best {
        Some(b) if thinnest(&b) < MIN_THICKNESS => whole.unwrap_or(b),
        other => other.unwrap_or_default(),
    }
}

/// A convex outline cut in slabs along the unit direction `d` only: its sides along `d` are kept exactly and only the
/// others are laid flat where they slope too little (the caller drops any piece too thin to be a part).
pub fn cut_along(points: &[Vec2], d: Vec2) -> Cut {
    let poly = hull(points);
    if poly.len() < 3 || area2(&poly) <= EPS {
        return Cut::default();
    }
    slabs(&poly, d)
}

/// The lower and upper sides' heights (along `d.perp()`) at both ends of the slab `[a0, a1]`.
fn sides(poly: &[Vec2], d: Vec2, a0: f64, a1: f64) -> Option<([f64; 2], [f64; 2])> {
    let n = d.perp();
    let mid = (a0 + a1) / 2.0;
    let mut found: Vec<(f64, [f64; 2])> = Vec::new();
    for i in 0..poly.len() {
        let (p, q) = (poly[i], poly[(i + 1) % poly.len()]);
        let (pa, qa) = (p.dot(d), q.dot(d));
        if (qa - pa).abs() <= EPS || pa.min(qa) > a0 + EPS || pa.max(qa) < a1 - EPS {
            continue;
        }
        let at = |a: f64| p.dot(n) + (q.dot(n) - p.dot(n)) * (a - pa) / (qa - pa);
        found.push((at(mid), [at(a0), at(a1)]));
    }
    found.sort_by(|x, y| x.0.total_cmp(&y.0));
    Some((found.first()?.1, found.last()?.1))
}

/// A slope with a rise under [`MIN_THICKNESS`] laid flat at its mean; the second value is the miss.
fn flatten(side: [f64; 2]) -> ([f64; 2], f64) {
    let rise = (side[1] - side[0]).abs();
    if rise > EPS && rise < MIN_THICKNESS {
        let mean = (side[0] + side[1]) / 2.0;
        return ([mean, mean], rise / 2.0);
    }
    (side, 0.0)
}

/// The cut in slabs along `d`.
fn slabs(poly: &[Vec2], d: Vec2) -> Cut {
    let n = d.perp();
    let at = |a: f64, b: f64| d * a + n * b;
    let mut stops: Vec<f64> = poly.iter().map(|p| p.dot(d)).collect();
    stops.sort_by(f64::total_cmp);
    stops.dedup_by(|a, b| (*a - *b).abs() <= EPS);
    let mut out = Cut::default();
    for w in stops.windows(2) {
        let (a0, a1) = (w[0], w[1]);
        let Some((lo, hi)) = sides(poly, d, a0, a1) else {
            continue;
        };
        let (lo, gl) = flatten(lo);
        let (hi, gh) = flatten(hi);
        out.gap = out.gap.max(gl).max(gh);
        let (top_of_lo, foot_of_hi) = (lo[0].max(lo[1]), hi[0].min(hi[1]));
        if foot_of_hi < top_of_lo - EPS {
            // The slopes cross over the slab: two triangles, each split at its altitude.
            for t in [
                [at(a0, lo[0]), at(a1, lo[1]), at(a1, hi[1])],
                [at(a0, lo[0]), at(a1, hi[1]), at(a0, hi[0])],
            ] {
                out.pieces.extend(right_split(t));
            }
            continue;
        }
        if foot_of_hi - top_of_lo > EPS {
            push_rect(&mut out.pieces, d, [a0, a1], [top_of_lo, foot_of_hi]);
        }
        if (lo[1] - lo[0]).abs() > EPS {
            let (ra, pa) = if lo[0] < lo[1] { (a0, a1) } else { (a1, a0) };
            let (low, high) = (lo[0].min(lo[1]), top_of_lo);
            out.pieces.push(Piece2::Tri {
                r: at(ra, high),
                p: at(pa, high),
                q: at(ra, low),
            });
        }
        if (hi[1] - hi[0]).abs() > EPS {
            let (ra, pa) = if hi[0] > hi[1] { (a0, a1) } else { (a1, a0) };
            let (low, high) = (foot_of_hi, hi[0].max(hi[1]));
            out.pieces.push(Piece2::Tri {
                r: at(ra, low),
                p: at(pa, low),
                q: at(ra, high),
            });
        }
    }
    out
}

/// Adds a rectangle, joined to the one before when they share their height and meet.
fn push_rect(pieces: &mut Vec<Piece2>, d: Vec2, a: [f64; 2], b: [f64; 2]) {
    let joined = pieces.iter_mut().rev().find_map(|p| match p {
        Piece2::Rect { a: pa, b: pb, .. }
            if (pa[1] - a[0]).abs() <= EPS && (pb[0] - b[0]).abs() <= EPS && (pb[1] - b[1]).abs() <= EPS =>
        {
            Some(pa)
        }
        _ => None,
    });
    match joined {
        Some(pa) => pa[1] = a[1],
        None => pieces.push(Piece2::Rect { d, a, b }),
    }
}

/// A triangle as right triangles: split at the altitude onto its longest side (one piece when it is already right,
/// none when it has no area).
pub fn right_split(t: [Vec2; 3]) -> Vec<Piece2> {
    let mut k = 0;
    for i in 1..3 {
        if (t[(i + 1) % 3] - t[i]).length() > (t[(k + 1) % 3] - t[k]).length() {
            k = i;
        }
    }
    let (a, b, c) = (t[k], t[(k + 1) % 3], t[(k + 2) % 3]);
    let Ok(u) = (b - a).normalise() else {
        return Vec::new();
    };
    let foot = a + u * (c - a).dot(u);
    if (c - foot).length() <= EPS {
        return Vec::new();
    }
    [a, b]
        .into_iter()
        .filter(|end| (*end - foot).length() > EPS)
        .map(|end| Piece2::Tri { r: foot, p: end, q: c })
        .collect()
}

/// How far a point stands outside a convex outline (counter-clockwise, as [`hull`] gives it): its largest distance past
/// an edge line; 0 inside.
pub fn outside(outline: &[Vec2], p: Vec2) -> f64 {
    let n = outline.len();
    (0..n)
        .filter_map(|i| {
            let e = (outline[(i + 1) % n] - outline[i]).normalise().ok()?;
            Some((p - outline[i]).cross(e))
        })
        .fold(0.0, f64::max)
}

/// The rectangle bounding a convex outline along the edge direction whose rectangle stands least outside it, with that
/// distance (its corners' largest [`outside`] distance); `None` for an outline with no area.
pub fn bounding_rect(points: &[Vec2]) -> Option<(Piece2, f64)> {
    let poly = hull(points);
    if poly.len() < 3 {
        return None;
    }
    let mut best: Option<(Piece2, f64)> = None;
    for i in 0..poly.len() {
        let Ok(d) = (poly[(i + 1) % poly.len()] - poly[i]).normalise() else {
            continue;
        };
        let n = d.perp();
        let range = |f: &dyn Fn(Vec2) -> f64| {
            let v: Vec<f64> = poly.iter().map(|p| f(*p)).collect();
            [
                v.iter().copied().fold(f64::INFINITY, f64::min),
                v.iter().copied().fold(f64::NEG_INFINITY, f64::max),
            ]
        };
        let (a, b) = (range(&|p| p.dot(d)), range(&|p| p.dot(n)));
        let poke = [(a[0], b[0]), (a[1], b[0]), (a[1], b[1]), (a[0], b[1])]
            .into_iter()
            .map(|(x, y)| outside(&poly, d * x + n * y))
            .fold(0.0, f64::max);
        if best.as_ref().is_none_or(|(_, p)| poke < *p) {
            best = Some((Piece2::Rect { d, a, b }, poke));
        }
    }
    best
}

/// A piece widened to at least `min` each way, with how far it grew: a rectangle about its centre, a right triangle
/// by lengthening a short leg; a leg with no length stays (no piece is made of it).
pub fn widen(piece: Piece2, min: f64) -> (Piece2, f64) {
    match piece {
        Piece2::Rect { d, a, b } => {
            let grow = |r: [f64; 2]| {
                let (mid, half) = ((r[0] + r[1]) / 2.0, ((r[1] - r[0]) / 2.0).max(min / 2.0));
                ([mid - half, mid + half], 2.0 * half - (r[1] - r[0]))
            };
            let ((a, ga), (b, gb)) = (grow(a), grow(b));
            (Piece2::Rect { d, a, b }, ga.max(gb))
        }
        Piece2::Tri { r, p, q } => {
            let leg = |end: Vec2| match (end - r).normalise() {
                Ok(u) if (end - r).length() < min => (r + u * min, min - (end - r).length()),
                _ => (end, 0.0),
            };
            let ((p, gp), (q, gq)) = (leg(p), leg(q));
            (Piece2::Tri { r, p, q }, gp.max(gq))
        }
    }
}
