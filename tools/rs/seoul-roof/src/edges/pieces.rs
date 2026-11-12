//! The edges' plan pieces as rows (`seoul_roof_edges._piece_rows` and `seoul_roof_edges_return.cut_rows`): a convex
//! plan polygon over a depth as boxes and wedges, by the strip fill.

use geom::pymath::degrees;
use geom::{Vec2, Vec3};
use poly::eps::LENGTH_EPS;
use poly::pieces::{Piece, trapezoid_pieces};
use poly::strip::strip_fill_parts;
use seoul_core::consts::RoofDims;
use seoul_core::rows::value::Shape as RowShape;
use seoul_core::rows::writer::{ElementWriter, PartSpec};

use crate::edges::consts::EdgeKit;
use crate::edges::emit::{At, locked, palette, wedge_row};
use crate::edges::error::{EdgesError, Result};
use crate::edges::frames::{BeamEnd, Cut, Wedge};
use crate::edges::vecs::{dist, left, unit2};
use crate::names::rows::{GROUP, component};

/// `_piece_rows`: a convex plan polygon extruded z0..z1 as boxes and wedges, the strip fill in the frame of its first
/// side; a wedge with a leg under `COPLANAR_TOL` is left out.
pub(crate) fn piece_rows(
    w: &mut ElementWriter,
    at: &At,
    comp: &str,
    poly: &[Vec2],
    z: (f64, f64),
    finish: &str,
    kit: &EdgeKit,
) -> Result<()> {
    let (z0, z1) = z;
    let (Some(&o), Some(&p1)) = (poly.first(), poly.get(1)) else {
        return Err(EdgesError::ZeroLength("a piece"));
    };
    let d = unit2(p1 - o, "a piece's first side")?;
    let n = left(d);
    let yaw = degrees(d.y.atan2(d.x));
    let world = |p: Vec2| {
        Vec3::new(
            o.x + d.x * p.x + n.x * p.y,
            o.y + d.y * p.x + n.y * p.y,
            (z0 + z1) / 2.0,
        )
    };
    let local: Vec<Vec2> = poly
        .iter()
        .map(|v| {
            Vec2::new(
                (v.x - o.x) * d.x + (v.y - o.y) * d.y,
                (v.x - o.x) * n.x + (v.y - o.y) * n.y,
            )
        })
        .collect();
    let flags = locked();
    let meta = w.meta(&at.sid, GROUP, comp, &at.name)?;
    for trap in strip_fill_parts(&local, None, &[], LENGTH_EPS)?.kept {
        for pc in trapezoid_pieces(&trap) {
            match pc {
                Piece::Box { x0, y0, x1, y1 } => {
                    w.part(&PartSpec {
                        shape: RowShape::Box,
                        centre: world(Vec2::new((x0 + x1) / 2.0, (y0 + y1) / 2.0)),
                        size: Vec3::new(x1 - x0, y1 - y0, z1 - z0),
                        angles: [yaw, 0.0, 0.0],
                        finish,
                        meta,
                        flags: &flags,
                        model: at.model.clone(),
                    })?;
                }
                Piece::Tri { corner, end_a, end_b } => {
                    let (r, a, b) = (world(corner), world(end_a), world(end_b));
                    if dist(r, a).min(dist(r, b)) >= kit.coplanar_tol {
                        let wd = Wedge {
                            r,
                            u: a,
                            f: b,
                            thick: z1 - z0,
                        };
                        wedge_row(w, at, comp, &wd, finish, &flags)?;
                    }
                }
            }
        }
    }
    Ok(())
}

/// `cut_rows`: a skew-cut end's plate and oak fill, each its plan polygon (CCW) over the beam's depth.
pub(crate) fn cut_rows(w: &mut ElementWriter, at: &At, e: &BeamEnd, cut: &Cut, kit: &EdgeKit) -> Result<()> {
    let h = RoofDims::EDGE_H;
    let z = (e.face.z - h / 2.0, e.face.z + h / 2.0);
    for (poly, comp, finish) in [
        (cut.plate.as_slice(), component::END_PLATE, palette(RoofDims::BRONZE)),
        (
            cut.fill_kept(kit.coplanar_set),
            component::END_FILL,
            palette(RoofDims::OAK),
        ),
    ] {
        if poly.is_empty() {
            continue;
        }
        let ccw = if poly::polygon::signed_area(poly) > 0.0 {
            poly.to_vec()
        } else {
            poly.iter().rev().copied().collect()
        };
        piece_rows(w, at, comp, &ccw, z, &finish, kit)?;
    }
    Ok(())
}
