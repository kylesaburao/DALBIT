//! T6: rafter ends under GUST's junction roof eave, in the eave's own finish. Each is a bar hanging from the eave's
//! underside, running out across it and ending under the back of the eave's lip (which the show plays: the rafter
//! ends stay under the eave, behind it), one per about [`PITCH`] along every segment of the ring, flat run and lifted
//! sweep alike, seated on the segment's own underside plate (`eave`). A rafter end that would come within
//! `lane::CLEAR` of a row of another finish (by the solids' exact separation, `lane::Blockers::clear_of`) or of a
//! stop's volume is left out.

use super::eave::{Lane, Side, edges, rings, seats, stations};
use super::lane::Blockers;
use super::names::{Item, JUNCTION_EAVE, JUNCTION_LIP};
use super::rows::finish_of;
use super::solids::{SEAT, bar};
use super::{FLAGS, span};
use crate::game::layers::DetailLayer;
use crate::game::{DetailInputs, DetailPart};
use crate::lower::limits::EPS;
use crate::lower::solid::Solid;
use crate::names::Mat;

/// The rafter ends' spacing along the eave, studs (the brief's T6: one per about 8 studs).
pub const PITCH: f64 = 8.0;
/// A rafter end's width along the eave, studs.
pub const WIDTH: f64 = 2.4;
/// How far it hangs below the eave's underside, studs.
pub const DEPTH: f64 = 2.0;
/// Its length across the eave, back from the lip, studs: the part of a rafter seen under the eave's edge.
pub const LEN: f64 = 8.0;
/// The shortest rafter end: as long as it is wide.
pub const MIN_LEN: f64 = WIDTH;
/// The lip's back bottom corner in its section (`lipProf`'s first point), which lies on the eave's top.
const LIP_BACK: usize = 0;

/// The rafter ends of the inputs' tower.
pub fn rafters(inputs: &DetailInputs<'_>) -> Vec<DetailPart> {
    let ring = |mat, site| rings(&inputs.t.prims, inputs.place, mat, site).into_iter().next();
    let (Some(eave), Some(lip)) = (ring(Mat::Giwa, JUNCTION_EAVE), ring(Mat::Line, JUNCTION_LIP)) else {
        return Vec::new();
    };
    let Some(finish) = eave.first().and_then(|seg| finish_of(inputs, &seg.tag)) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    // The lip's ring is swept round the same outline with the same samples: its segments pair with the eave's.
    for ((seg, lip), edge) in eave.iter().zip(&lip).zip(edges(&eave, Side::Under)) {
        let face = seg.face(Side::Under);
        let Some(lane) = Lane::of(&face) else {
            continue;
        };
        let plates = lane.plates(&face);
        let corners = face.quad.map(|p| lane.local(p));
        let across = span(corners.iter().map(|p| p.y));
        let up = span(corners.iter().map(|p| p.z));
        let within = [[0.0, lane.len], across, [up[0] - DEPTH, up[1] + SEAT]];
        let blockers = Blockers::near(inputs, &lane, &finish, within);
        let back = lip.rows.map(|row| lane.local(row[LIP_BACK]));
        for x in stations(lane.len, PITCH) {
            // The lip's back over this station.
            let run = back[1].x - back[0].x;
            let share = if run.abs() <= EPS { 0.0 } else { (x - back[0].x) / run };
            let tip = back[0].y + (back[1].y - back[0].y) * share;
            let want = [tip - LEN, tip];
            let made = seats(&lane, &plates, x, want);
            if made.is_empty() {
                continue;
            }
            // The station's rafter end, one bar on each plate it crosses, made whole or not at all.
            let bars: Vec<Solid> = made
                .iter()
                .filter(|seat| seat.len() >= MIN_LEN)
                .filter_map(|seat| bar(seat, WIDTH, DEPTH))
                .collect();
            if !bars.iter().all(|b| blockers.clear_of(b, &lane)) {
                continue;
            }
            out.extend(bars.into_iter().map(|solid| DetailPart {
                at: [Item::Rafters.index(), edge, 0],
                solid,
                finish: finish.clone(),
                tag: seg.tag,
                layer: DetailLayer::RafterEnd,
                flags: FLAGS,
                name: None,
            }));
        }
    }
    out
}
