//! The bridges', balconies' and stair's steel fixings, each the finish of the steel it fixes:
//!
//! - **Guard shoes** ([`DetailClass::GuardShoe`]): along each glass guard's foot, on each side where the deck, tread or
//!   landing it stands on runs on past the shoe by the coplanar set (the walking side: the table sets each guard
//!   `GUARD_IN` inside an open edge, no more), a steel shoe `Kit.Detail.SHOE_H` high (MOONLIGHT's own glass balustrade
//!   shoe), as thick as the guard's rail overhangs the glass, so the shoe's face is the rail's plane. It stops the set
//!   short of the guard's ends and of every row in its way (a post, the next guard, a rod), by `strips::cut`.
//! - **Rod plates** ([`DetailClass::RodFoot`], [`DetailClass::RodHead`]): a square plate `Kit.Hall.RodPlate` on each
//!   hanger rod, `Kit.Hall.RodPlateT` thick: at its foot, under the lowest deck, board, landing or tread the rod meets
//!   (beside it or through it), its top on that member's underside, centred on the rod; at its head, its top at the
//!   rod's top, under the rafter, trimmer or beam the rod hangs from ([`ceilings`]), centred on the rod where it fits
//!   within that member's underside the coplanar set inside its edges, else moved in or trimmed to fit (a rod at a
//!   rafter's edge), or centred under the roof slab (the study's row).

use super::{Around, Bounds, Ctx, DetailClass, DetailPart, FACADE, NO_HOST, around, axis_of, near, of_solid, solid_of};
use crate::game::hall::keys::ClassId;
use crate::game::junction::frame as junction_frame;
use crate::game::junction::keys::ClassId as JClass;
use crate::game::junction::table::{self as junction_table, Piece as JPiece};
use crate::game::park::solids::Local;
use crate::game::strips::cut;
use crate::{FacadeError, Result};
use geom::Vec3;
use seoul_core::rows::Shape;

/// The facade's ceiling members a rod hangs from.
const CEILINGS: [JClass; 3] = [JClass::Rafter, JClass::Trimmer, JClass::Beam];
/// What a guard stands on.
const STANDS: [ClassId; 4] = [ClassId::Board, ClassId::Tread, ClassId::Landing, ClassId::Deck];
/// What a rod carries: the member its foot plate is under.
const CARRIED: [ClassId; 4] = [ClassId::Deck, ClassId::Board, ClassId::Landing, ClassId::Tread];
/// J's x, up and z axes.
const X: usize = 0;
const UP: usize = 1;
const Z: usize = 2;
/// A half.
const HALF: f64 = 2.0;

/// The guard shoes and the rod plates (module doc).
pub fn corridor(ctx: &Ctx<'_>) -> Result<Vec<DetailPart>> {
    let mut out = shoes(ctx)?;
    out.extend(rod_plates(ctx)?);
    Ok(out)
}

/// The built rows of `classes` with their bounds.
fn bounds_of(ctx: &Ctx<'_>, classes: &[ClassId]) -> Vec<(usize, Bounds)> {
    ctx.built
        .iter()
        .filter(|(row, _)| classes.contains(&ctx.t.pieces[*row].class))
        .map(|(row, l)| (*row, Bounds::of(l)))
        .collect()
}

/// Whether the footprint of `b` holds the point `(x, z)`, within `tol`.
fn holds(b: &Bounds, x: f64, z: f64, tol: f64) -> bool {
    x >= b.lo[X] - tol && x <= b.hi[X] + tol && z >= b.lo[Z] - tol && z <= b.hi[Z] + tol
}

/// The middle of `b` along J's axis `i`.
fn mid(b: &Bounds, i: usize) -> f64 {
    f64::midpoint(b.lo[i], b.hi[i])
}

/// Every guard's shoes (module doc).
fn shoes(ctx: &Ctx<'_>) -> Result<Vec<DetailPart>> {
    let (tol, set) = (ctx.coplanar.tol, ctx.coplanar.set);
    let finish = ctx.finish(ClassId::Rail)?;
    let stands = bounds_of(ctx, &STANDS);
    let rails = bounds_of(ctx, &[ClassId::Rail]);
    let all = around(ctx);
    let mut out = Vec::new();
    for (row, l) in ctx.of(ClassId::Guard) {
        let g = Bounds::of(l);
        let (cx, cz) = (mid(&g, X), mid(&g, Z));
        let (host, h) = stands
            .iter()
            .find(|(_, b)| (b.hi[UP] - g.lo[UP]).abs() <= tol && holds(b, cx, cz, tol))
            .ok_or(FacadeError::Junction(NO_HOST))?;
        let (_, r) = rails
            .iter()
            .find(|(_, b)| (b.lo[UP] - g.hi[UP]).abs() <= tol && holds(b, cx, cz, tol))
            .ok_or(FacadeError::Junction(NO_HOST))?;
        let thin = if g.hi[X] - g.lo[X] <= g.hi[Z] - g.lo[Z] { X } else { Z };
        let long = X + Z - thin;
        let leg = ((r.hi[thin] - r.lo[thin]) - (g.hi[thin] - g.lo[thin])) / HALF;
        // Each side: the glass's face there and the room the stand leaves past it.
        for (face, room, out_dir) in [
            (g.lo[thin], g.lo[thin] - h.lo[thin], -1.0),
            (g.hi[thin], h.hi[thin] - g.hi[thin], 1.0),
        ] {
            if room + tol < leg + set {
                continue;
            }
            let mut b = Bounds {
                lo: [0.0; 3],
                hi: [0.0; 3],
            };
            (b.lo[thin], b.hi[thin]) = if out_dir > 0.0 {
                (face, face + leg)
            } else {
                (face - leg, face)
            };
            (b.lo[long], b.hi[long]) = (g.lo[long] + set, g.hi[long] - set);
            (b.lo[UP], b.hi[UP]) = (h.hi[UP], h.hi[UP] + ctx.v.shoe_h);
            let shoe = b.local();
            let keeps = near(&all, &b, set, |a: &Around| {
                a.row != Some(*row) && a.row != Some(*host) && a.bounds.hi[UP] > b.lo[UP] + tol
            });
            for piece in cut(&solid_of(&shoe), axis_of(long), leg, &keeps, tol) {
                out.push(DetailPart {
                    class: DetailClass::GuardShoe,
                    hosts: vec![*row, *host],
                    local: of_solid(&piece),
                    finish: finish.clone(),
                });
            }
        }
    }
    Ok(out)
}

/// Every rod's foot and head plates (module doc).
fn rod_plates(ctx: &Ctx<'_>) -> Result<Vec<DetailPart>> {
    let (tol, set) = (ctx.coplanar.tol, ctx.coplanar.set);
    let ceilings = ceilings(ctx)?;
    let finish = ctx.finish(ClassId::Rod)?;
    let carried = bounds_of(ctx, &CARRIED);
    let (side, t) = (ctx.v.rod_plate, ctx.v.rod_plate_t);
    let mut out = Vec::new();
    for (row, l) in ctx.of(ClassId::Rod) {
        let r = Bounds::of(l);
        let (host, h) = carried
            .iter()
            .filter(|(_, b)| {
                [X, Z]
                    .into_iter()
                    .all(|i| b.hi[i].min(r.hi[i]) - b.lo[i].max(r.lo[i]) >= -tol)
                    && b.lo[UP] >= r.lo[UP] - tol
                    && b.lo[UP] < r.hi[UP]
            })
            .min_by(|a, b| a.1.lo[UP].total_cmp(&b.1.lo[UP]))
            .ok_or(FacadeError::Junction(NO_HOST))?;
        let centred = |top: f64| {
            let (cx, cz) = (mid(&r, X), mid(&r, Z));
            Bounds {
                lo: [cx - side / HALF, top - t, cz - side / HALF],
                hi: [cx + side / HALF, top, cz + side / HALF],
            }
        };
        out.push(DetailPart {
            class: DetailClass::RodFoot,
            hosts: vec![*row, *host],
            local: centred(h.lo[UP]).local(),
            finish: finish.clone(),
        });
        let mut head = centred(r.hi[UP]);
        if let Some(c) = head_host(&ceilings, &r, tol) {
            for i in [X, Z] {
                (head.lo[i], head.hi[i]) = fit(mid(&r, i), side, c.lo[i] + set, c.hi[i] - set);
            }
        }
        out.push(DetailPart {
            class: DetailClass::RodHead,
            hosts: vec![*row],
            local: head.local(),
            finish: finish.clone(),
        });
    }
    Ok(out)
}

/// What a rod can hang from in the tables, J's frame: the facade's rafters, trimmers and ceiling beams, and the hall's
/// cross beams. The roof slab, which the balconies' rods reach, is the study's, in neither table.
pub fn ceilings(ctx: &Ctx<'_>) -> Result<Vec<Bounds>> {
    let mut out: Vec<Bounds> = junction_table::table()?
        .built_for(FACADE)?
        .filter(|p| CEILINGS.contains(&p.class))
        .map(|p| Bounds::of(&junction_local(p)))
        .collect();
    out.extend(bounds_of(ctx, &[ClassId::CrossBeam]).into_iter().map(|(_, b)| b));
    Ok(out)
}

/// The ceiling member of `ceilings` whose underside the rod `r`'s top meets, over some of the rod's section.
#[must_use]
pub fn head_host<'a>(ceilings: &'a [Bounds], r: &Bounds, tol: f64) -> Option<&'a Bounds> {
    ceilings
        .iter()
        .find(|c| (c.lo[UP] - r.hi[UP]).abs() <= tol && c.overlaps_plan(r, tol))
}

/// The span `side` long along one axis, centred on `c` where it fits between `lo` and `hi`, else moved in to fit, or
/// trimmed to `lo` to `hi` where it is longer.
fn fit(c: f64, side: f64, lo: f64, hi: f64) -> (f64, f64) {
    if hi - lo <= side {
        return (lo, hi);
    }
    let a = (c - side / HALF).max(lo).min(hi - side);
    (a, a + side)
}

/// A facade table row as a part, J's frame (a round one as its square prism).
#[must_use]
pub fn junction_local(p: &JPiece) -> Local {
    let [along, up, across] = junction_frame::axes(p).map(|a| Vec3::new(a[0], a[1], a[2]));
    let [x, y, z] = p.centre;
    Local {
        shape: Shape::Box,
        centre: Vec3::new(x, y, z),
        axes: [along, up, across],
        size: p.size,
    }
}
