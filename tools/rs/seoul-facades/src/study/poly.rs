//! Ports the study's plan polygons (html lines 79 to 133): `rot2` (line 80), `chamferRect` (81), `rect` (88),
//! `edges` (93), `offset` (103), `clipX` (113), `insidePoly` (128) and `fpt` (133), and `stack` (439), the tiers
//! between bands. Points are `[x, z]`; a polygon winds so that each edge's outward normal is `(-ez, ex)`.
//!
//! The study hangs a `tags` array on its point arrays (edge `i`, from point `i` to `i + 1`, is `'m'`, `'c'`, `'i'`, `'r'`
//! or `'x'`) and reads a missing one as all `'m'`; [`Poly::tags`] is empty for such a polygon.

use super::jsmath::{js_hypot, js_round};

/// One floor, in studs (html line 74, `var F = 14`).
pub const F: f64 = 14.0;
/// Degrees to radians (html line 75, `var D2R = Math.PI / 180`).
pub const D2R: f64 = std::f64::consts::PI / 180.0;
/// `clipX`'s margin on the inside test (html line 115).
const CLIP_INSIDE_EPS: f64 = 1e-9;
/// `clipX`'s margin on the cut and diagonal tests of its tags (html lines 123 and 124).
const CLIP_TAG_EPS: f64 = 1e-6;
/// The floors in `stack`'s plant band (html line 440, `P = 2 * F`).
const PLANT_FLOORS: f64 = 2.0;
/// `stack`'s least tier count (html line 440, `Math.max(1, ...)`).
const MIN_TIERS: f64 = 1.0;
/// The halving divisor: half-widths (html lines 82 and 89, `w / 2`) and `stack`'s middle tier (line 441, `n / 2`).
const HALF: f64 = 2.0;

/// A plan point, `[x, z]`.
pub type Pt = [f64; 2];

/// An edge's kind, from the study's tags.
#[derive(Clone, Copy, Debug, PartialEq, Eq, Hash, PartialOrd, Ord)]
pub enum EdgeTag {
    /// `'m'`: a main face.
    Main,
    /// `'c'`: a chamfer.
    Chamfer,
    /// `'i'`: the inner face `clipX` cuts.
    Inner,
    /// `'r'`: a return to the wall either side of the junction bay in `stadiumBay`'s collar ring (html line 267); `ring`
    /// keeps the lift its run arrives with (line 343).
    Return,
    /// `'x'`: the junction bay's open run in `stadiumBay`'s collar ring (html line 267); `ring` stops either side of it
    /// (line 340).
    Open,
}

impl EdgeTag {
    /// The study's letter for the tag.
    pub fn letter(self) -> char {
        match self {
            Self::Main => 'm',
            Self::Chamfer => 'c',
            Self::Inner => 'i',
            Self::Return => 'r',
            Self::Open => 'x',
        }
    }
}

/// `chamferRect`'s tags: main and chamfer by turns, from the +x face (html line 85).
const CHAMFER_TAGS: [EdgeTag; 8] = [
    EdgeTag::Main,
    EdgeTag::Chamfer,
    EdgeTag::Main,
    EdgeTag::Chamfer,
    EdgeTag::Main,
    EdgeTag::Chamfer,
    EdgeTag::Main,
    EdgeTag::Chamfer,
];

/// A plan polygon: its points and the study's tags (one per edge, or none, which reads as all [`EdgeTag::Main`]).
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Poly {
    /// The points, in winding order.
    pub pts: Vec<Pt>,
    /// Edge `i`'s tag, from point `i` to the next; empty when the study's polygon has no `tags`.
    pub tags: Vec<EdgeTag>,
}

impl Poly {
    /// Edge `i`'s tag (`poly.tags ? poly.tags[i] : 'm'`).
    pub fn tag(&self, i: usize) -> EdgeTag {
        self.tags.get(i).copied().unwrap_or(EdgeTag::Main)
    }
}

/// One edge of a polygon (`edges`' records).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Edge {
    /// Its index in the polygon.
    pub i: usize,
    /// Its start.
    pub a: Pt,
    /// Its end.
    pub b: Pt,
    /// The unit direction from `a` to `b`.
    pub e: Pt,
    /// The outward unit normal, `(-ez, ex)`.
    pub n: Pt,
    /// Its length (`L`).
    pub l: f64,
    /// Its tag.
    pub tag: EdgeTag,
    /// The previous edge's index.
    pub prev: usize,
    /// The next edge's index.
    pub next: usize,
}

/// `offset`'s distance (outward when positive): one for every edge, or one per edge from the edge.
#[derive(Clone, Copy)]
pub enum Offset<'a> {
    /// The same distance on every edge (a number).
    Uniform(f64),
    /// A distance per edge (the study's array, indexed by edge).
    ByEdge(&'a dyn Fn(&Edge) -> f64),
}

impl Offset<'_> {
    fn at(&self, f: &Edge) -> f64 {
        match self {
            Self::Uniform(d) => *d,
            Self::ByEdge(d) => d(f),
        }
    }
}

/// The tiers between two levels and the plant band (`stack`'s `{tiers, plants}`), each `[bottom, top]`.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Stack {
    /// The tiers, bottom up.
    pub tiers: Vec<[f64; 2]>,
    /// The plant band mid-way, when asked for.
    pub plants: Vec<[f64; 2]>,
}

/// `rot2(p, a)`: `p` turned `a` radians.
pub fn rot2(p: Pt, a: f64) -> Pt {
    let (c, s) = (a.cos(), a.sin());
    [p[0] * c - p[1] * s, p[0] * s + p[1] * c]
}

/// `chamferRect(w, d, share, rotDeg)`: a w x d rectangle with its corners chamfered by `share` of its shorter side,
/// turned `rot_deg` degrees.
pub fn chamfer_rect(w: f64, d: f64, share: f64, rot_deg: f64) -> Poly {
    let (c, hw, hd, a) = (share * w.min(d), w / HALF, d / HALF, rot_deg * D2R);
    let corners = [
        [hw, hd - c],
        [hw, -hd + c],
        [hw - c, -hd],
        [-hw + c, -hd],
        [-hw, -hd + c],
        [-hw, hd - c],
        [-hw + c, hd],
        [hw - c, hd],
    ];
    Poly {
        pts: corners.iter().map(|q| rot2(*q, a)).collect(),
        tags: CHAMFER_TAGS.to_vec(),
    }
}

/// `rect(w, d)`: a w x d rectangle, every edge main.
pub fn rect(w: f64, d: f64) -> Poly {
    let (hw, hd) = (w / HALF, d / HALF);
    Poly {
        pts: vec![[hw, hd], [hw, -hd], [-hw, -hd], [-hw, hd]],
        tags: vec![EdgeTag::Main; 4],
    }
}

/// `edges(poly)`: each edge with its direction, normal, length, tag and neighbours.
pub fn edges(poly: &Poly) -> Vec<Edge> {
    let n = poly.pts.len();
    (0..n)
        .map(|i| {
            let (a, b) = (poly.pts[i], poly.pts[(i + 1) % n]);
            let (dx, dz) = (b[0] - a[0], b[1] - a[1]);
            let l = js_hypot(&[dx, dz]);
            let e = [dx / l, dz / l];
            Edge {
                i,
                a,
                b,
                e,
                n: [-e[1], e[0]],
                l,
                tag: poly.tag(i),
                prev: (i + n - 1) % n,
                next: (i + 1) % n,
            }
        })
        .collect()
}

/// `offset(poly, d)`: the polygon with each edge moved `d` along its normal, the corners mitred; the tags kept.
pub fn offset(poly: &Poly, d: Offset<'_>) -> Poly {
    let fs = edges(poly);
    let pts = fs
        .iter()
        .map(|f| {
            let p = &fs[f.prev];
            let (dp, di) = (d.at(p), d.at(f));
            let det = p.n[0] * f.n[1] - p.n[1] * f.n[0];
            [
                f.a[0] + (dp * f.n[1] - di * p.n[1]) / det,
                f.a[1] + (p.n[0] * di - f.n[0] * dp) / det,
            ]
        })
        .collect();
    Poly {
        pts,
        tags: poly.tags.clone(),
    }
}

/// `clipX(poly, x0, keepLess)`: the part with x <= x0 (`keep_less`) or x >= x0; the cut edge is tagged
/// [`EdgeTag::Inner`], a sloping edge [`EdgeTag::Chamfer`] and the rest [`EdgeTag::Main`].
pub fn clip_x(poly: &Poly, x0: f64, keep_less: bool) -> Poly {
    let inside = |p: &Pt| {
        if keep_less {
            p[0] <= x0 + CLIP_INSIDE_EPS
        } else {
            p[0] >= x0 - CLIP_INSIDE_EPS
        }
    };
    let n = poly.pts.len();
    let mut pts = Vec::with_capacity(n + 1);
    for i in 0..n {
        let (a, b) = (poly.pts[i], poly.pts[(i + 1) % n]);
        let (ia, ib) = (inside(&a), inside(&b));
        if ia {
            pts.push(a);
        }
        if ia != ib {
            let t = (x0 - a[0]) / (b[0] - a[0]);
            pts.push([x0, a[1] + t * (b[1] - a[1])]);
        }
    }
    let tags = (0..pts.len())
        .map(|i| {
            let (a, b): (Pt, Pt) = (pts[i], pts[(i + 1) % pts.len()]);
            let (dx, dz) = ((b[0] - a[0]).abs(), (b[1] - a[1]).abs());
            if (a[0] - x0).abs() < CLIP_TAG_EPS && (b[0] - x0).abs() < CLIP_TAG_EPS {
                EdgeTag::Inner
            } else if dx > CLIP_TAG_EPS && dz > CLIP_TAG_EPS {
                EdgeTag::Chamfer
            } else {
                EdgeTag::Main
            }
        })
        .collect();
    Poly { pts, tags }
}

/// `insidePoly(poly, x, z)`: whether (x, z) is on the inner side of every edge (a convex polygon).
pub fn inside_poly(poly: &Poly, x: f64, z: f64) -> bool {
    !edges(poly)
        .iter()
        .any(|f| (x - f.a[0]) * f.n[0] + (z - f.a[1]) * f.n[1] > 0.0)
}

/// `fpt(f, u, d)`: the point `u` along edge `f` and `d` out from it.
pub fn fpt(f: &Edge, u: f64, d: f64) -> Pt {
    [f.a[0] + f.e[0] * u + f.n[0] * d, f.a[1] + f.e[1] * u + f.n[1] * d]
}

/// `stack(yb, yt, target, plantMid)`: tiers of about `target` studs from `yb` to `yt`, with a two-floor plant band
/// before the middle tier when `plant_mid`.
pub fn stack(yb: f64, yt: f64, target: f64, plant_mid: bool) -> Stack {
    let p = PLANT_FLOORS * F;
    let avail = yt - yb - if plant_mid { p } else { 0.0 };
    let n = MIN_TIERS.max(js_round(avail / target));
    let h = avail / n;
    let mid = (n / HALF).floor();
    let mut out = Stack::default();
    let (mut y, mut i) = (yb, 0.0);
    while i < n {
        if plant_mid && i == mid {
            out.plants.push([y, y + p]);
            y += p;
        }
        out.tiers.push([y, y + h]);
        y += h;
        i += 1.0;
    }
    out
}
