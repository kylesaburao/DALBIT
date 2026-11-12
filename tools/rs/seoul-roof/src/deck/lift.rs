//! A board's lift and its cap (design row C7, decision 13): one placement.
//!
//! - The lift ([`lift`]): the most any `structure`, `lattice` or `node` keep-out its fitted pieces meet past `PEN_TOL`
//!   stands over a piece's underside inside the piece's footprint along the board's normal (`crate::rise`), so a thin
//!   pad seats the board on its top; no pad cap. The run's lifts are then evened (`deck::joints::even`).
//! - The cap ([`cap`]): the board's top stays under every `skin-inner` keep-out over its footprint (the keep-out already
//!   holds `COPLANAR_SET`): it is thinned by how far its top stands over the keep-out's lowest point inside the
//!   footprint (`rise` along the reversed normal).
//!
//! A lifted board is thinner by its lift, down to `LIFT_THIN_MIN` of its thickness; a board the cap would thin under
//! that, or whose lifted region holds nothing, can't fit and is lost at source (`deck-board-lost`).

use geom::{Aabb3, Solid, Vec3};
use keepout::{KeepOutClass, KeepOutSource, clash_prepared};

use crate::error::RoofError;
use crate::joint::mitre::Shape;
use crate::rise::rise;

/// A laid piece's solid: the wedge or the box its shape lies in.
pub fn solid_of(shape: &Shape, wedge: bool) -> Result<Solid, RoofError> {
    Ok(if wedge {
        shape.wedge_solid()?
    } else {
        shape.block_solid()?
    })
}

/// The box holding every piece's solid; `None` for none.
fn reach(solids: &[Solid]) -> Result<Option<Aabb3>, RoofError> {
    let mut out: Option<Aabb3> = None;
    for s in solids {
        let b = s.aabb()?;
        out = Some(out.map_or(b, |a| a.union(&b)));
    }
    Ok(out)
}

/// How far the board must lift off what its pieces (`solids`, laid at its fit) meet past `pen_tol` among `classes`
/// (module doc): the most a met keep-out stands over a piece's underside along `n`.
pub fn lift<S: KeepOutSource + ?Sized>(
    solids: &[Solid],
    n: Vec3,
    source: &S,
    classes: &[KeepOutClass],
    pen_tol: f64,
) -> Result<f64, RoofError> {
    let Some(region) = reach(solids)? else {
        return Ok(0.0);
    };
    let hits = source.near(&region, classes)?;
    let mut most: f64 = 0.0;
    for s in solids {
        let mine = geom::Prepared::new(s)?;
        for h in &hits {
            if clash_prepared(&mine, &*h.prepare()?, pen_tol)? {
                most = most.max(rise(s, n, h.keep_out.solid())?);
            }
        }
    }
    Ok(most)
}

/// How far the board's top (its pieces `solids`) stands over the lowest point of any `skin-inner` keep-out inside a
/// piece's footprint along `n` (module doc); 0 when none comes under its top.
pub fn cap<S: KeepOutSource + ?Sized>(
    solids: &[Solid],
    n: Vec3,
    source: &S,
    classes: &[KeepOutClass],
) -> Result<f64, RoofError> {
    let Some(region) = reach(solids)? else {
        return Ok(0.0);
    };
    let hits = source.near(&region, classes)?;
    let mut most: f64 = 0.0;
    for s in solids {
        for h in &hits {
            most = most.max(rise(s, n * -1.0, h.keep_out.solid())?);
        }
    }
    Ok(most)
}
