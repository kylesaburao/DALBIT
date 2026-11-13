//! Where a court meets its walk across a slant ([`walk_edge`]): the court's parts end square, a joint off the walk's
//! nearest point across the span, so where the walk crosses the court at a slant (NEEDLE's walk round its fin feet) a
//! wedge between each part's end and the walk is left. The band the walk crosses, the court's span wide, is paved to
//! the walk's edge: fitted round each walk strip grown by a joint ([`clip_fit`], each cut within a joint of the strip),
//! each piece a slab on its bed, flush, as the court's paving. A walk square across the court leaves nothing to pave.

use geom::Vec2;
use geom::pymath::degrees;
use poly::Rect;
use poly::fit::clip_fit;

use crate::error::SiteError;
use crate::facts::Surface;
use crate::fills::entrance_court::axis::Court;
use crate::fills::out::{Course, Out};
use crate::fills::path::Paving;
use crate::names::rows::finish::{F_BED, F_SLAB};
use crate::names::rows::{family, role};

/// The band the walk crosses (`c.walk`, from the court's start), the span wide, fitted round the walk's `strips` into
/// `o` under the Meta placement `name`: the pieces laid.
pub fn walk_edge(o: &mut Out, pv: &Paving, c: &Court, strips: &[Vec<Vec2>], name: &str) -> Result<usize, SiteError> {
    let (t0, t1) = (c.walk.0.max(c.face), c.walk.1);
    if t1 - t0 < pv.min_piece {
        return Ok(0);
    }
    let (s0, s1) = c.span;
    let n = c.axis.n;
    let band = Rect::new(
        c.axis.world((s0 + s1) / 2.0, (t0 + t1) / 2.0),
        (t1 - t0) / 2.0,
        (s1 - s0) / 2.0,
        degrees(n.y.atan2(n.x)),
    );
    let polys: Vec<&[Vec2]> = strips.iter().map(Vec::as_slice).collect();
    let pieces = clip_fit(&band, &polys, pv.joint, pv.joint, pv.min_piece);
    let meta = o.house_meta(role::PATH, name)?;
    for q in &pieces {
        o.part(
            q,
            &Course::new(pv.road_z, -pv.tile_t, F_BED, family::PATHS, meta).base(),
        )?;
        o.part(
            q,
            &Course::new(-pv.tile_t, 0.0, F_SLAB, family::PATHS, meta).surface(Surface::Pave),
        )?;
    }
    Ok(pieces.len())
}
