//! The tower's blocks and tiers as its builders draw them, read from its glass slices: every glass prism outside the
//! collar (GUST's and SKY GATE's `glassSlices`, one per tier between the `stack` levels; NEEDLE's course glass and crown
//! glass) is one [`Slice`]. A block (or segment, or course) is one outline: slices with the same outline are one block,
//! numbered in draw order, and a slice's tier is its place among its block's slices. Its faces are the outline's edges
//! (the study's `edges`, from point 0).
//!
//! [`Slices::locate`] places a point in the study frame (x, y up, z; the outline in (x, z)) on the slice nearest it: the
//! distance is the hypotenuse of the height outside the slice's levels and the plan distance outside its outline, the
//! first slice drawn winning a tie; the face is the outline's nearest edge.

use geom::Vec2;

use crate::names::Helper;
use crate::study::{PieceTag, Prim};

/// Index of the plan's x in a study point.
const X: usize = 0;
/// Index of the height in a study point.
const Y: usize = 1;
/// Index of the plan's z in a study point.
const Z: usize = 2;

/// One glass slice: its outline (x, z), its levels, its block and tier, and the glass prism's tag.
#[derive(Clone, Debug, PartialEq)]
pub struct Slice {
    /// The outline.
    pub outline: Vec<[f64; 2]>,
    /// The foot.
    pub y0: f64,
    /// The top.
    pub y1: f64,
    /// The block: its outline's place among the tower's distinct outlines, in draw order.
    pub block: u32,
    /// The tier: its place among its block's slices, in draw order.
    pub tier: u32,
    /// The glass prism's tag.
    pub tag: PieceTag,
}

/// Where a piece is, for placing it.
#[derive(Clone, Copy, Debug)]
pub enum At<'a> {
    /// A point (a box's centre, a blob's, a ring segment's or a quad's corners' mean).
    Point([f64; 3]),
    /// A prism: its outline at mid-height.
    Outline {
        /// The bottom outline.
        outline: &'a [[f64; 2]],
        /// The mid-height.
        y: f64,
    },
}

/// A place on the slices: the slice's index, and the face (`None` for a prism that wraps the slice's outline).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Located {
    /// The slice's index in [`Slices::all`].
    pub slice: usize,
    /// The outline's edge, or `None` for the whole outline.
    pub face: Option<usize>,
}

/// A tower's glass slices in draw order.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Slices {
    slices: Vec<Slice>,
}

impl Slices {
    /// The glass slices of `prims`: every glass prism the collar didn't draw.
    pub fn of(prims: &[Prim]) -> Self {
        let mut slices: Vec<Slice> = Vec::new();
        let mut outlines: Vec<&[[f64; 2]]> = Vec::new();
        for prim in prims {
            let Prim::Prism {
                tag,
                pb,
                y0,
                y1,
                glass: Some(_),
                ..
            } = prim
            else {
                continue;
            };
            if tag.helper == Helper::Collar {
                continue;
            }
            let block = match outlines.iter().position(|o| same(o, pb)) {
                Some(at) => at,
                None => {
                    outlines.push(pb);
                    outlines.len() - 1
                }
            };
            let tier = slices.iter().filter(|s| s.block as usize == block).count();
            slices.push(Slice {
                outline: pb.clone(),
                y0: *y0,
                y1: *y1,
                block: index(block),
                tier: index(tier),
                tag: *tag,
            });
        }
        Self { slices }
    }

    /// The slices in draw order.
    pub fn all(&self) -> &[Slice] {
        &self.slices
    }

    /// The slice drawn by the glass prism tagged `tag`.
    pub fn by_tag(&self, tag: &PieceTag) -> Option<&Slice> {
        self.slices.iter().find(|s| s.tag == *tag)
    }

    /// Where `at` lies: the nearest slice and its face; `None` when there are no slices.
    pub fn locate(&self, at: At<'_>) -> Option<Located> {
        let (p, wraps) = match at {
            At::Point(p) => (p, None),
            At::Outline { outline, y } => {
                let c = mean(outline);
                ([c.x, y, c.y], Some(outline))
            }
        };
        let plan = Vec2::new(p[X], p[Z]);
        let mut best: Option<(usize, f64)> = None;
        for (i, s) in self.slices.iter().enumerate() {
            let dv = (s.y0 - p[Y]).max(p[Y] - s.y1).max(0.0);
            let d = dv.hypot(outside(&s.outline, plan));
            if best.is_none_or(|(_, b)| d < b) {
                best = Some((i, d));
            }
        }
        let (slice, _) = best?;
        let outline = &self.slices[slice].outline;
        let face = match wraps {
            Some(poly) if contains(poly, mean(outline)) => None,
            _ => Some(nearest_edge(outline, plan)),
        };
        Some(Located { slice, face })
    }
}

/// An index as a slot index (a tower's blocks and tiers are few).
fn index(i: usize) -> u32 {
    u32::try_from(i).unwrap_or(u32::MAX)
}

/// Whether two outlines are the same points, bit for bit.
fn same(a: &[[f64; 2]], b: &[[f64; 2]]) -> bool {
    a.len() == b.len()
        && a.iter()
            .zip(b)
            .all(|(p, q)| p[0].to_bits() == q[0].to_bits() && p[1].to_bits() == q[1].to_bits())
}

/// An outline's points' mean.
pub fn mean(poly: &[[f64; 2]]) -> Vec2 {
    let n = poly.len().max(1) as f64;
    let (x, z) = poly.iter().fold((0.0, 0.0), |(x, z), p| (x + p[0], z + p[1]));
    Vec2::new(x / n, z / n)
}

/// `b - a`.
fn sub(b: Vec2, a: Vec2) -> Vec2 {
    Vec2::new(b.x - a.x, b.y - a.y)
}

/// Edge `i` of `poly`, from point `i` to the next.
fn edge(poly: &[[f64; 2]], i: usize) -> (Vec2, Vec2) {
    let a = poly[i];
    let b = poly[(i + 1) % poly.len()];
    (Vec2::new(a[0], a[1]), Vec2::new(b[0], b[1]))
}

/// The distance from `p` to the segment `a`-`b`.
fn to_segment(p: Vec2, (a, b): (Vec2, Vec2)) -> f64 {
    let e = sub(b, a);
    let len2 = e.dot(e);
    let s = if len2 > 0.0 {
        (sub(p, a).dot(e) / len2).clamp(0.0, 1.0)
    } else {
        0.0
    };
    sub(p, Vec2::new(a.x + e.x * s, a.y + e.y * s)).length()
}

/// Whether the convex outline `poly` holds `p` (either winding; its edges included).
fn contains(poly: &[[f64; 2]], p: Vec2) -> bool {
    let sides: Vec<f64> = (0..poly.len())
        .map(|i| {
            let (a, b) = edge(poly, i);
            sub(b, a).cross(sub(p, a))
        })
        .collect();
    sides.iter().all(|s| *s >= 0.0) || sides.iter().all(|s| *s <= 0.0)
}

/// The plan distance from `p` to the convex outline `poly`: 0 inside.
fn outside(poly: &[[f64; 2]], p: Vec2) -> f64 {
    if contains(poly, p) {
        return 0.0;
    }
    (0..poly.len())
        .map(|i| to_segment(p, edge(poly, i)))
        .fold(f64::INFINITY, f64::min)
}

/// The index of `poly`'s edge nearest `p`, the first winning a tie.
fn nearest_edge(poly: &[[f64; 2]], p: Vec2) -> usize {
    let mut best = (0, f64::INFINITY);
    for i in 0..poly.len() {
        let d = to_segment(p, edge(poly, i));
        if d < best.1 {
            best = (i, d);
        }
    }
    best.0
}
