//! A strip's whole cells and their raised tiles (`seoul_roof_skin._cells`): the shingles between head joints on
//! neighbouring rays, each recorded once and raised on its longest plate when the lattice's scatter (`raised`) picks it
//! and no cap or crown lies over it.

use seoul_core::consts::RoofDims;
use seoul_core::consts::skin::RAISED_LIP;

use crate::error::RoofError;
use crate::lattice::lines::raised;
use crate::skin::chain::Spec;
use crate::skin::laying::{Cell, Lay, LayOut};
use crate::skin::part::{PartKind, Tag, plate_box};
use crate::skin::plate::Xz;
use crate::skin::strip::Strip;

/// `_cells(lay, strip, specs)`: the strip's whole cells (between head joints on neighbouring rays), each recorded once
/// and raised on its longest plate when `raised` picks it and no cap lies over it.
pub fn cells(lay: &Lay, out: &mut LayOut, strip: &Strip, specs: &[Spec]) -> Result<(), RoofError> {
    let mut groups: Vec<((i64, i64), Vec<&Spec>)> = Vec::new();
    for s in specs {
        let (Some(ja), Some(jb)) = s.cell else { continue };
        if (ja - jb).abs() != 1 {
            continue;
        }
        match groups.iter_mut().find(|g| g.0 == (ja, jb)) {
            Some(g) => g.1.push(s),
            None => groups.push(((ja, jb), vec![s])),
        }
    }
    let course = strip.tag.course.unwrap_or(0);
    let wmin = lay.rules.wedge_min();
    for ((ja, jb), group) in groups {
        let cell = ja.min(jb);
        let Some(s) = group
            .iter()
            .copied()
            .reduce(|a, b| if b.x1 - b.x0 > a.x1 - a.x0 { b } else { a })
        else {
            continue;
        };
        let picked = raised(
            course,
            cell,
            i64::from(RoofDims::TILE_A),
            i64::from(RoofDims::TILE_B),
            i64::from(RoofDims::TILE_MOD),
        )
        .ok_or(RoofError::Fact("the raised tiles' scatter overflows"))?;
        let lap = if course.rem_euclid(2) == 1 {
            0.0
        } else {
            RoofDims::SHINGLE_LAP
        };
        let inset = s.pl.half_across(RAISED_LIP + lap);
        let (length, half_w) = (s.x1 - s.x0 - 2.0 * RAISED_LIP, s.hz - inset);
        let centre = s.pl.at(Xz::new((s.x0 + s.x1) / 2.0, 0.0));
        let tiled = picked
            && length >= lay.rules.min_plate()
            && 2.0 * half_w >= lay.rules.min_plate()
            && lay.crown.clear(centre.plan(), (length / 2.0).hypot(half_w));
        out.cells.push(Cell {
            lobe: strip.tag.lobe,
            r: geom::pymath::dist(centre.plan(), lay.shell.root),
            picked,
            tiled,
        });
        if tiled {
            let tag = Tag {
                cell: Some(cell),
                ..strip.tag.clone()
            };
            let xs = (s.x0 + RAISED_LIP, s.x1 - RAISED_LIP);
            let t = (
                RoofDims::RAISED_PROUD,
                (RoofDims::SHINGLE_T + RoofDims::RAISED_PROUD) / 2.0,
            );
            out.parts
                .extend(plate_box(PartKind::Raised, &s.pl, xs, (-half_w, half_w), t, &tag, wmin));
        }
    }
    Ok(())
}
