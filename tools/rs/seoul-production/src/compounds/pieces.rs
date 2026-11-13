//! A box cut round a hole and the lines on its top edges (`_pieces`, `_edge_lines`,
//! `seoul_production_compounds.py:374-392`): the pad, the plinth, the cap and the landings.

use geom::Vec3;
use geom::pymath::hypot_312;
use seoul_core::facts::peers::RigBox;
use seoul_core::rows::{Ref, Shape};

use crate::compounds::detail::{Mat, QUARTER, part};
use crate::compounds::plan::{Rect, edges, frame, split};
use crate::compounds::writer::{Local, Look, Writer};
use crate::error::Result;

/// `_pieces`: the box less the hole as structural pieces, the largest the member's own part, the rest its pieces.
pub fn pieces(w: &mut Writer, b: &RigBox, hole: Option<Rect>, mat: Mat, model: &Ref) -> Result<()> {
    let mut list = split(b, hole);
    list.sort_by(|p, q| (-p[2] * p[3]).total_cmp(&(-q[2] * q[3])));
    let f = frame(b);
    for (i, [cu, cv, su, sv]) in list.into_iter().enumerate() {
        let look = if i == 0 {
            Look::of(&b.id, mat)
        } else {
            Look::detail(&b.id, part::PIECE, mat, false)
        };
        w.local(
            look,
            model,
            Shape::Box,
            Local::at(f, cu, cv, b.c.z),
            Vec3::new(su, sv, b.s.z),
        )?;
    }
    Ok(())
}

/// A line along a box's top edges.
#[derive(Clone, Copy, Debug)]
pub struct EdgeLine<'a> {
    /// The source id.
    pub id: &'a str,
    /// The detail.
    pub detail: &'a str,
    /// The material.
    pub mat: Mat,
    /// Width and height.
    pub size: [f64; 2],
    /// The height it stands on.
    pub z_base: f64,
}

/// `_edge_lines`: a line along each of the box's top edges less the hole, standing on `z_base`, inset half its width
/// (decor but a kick plate).
pub fn edge_lines(w: &mut Writer, b: &RigBox, hole: Option<Rect>, line: EdgeLine<'_>, model: &Ref) -> Result<()> {
    let f = frame(b);
    let [width, height] = line.size;
    let decor = line.detail != part::KICK;
    for e in edges(b, hole) {
        let [u0, v0, u1, v1] = e.ends;
        let (nu, nv) = e.normal;
        let off = width / 2.0;
        let (u, v) = ((u0 + u1) / 2.0 + nu * off, (v0 + v1) / 2.0 + nv * off);
        let length = hypot_312(u1 - u0, v1 - v0);
        let yaw_off = if nv == 0.0 { QUARTER } else { 0.0 };
        let at = Local::at(f, u, v, line.z_base + height / 2.0).yawed(yaw_off);
        let look = Look::detail(line.id, line.detail, line.mat, decor);
        w.local(look, model, Shape::Box, at, Vec3::new(length, width, height))?;
    }
    Ok(())
}
