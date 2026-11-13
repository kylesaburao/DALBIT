//! The planted beds' edging ([`DetailClass::BedEdging`]): under each bed edge stone of the table (a 0.1 strip proud of
//! its bed, flush with the bed's side), a stone of its footprint from the bed's foot up to the coplanar set under the
//! edge stone, a hairline joint under it, so the bed's side that shows over the course, the column stone or the floor
//! beside it is stone, not grass: a kerb round the bed. Its top stays off the bed's top, which keeps its plane.
//! The table lays its bed edges round each bed's outside and closes them at the corners (one side's run through, the
//! other's between), so the edging closes there too, and an inner face where a bed is two boxes takes none.
//!
//! An edging is its edge stone's finish and stands on the floor its bed stands on (where a bed is two boxes, an edge
//! stone along both stands on the two, which stand on one floor). It lies inside its bed, which it meets as a stone set
//! into it, its face in the bed's side: it is placed with the table's rows, ranked before the beds, so the bed's side
//! steps back behind it (`super::DetailClass::with_the_rows`).

use super::{Bounds, Ctx, DetailClass, DetailPart, NO_HOST};
use crate::game::hall::keys::ClassId;
use crate::{FacadeError, Result};

/// The classes a bed edge stands on: a planted bed, a corner bed, a lawn.
const BEDS: [ClassId; 3] = [ClassId::Moss, ClassId::CornerBed, ClassId::Lawn];
/// J's x, up and z axes.
const X: usize = 0;
const UP: usize = 1;
const Z: usize = 2;

/// Every bed edge's edging (module doc).
pub fn edging(ctx: &Ctx<'_>) -> Result<Vec<DetailPart>> {
    let tol = ctx.coplanar.tol;
    let finish = ctx.finish(ClassId::BedEdge)?;
    let beds: Vec<(usize, Bounds)> = ctx
        .built
        .iter()
        .filter(|(row, _)| BEDS.contains(&ctx.t.pieces[*row].class))
        .map(|(row, l)| (*row, Bounds::of(l)))
        .collect();
    let mut out = Vec::new();
    for (row, l) in ctx.of(ClassId::BedEdge) {
        let e = Bounds::of(l);
        let under: Vec<&(usize, Bounds)> = beds
            .iter()
            .filter(|(_, b)| (b.hi[UP] - e.lo[UP]).abs() <= tol && b.overlaps_plan(&e, tol))
            .collect();
        let foot = under.first().ok_or(FacadeError::Junction(NO_HOST))?.1.lo[UP];
        let long = if e.hi[X] - e.lo[X] >= e.hi[Z] - e.lo[Z] { X } else { Z };
        let covered: f64 = under
            .iter()
            .map(|(_, b)| b.hi[long].min(e.hi[long]) - b.lo[long].max(e.lo[long]))
            .sum();
        if under.iter().any(|(_, b)| (b.lo[UP] - foot).abs() > tol) || covered < e.hi[long] - e.lo[long] - tol {
            return Err(FacadeError::Junction(NO_HOST));
        }
        let head = e.lo[UP] - ctx.coplanar.set;
        let mut local = *l;
        local.centre.y = f64::midpoint(foot, head);
        local.size[UP] = head - foot;
        let mut hosts: Vec<usize> = under.iter().map(|(bed, _)| *bed).collect();
        hosts.push(*row);
        out.push(DetailPart {
            class: DetailClass::BedEdging,
            hosts,
            local,
            finish: finish.clone(),
        });
    }
    Ok(out)
}
