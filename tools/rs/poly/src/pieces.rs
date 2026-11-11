//! A strip fill's trapezoids as boxes and right triangles, the shapes a builder maps to parts and wedges
//! (`trapezoid_pieces` of `seoul_stadium_geom.py`).
//!
//! With a common span (`max(xl0, xl1) <= min(xr0, xr1)` within [`LENGTH_EPS`]): one box over it (left out when it has
//! no width) and a right triangle with legs along x and y on each slanted side (a side within [`LENGTH_EPS`] of
//! upright gives none). Without one (both sides lean the same way past the narrow width): the trapezoid split along
//! its shorter diagonal, each half of at least [`AREA_EPS`] cut at the altitude onto its longest side into two oblique
//! right triangles (2 to 4 in all).

use geom::Vec2;

use crate::eps::{AREA_EPS, LENGTH_EPS};
use crate::polygon::{area, ccw};
use crate::strip::Trapezoid;

/// A piece of a trapezoid.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum Piece {
    /// An axis-aligned box `x0..x1` by `y0..y1`.
    Box {
        /// The low x.
        x0: f64,
        /// The low y.
        y0: f64,
        /// The high x.
        x1: f64,
        /// The high y.
        y1: f64,
    },
    /// A right triangle: the right-angle corner and the far ends of its two legs (with legs along x and y, `end_a` on
    /// the level leg and `end_b` on the upright one).
    Tri {
        /// The right-angle corner.
        corner: Vec2,
        /// The first leg's far end.
        end_a: Vec2,
        /// The second leg's far end.
        end_b: Vec2,
    },
}

impl Piece {
    /// The piece's corners, counter-clockwise (`piece_polygon` of `seoul_stadium_geom.py`).
    #[must_use]
    pub fn polygon(&self) -> Vec<Vec2> {
        match *self {
            Self::Box { x0, y0, x1, y1 } => {
                vec![
                    Vec2::new(x0, y0),
                    Vec2::new(x1, y0),
                    Vec2::new(x1, y1),
                    Vec2::new(x0, y1),
                ]
            }
            Self::Tri { corner, end_a, end_b } => ccw(&[corner, end_a, end_b]),
        }
    }
}

/// The pieces' total area (`pieces_area` of `seoul_stadium_geom.py`).
#[must_use]
pub fn pieces_area(pieces: &[Piece]) -> f64 {
    pieces.iter().map(|p| area(&p.polygon())).sum()
}

/// The right triangle between a slanted side (`x0` at `y0` to `x1` at `y1`) and the upright line `edge_x` (the common
/// span's end on that side, `x0` or `x1`), or `None` when the side is upright.
fn side_triangle(y0: f64, y1: f64, x0: f64, x1: f64, edge_x: f64) -> Option<Piece> {
    if (x1 - x0).abs() < LENGTH_EPS {
        return None;
    }
    #[allow(clippy::float_cmp)]
    let ends_at_x1 = edge_x == x1;
    Some(if ends_at_x1 {
        Piece::Tri {
            corner: Vec2::new(x1, y0),
            end_a: Vec2::new(x0, y0),
            end_b: Vec2::new(x1, y1),
        }
    } else {
        Piece::Tri {
            corner: Vec2::new(x0, y1),
            end_a: Vec2::new(x1, y1),
            end_b: Vec2::new(x0, y0),
        }
    })
}

/// A triangle as right triangles: itself when it has a right angle, else the two halves either side of the altitude
/// onto its longest side.
fn right_split(a: Vec2, b: Vec2, c: Vec2) -> Vec<Piece> {
    let mut sides = [(a, b, c), (b, c, a), (c, a, b)].map(|(p, q, r)| ((q - p).length(), p, q, r));
    sides.sort_by(|s, t| s.0.total_cmp(&t.0));
    let (len, p, q, r) = sides[2];
    let t = (r - p).dot(q - p) / (len * len);
    let foot = p.lerp(q, t);
    if (r - foot).length() < LENGTH_EPS {
        return vec![Piece::Tri {
            corner: r,
            end_a: p,
            end_b: q,
        }];
    }
    [p, q]
        .into_iter()
        .filter(|end| (*end - foot).length() >= LENGTH_EPS)
        .map(|end| Piece::Tri {
            corner: foot,
            end_a: end,
            end_b: r,
        })
        .collect()
}

/// A trapezoid with no common span as oblique right triangles.
fn oblique_pieces(t: &Trapezoid) -> Vec<Piece> {
    let [bl, br, tr, tl] = t.polygon();
    let halves = if (tr - bl).length() <= (tl - br).length() {
        [(bl, br, tr), (bl, tr, tl)]
    } else {
        [(bl, br, tl), (br, tr, tl)]
    };
    halves
        .into_iter()
        .filter(|(a, b, c)| area(&[*a, *b, *c]) >= AREA_EPS)
        .flat_map(|(a, b, c)| right_split(a, b, c))
        .collect()
}

/// Boxes and right triangles that tile the trapezoid exactly (module doc).
#[must_use]
pub fn trapezoid_pieces(t: &Trapezoid) -> Vec<Piece> {
    let (a, b) = (t.xl0.max(t.xl1), t.xr0.min(t.xr1));
    if b < a - LENGTH_EPS {
        return oblique_pieces(t);
    }
    let mut pieces = Vec::with_capacity(3);
    if b - a >= LENGTH_EPS {
        pieces.push(Piece::Box {
            x0: a,
            y0: t.y0,
            x1: b,
            y1: t.y1,
        });
    }
    pieces.extend(side_triangle(t.y0, t.y1, t.xl0, t.xl1, a));
    pieces.extend(side_triangle(t.y0, t.y1, t.xr0, t.xr1, b));
    pieces
}
