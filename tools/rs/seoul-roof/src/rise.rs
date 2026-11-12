//! `rise` (`seoul_roof_deck_lay.rise`; design decision 5 and rows S5 and C7 of `docs/detail-notes/62/rust-roof.md`):
//! how far a keep-out stands over a piece's underside inside the piece's footprint. The skin lifts its plates by it
//! over `structure` and `lattice`, and the deck its boards over `structure`, `lattice` and `node`, so one rule seats
//! both.
//!
//! The cut is the keep-out's solid bounded by the piece's side faces (those nearer square to its normal than along it,
//! [`SIDE_DOT`]); its highest point along the normal, less the piece's lowest corner along it, is the rise (0 when
//! nothing stands over). The cut's corners are where three of its planes meet inside all the rest
//! ([`geom::solid::hull::from_planes`]), as the Python finds them. A keep-out that isn't a polyhedron (a ball or a
//! capsule) is read as the polyhedron just holding it (`Solid::bounding_polyhedron`), a superset.

use geom::solid::hull::{Plane, from_planes};
use geom::{GeomError, Solid, Vec3};

use crate::error::RoofError;

/// `SIDE_DOT` (`seoul_roof_deck_lay.py:34`), a construction parameter: a piece's face is a side when its normal is
/// nearer square to the piece's normal than along it (each face is exactly one or the other, so any share between
/// holds).
pub const SIDE_DOT: f64 = 0.5;

/// `LIFT_THIN_MIN` (`seoul_roof_deck_base.py:57`): a lifted piece keeps at least this share of its thickness (the
/// deck's boards; the skin clears the lattice by it, row S5).
pub const LIFT_THIN_MIN: f64 = 0.25;

/// How far `keep_out` stands over `piece`'s underside along the normal `n` (normalised here), at its highest point
/// inside the piece's footprint (module doc); 0 when nothing of it stands inside the footprint over the underside.
///
/// # Errors
/// [`RoofError::Geom`] when `n` has no length or isn't finite or either solid has no polyhedron.
pub fn rise(piece: &Solid, n: Vec3, keep_out: &Solid) -> Result<f64, RoofError> {
    let n = n.normalise()?;
    let own = piece.polyhedron()?;
    let under = own.vertices().iter().map(|v| n.dot(*v)).fold(f64::INFINITY, f64::min);
    let other = keep_out.bounding_polyhedron()?;
    let planes: Vec<Plane> = own
        .faces()
        .iter()
        .filter(|f| f.normal.dot(n).abs() < SIDE_DOT)
        .chain(other.faces())
        .map(|f| Plane {
            normal: f.normal,
            offset: f.offset,
        })
        .collect();
    let cut = match from_planes(&planes) {
        Ok(cut) => cut,
        Err(GeomError::Degenerate { .. }) => return Ok(0.0),
        Err(e) => return Err(e.into()),
    };
    let top = cut
        .vertices()
        .iter()
        .map(|v| n.dot(*v))
        .fold(f64::NEG_INFINITY, f64::max);
    Ok((top - under).max(0.0))
}
