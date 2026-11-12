//! Vertical lines through solids: [`vertical_span`], where a vertical line through a plan point meets a convex solid,
//! and [`Columns`], solids indexed by their plan boxes so a line meets only the solids near it (`docs/ops/rules.md`
//! "Construction architecture" point 3). The stadium's volume, the junction's roof and the guards read them.

use geom::solid::Polyhedron;
use geom::{Aabb3, Solid, Vec2};
use spatial::Grid3;

use crate::keep::error::Result;

/// The plan index's cell, studs: an index setting only (it changes how many solids a line looks at, never an answer).
pub const INDEX_CELL: f64 = 16.0;

/// A face whose normal's vertical part is under this is upright: it bounds the line in plan, not in z (as
/// `geom::solid::polyhedron::AXIS_EPS`).
const UPRIGHT: f64 = geom::solid::polyhedron::AXIS_EPS;

/// Where a vertical line meets a convex solid: its bottom and top there, and how far the line lies inside the solid's
/// upright faces (infinite when it has none), so a line on a side face stands 0 inside.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Span {
    /// The solid's index.
    pub index: usize,
    /// The bottom.
    pub lo: f64,
    /// The top.
    pub hi: f64,
    /// The plan distance inside the upright faces.
    pub side: f64,
}

/// Where the vertical line through `p` meets the convex `poly` (index 0), `None` when it misses (a line on a face
/// meets it).
#[must_use]
pub fn vertical_span(poly: &Polyhedron, p: Vec2) -> Option<Span> {
    let (mut lo, mut hi, mut side) = (f64::NEG_INFINITY, f64::INFINITY, f64::INFINITY);
    for f in poly.faces() {
        let n = f.normal;
        let room = f.offset - n.x * p.x - n.y * p.y;
        if n.z.abs() < UPRIGHT {
            if room < -UPRIGHT {
                return None;
            }
            side = side.min(room.max(0.0));
        } else if n.z > 0.0 {
            hi = hi.min(room / n.z);
        } else {
            lo = lo.max(room / n.z);
        }
    }
    (lo <= hi && lo.is_finite() && hi.is_finite()).then_some(Span { index: 0, lo, hi, side })
}

/// Solids by their plan boxes, each held as its polyhedron.
#[derive(Clone, Debug)]
pub struct Columns {
    polys: Vec<Polyhedron>,
    grid: Grid3<usize>,
    bounds: Option<Aabb3>,
}

impl Columns {
    /// The index of `solids` (each its polyhedron; a round solid its bounding polyhedron).
    pub fn new<'s>(solids: impl IntoIterator<Item = &'s Solid>) -> Result<Self> {
        let mut grid = Grid3::new(INDEX_CELL)?;
        let mut polys = Vec::new();
        let mut bounds: Option<Aabb3> = None;
        for (i, s) in solids.into_iter().enumerate() {
            let poly = s.bounding_polyhedron()?;
            let b = poly.aabb()?;
            grid.insert(i, flat(b.min().plan(), b.max().plan())?)?;
            bounds = Some(bounds.map_or(b, |o| o.union(&b)));
            polys.push(poly);
        }
        Ok(Self { polys, grid, bounds })
    }

    /// The box holding every solid, `None` when there are none.
    #[must_use]
    pub fn bounds(&self) -> Option<Aabb3> {
        self.bounds
    }

    /// Each solid the vertical line through `p` meets, in index order.
    pub fn spans_at(&self, p: Vec2) -> Result<Vec<Span>> {
        let mut out = Vec::new();
        for i in self.grid.query(&flat(p, p)?)? {
            if let Some(span) = self.polys.get(i).and_then(|poly| vertical_span(poly, p)) {
                out.push(Span { index: i, ..span });
            }
        }
        Ok(out)
    }

    /// The solids the line through `p` meets taken together (`None` when it meets none): the lowest bottom, the
    /// highest top and the deepest it lies inside any one's upright faces.
    pub fn extent_at(&self, p: Vec2) -> Result<Option<Span>> {
        Ok(self.spans_at(p)?.into_iter().reduce(|a, b| Span {
            index: a.index,
            lo: a.lo.min(b.lo),
            hi: a.hi.max(b.hi),
            side: a.side.max(b.side),
        }))
    }
}

/// A plan box as a flat box at z 0 (the index is a plan index).
fn flat(lo: Vec2, hi: Vec2) -> Result<Aabb3> {
    Ok(Aabb3::new(lo.at_z(0.0), hi.at_z(0.0))?)
}
