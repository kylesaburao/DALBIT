//! The solids a trim piece is: a roll lying on a seat and a bar hanging from one, each sunk [`SEAT`] into the piece it
//! sits on so the two join whatever the coplanar set-back or a layer's step moved.

use geom::Vec3;
use seoul_core::rows::Shape;

use super::eave::Seat;
use crate::lower::limits::MIN_THICKNESS;
use crate::lower::solid::Solid;

/// How far a trim piece is sunk into the piece it sits on: half the lowering's thinnest part, so it is joined to a
/// plate shell's plate and never through it.
pub const SEAT: f64 = MIN_THICKNESS / 2.0;

/// The axes of a piece along `seat`: `u` along it, `w` its normal made square to `u`, `v = w x u`; `None` when the
/// seat has no length or its normal runs along it.
fn axes(seat: &Seat) -> Option<[Vec3; 3]> {
    let u = (seat.b - seat.a).normalise().ok()?;
    let w = (seat.normal - u * seat.normal.dot(u)).normalise().ok()?;
    Some([u, w.cross(u), w])
}

/// A roll of diameter `dia` lying along `seat`, sunk [`SEAT`] into it.
pub fn roll(seat: &Seat, dia: f64) -> Option<Solid> {
    let axes = axes(seat)?;
    Some(Solid {
        shape: Shape::Cyl,
        centre: seat.a.lerp(seat.b, 0.5) + axes[2] * (dia / 2.0 - SEAT),
        axes,
        size: [seat.len(), dia, dia],
    })
}

/// A bar `width` wide standing `depth` out of `seat` along it, sunk [`SEAT`] into it.
pub fn bar(seat: &Seat, width: f64, depth: f64) -> Option<Solid> {
    let axes = axes(seat)?;
    Some(Solid {
        shape: Shape::Box,
        centre: seat.a.lerp(seat.b, 0.5) + axes[2] * ((depth - SEAT) / 2.0),
        axes,
        size: [seat.len(), width, depth + SEAT],
    })
}
