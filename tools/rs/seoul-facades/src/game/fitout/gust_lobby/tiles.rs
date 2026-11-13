//! The routes' floor (plan section 5 "Routes"): each route, and the landing before the core door, a tile field of its
//! own element of [`Zone::Routes`], floor finish only (`Detail.FINISH_T` thick on the hall's floor). Across its width
//! as many whole `Plan.PAVING` tiles as fit, between two border strips that take the rest; along its length tiles of
//! `Plan.PAVING` from its start, the last one cut (`Surfaces.luau` `tileField`). Each piece stands `Detail.JOINT`
//! smaller than its span, and each tile takes a tone in `Detail.TILE_TONE` either way. A field leaves out the
//! keep-outs the floor's finish stays out of ([`KeepOuts::floor_holes`]) and the fields laid before it, so no two
//! fields overlap.

use super::frame::{FLOOR, StudyFrame};
use super::layout::{KeepOuts, Rect, Zone};
use super::values::HallValues;
use super::{Rows, SOLID};
use crate::Result;
use crate::game::fitout::Stop;
use crate::lower::finish::finish;
use crate::lower::limits::MIN_THICKNESS;
use crate::lower::row::PartRow;
use crate::names::{ElementId, Mat};
use crate::study::rng::Lcg;
use seoul_core::finishes::FinishKey;

/// Half: a middle.
const HALF: f64 = 0.5;

/// Builds every route's field, then the landing's (the element after the routes'), into `rows`.
pub(super) fn build(rows: &mut Rows, frame: &StudyFrame<'_>, keep: &KeepOuts, v: &HallValues) -> Result<()> {
    let mut holes = keep.floor_holes();
    let fields = keep.routes.iter().map(|r| r.rect).chain(keep.landing);
    for (n, rect) in fields.enumerate() {
        let n = u32::try_from(n).unwrap_or(u32::MAX);
        let id = Stop::Lobby.element(rows.tower(), Zone::Routes.index(), n);
        // Each field's tones come from its own generator, started at its element's index.
        field(rows, frame, id, &rect, &holes, v, Lcg(n))?;
        holes.push(rect);
    }
    Ok(())
}

/// The finishes of a field: the tiles' paving (toned per tile) and the border strips' stone.
struct Finishes {
    /// The tiles'.
    pave: FinishKey,
    /// The border strips'.
    border: FinishKey,
}

/// One field over `rect` into element `id`, less `holes`.
fn field(
    rows: &mut Rows,
    frame: &StudyFrame<'_>,
    id: ElementId,
    rect: &Rect,
    holes: &[Rect],
    v: &HallValues,
    mut rng: Lcg,
) -> Result<()> {
    let tower = rows.tower();
    let fin = Finishes {
        pave: finish(Mat::Pave, tower),
        border: finish(Mat::Stone, tower),
    };
    let along_x = rect.width() >= rect.depth();
    // Work in (along, across): a rect's spans in that order, swapped back for a study rect.
    let (along, across) = if along_x { (rect.x, rect.z) } else { (rect.z, rect.x) };
    let study = |a: [f64; 2], c: [f64; 2]| if along_x { Rect::new(a, c) } else { Rect::new(c, a) };
    let width = across[1] - across[0];
    let whole = (width / v.paving).floor();
    let border = (width - whole * v.paving) * HALF;
    let middle = [across[0] + border, across[1] - border];
    let mut a = along[0];
    while a < along[1] {
        let cell = [a, (a + v.paving).min(along[1])];
        let tone = rng.rnd() * (2 * v.tile_tone + 1) as f64;
        let mut toned = fin.pave.clone();
        toned.tone = Some(tone.floor() as i64 - v.tile_tone);
        let mut c = middle[0];
        while c < middle[1] {
            let tile = study(cell, [c, (c + v.paving).min(middle[1])]);
            pieces(rows, frame, id, &tile, holes, v, &toned)?;
            c += v.paving;
        }
        a += v.paving;
    }
    if border > 0.0 {
        for side in [[across[0], middle[0]], [middle[1], across[1]]] {
            pieces(rows, frame, id, &study(along, side), holes, v, &fin.border)?;
        }
    }
    Ok(())
}

/// The pieces of `span` outside `holes`, each `Detail.JOINT` smaller than its span and `Detail.FINISH_T` thick on the
/// floor. A piece the joint leaves thinner than the part limit is a sliver no part can make, so it is left as joint.
fn pieces(
    rows: &mut Rows,
    frame: &StudyFrame<'_>,
    id: ElementId,
    span: &Rect,
    holes: &[Rect],
    v: &HallValues,
    fin: &FinishKey,
) -> Result<()> {
    let mut parts = vec![*span];
    for hole in holes {
        parts = parts.iter().flat_map(|p| p.minus(hole)).collect();
    }
    for p in parts {
        let inner = p.grown(-v.joint * HALF);
        if inner.width() < MIN_THICKNESS || inner.depth() < MIN_THICKNESS {
            continue;
        }
        let tag = rows.tag(Zone::Routes);
        let solid = frame.study_box(&inner, [FLOOR, FLOOR + v.finish_t]);
        rows.push(id, PartRow::of(&solid, fin, tag)?, SOLID);
    }
    Ok(())
}
