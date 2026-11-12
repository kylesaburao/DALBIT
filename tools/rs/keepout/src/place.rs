//! Placement against keep-outs by construction (`docs/ops/rules.md` "Construction architecture" points 1 and 6): a
//! piece is cut or chosen so it clears the keep-outs of the classes its rule names, never placed, tested and nudged in
//! rounds.
//!
//! - [`clear_linear`]: a member less the keep-outs along its axis (`geom::cut::cut_linear_prepared` on each near
//!   keep-out's prepared solid: a [`crate::Registry`]'s, or one prepared per call for a plain list).
//! - [`clear_panel`]: a planar piece less the keep-outs' footprints in its plane (`planar::cut_panel`).
//! - [`first_clear`]: the first candidate, in the caller's fixed order, that [`clash`]es with none.
//! - [`clash`] and [`clash_prepared`]: the one overlap predicate placement and checks share; a candidate is prepared
//!   once per call and tested against each near keep-out's prepared solid (a [`crate::Registry`] holds them).
//!
//! Every threshold (the least length or area kept, the touching tolerance) is the caller's parameter, the generator's
//! named constant; this crate invents none. Each answer keeps the keep-outs it was made against ([`Cleared::against`]),
//! so a cut's keep-out indices name their owners.
//!
//! **One tolerance, one meaning.** What placement keeps never [`clash`]es at the same `tol`, so the assertion
//! ([`crate::violations`]) agrees with placement: `cut_linear` keeps pieces that overlap a keep-out by at most `tol` on
//! one SAT axis (its tolerance rule, `geom::cut`), and `cut_panel` shrinks only across the panel's thickness, so
//! [`clear_linear`] and [`clear_panel`] pass `tol` as is.

use std::borrow::Cow;

use geom::cut::{Cut, cut_linear_prepared};
use geom::gjk::{Proximity, proximity_prepared};
use geom::solid::Block;
use geom::{GeomError, Prepared, Solid, overlap_prepared};
use planar::{Panel, PanelCut, cut_panel};

use crate::error::Result;
use crate::name::KeepOutClass;
use crate::registry::{Hit, KeepOutSource, require_classes};

/// A cut and the keep-outs it was made against, in key order; a cut's keep-out index (`planar::Footprint::keepout`)
/// is a position in `against`.
#[derive(Clone, Debug, PartialEq)]
pub struct Cleared<'a, T> {
    /// The cut.
    pub cut: T,
    /// The keep-outs near the piece, of the classes asked, in key order.
    pub against: Vec<Hit<'a>>,
}

/// Whether two solids overlap deeper than `tol` (contact within `tol` is touching, not a clash). Two flat-faced solids
/// (a block, wedge, hull or prism, `Solid::is_exact_polyhedron`) are tested by `geom::sat::overlap`, exact, with its
/// touching tolerance. A pair with a cylinder, ball or capsule is tested by `geom::gjk::proximity`: apart is clear and
/// overlapping clashes when its depth passes `tol` (exact while the round solid's core stays outside the other, and
/// otherwise measured over stand-ins holding the solids, so never less). An error when `tol` is negative or not finite,
/// or the geometry fails.
pub fn clash(a: &Solid, b: &Solid, tol: f64) -> Result<bool> {
    check_tol("keepout::clash", tol)?;
    clash_prepared(&Prepared::new(a)?, &Prepared::new(b)?, tol)
}

/// [`clash`] of two prepared solids (`geom::overlap_prepared` and `geom::gjk::proximity_prepared`, the same answers
/// with nothing rebuilt per call).
pub fn clash_prepared(a: &Prepared, b: &Prepared, tol: f64) -> Result<bool> {
    check_tol("keepout::clash", tol)?;
    if a.solid().is_exact_polyhedron() && b.solid().is_exact_polyhedron() {
        return Ok(overlap_prepared(a, b, tol)?.is_some());
    }
    Ok(match proximity_prepared(a, b)? {
        Proximity::Apart(_) => false,
        Proximity::Overlapping(p) => p.depth > tol,
    })
}

/// An error unless `tol` is finite and at least 0, checked before any keep-out is looked at so a bad tolerance fails
/// even where nothing is near.
pub(crate) fn check_tol(what: &'static str, tol: f64) -> Result<()> {
    if tol.is_finite() && tol >= 0.0 {
        Ok(())
    } else {
        Err(GeomError::InvalidValue { what, value: tol }.into())
    }
}

/// The solids of the hits, in order.
fn solids(hits: &[Hit<'_>]) -> Vec<Solid> {
    hits.iter().map(|h| h.keep_out.solid().clone()).collect()
}

/// The member less every keep-out of `classes` near it, along its axis (`geom::cut::cut_linear_prepared` with `min_len`
/// and `tol`, so no kept piece [`clash`]es at `tol`): its kept pieces, the pieces dropped as shorter than `min_len`, and
/// the keep-outs it was cut against. Each keep-out's solid is the source's prepared one (a registry's), or prepared once
/// for this call (a plain list's). An error when `classes` is empty, a value is out of range or the geometry fails.
pub fn clear_linear<'a, S: KeepOutSource + ?Sized>(
    member: &Block,
    source: &'a S,
    classes: &[KeepOutClass],
    min_len: f64,
    tol: f64,
) -> Result<Cleared<'a, Cut>> {
    let against = source.near(&member.aabb()?, classes)?;
    check_tol("clear_linear", tol)?;
    let prepared = against
        .iter()
        .map(Hit::prepare)
        .collect::<Result<Vec<Cow<'_, Prepared>>>>()?;
    let keepouts: Vec<&Prepared> = prepared.iter().map(AsRef::as_ref).collect();
    let cut = cut_linear_prepared(member, &keepouts, min_len, tol)?;
    Ok(Cleared { cut, against })
}

/// The panel less every keep-out of `classes` near it, in its plane (`planar::cut_panel` with `min_area` and `tol`):
/// its kept pieces, the pieces dropped as smaller than `min_area`, the footprints that cut (their `keepout` a position
/// in [`Cleared::against`]) and the keep-outs it was cut against. An error when `classes` is empty, a value is out of
/// range or the geometry fails.
pub fn clear_panel<'a, S: KeepOutSource + ?Sized>(
    panel: &Panel,
    source: &'a S,
    classes: &[KeepOutClass],
    min_area: f64,
    tol: f64,
) -> Result<Cleared<'a, PanelCut>> {
    let against = source.near(&panel.aabb()?, classes)?;
    let cut = cut_panel(panel, &solids(&against), min_area, tol)?;
    Ok(Cleared { cut, against })
}

/// The index of the first candidate, in the order given, that [`clash`]es with no keep-out of `classes` (at `tol`);
/// `None` when every candidate clashes. Each candidate is prepared once and tested against each near keep-out's
/// prepared solid. An error when `classes` is empty, `tol` is out of range or the geometry fails.
pub fn first_clear<S: KeepOutSource + ?Sized>(
    candidates: &[Solid],
    source: &S,
    classes: &[KeepOutClass],
    tol: f64,
) -> Result<Option<usize>> {
    require_classes("first_clear", classes)?;
    check_tol("first_clear", tol)?;
    'candidates: for (index, candidate) in candidates.iter().enumerate() {
        let prepared = Prepared::new(candidate)?;
        for hit in source.near(prepared.aabb(), classes)? {
            if clash_prepared(&prepared, &*hit.prepare()?, tol)? {
                continue 'candidates;
            }
        }
        return Ok(Some(index));
    }
    Ok(None)
}
