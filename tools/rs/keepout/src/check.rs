//! The assertion checks use: [`violations`], the keep-outs a placed solid clashes with. Since placement clears
//! keep-outs by construction, a violation is an assertion that should never fire, never the search for where to fix
//! (`docs/ops/rules.md` "Construction architecture" point 1). It is local (point 3): only the keep-outs a source finds
//! near the solid are tested.

use geom::Solid;
use geom::gjk::{Proximity, proximity};
use graph::NodeId;

use crate::error::Result;
use crate::keepout::KeepOut;
use crate::name::KeepOutClass;
use crate::place::{check_tol, clash};
use crate::registry::{KeepOutSource, require_classes};

/// A keep-out a solid clashes with: which keep-out (its owner, class and clearance are on it), its index among its
/// owner's keep-outs, and how the two stand by `geom::gjk::proximity` (the penetration, with whether its depth is exact,
/// or the least distance when only a conservative stand-in met).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Violation<'a> {
    /// The keep-out.
    pub keep_out: &'a KeepOut,
    /// Its index among its owner's keep-outs.
    pub index: usize,
    /// How the solid and the keep-out stand.
    pub proximity: Proximity,
}

/// The keep-outs of `classes` that `solid` [`crate::clash`]es with at `tol`, in key order, skipping those `owner`
/// (the solid's own element) owns. An error when `classes` is empty, `tol` is out of range or the geometry fails.
pub fn violations<'a, S: KeepOutSource + ?Sized>(
    solid: &Solid,
    owner: &NodeId,
    source: &'a S,
    classes: &[KeepOutClass],
    tol: f64,
) -> Result<Vec<Violation<'a>>> {
    require_classes("violations", classes)?;
    check_tol("violations", tol)?;
    let mut out = Vec::new();
    for hit in source.near(&solid.aabb()?, classes)? {
        if hit.keep_out.owner() == owner || !clash(solid, hit.keep_out.solid(), tol)? {
            continue;
        }
        out.push(Violation {
            keep_out: hit.keep_out,
            index: hit.index,
            proximity: proximity(solid, hit.keep_out.solid())?,
        });
    }
    Ok(out)
}
