//! T7: tile ridge rolls on the giwa top of the band nearest a reachable floor: GUST's band under MOONLIGHT's junction
//! and SKY GATE's band under the park. Each roll is a cylinder in the band's giwa lying across the eave, one per about
//! [`PITCH`] along every segment of the ring, flat run and lifted sweep alike, seated on the segment's own top plate
//! (`eave`), in the widest stretch of that top no row of another finish and no stop's volume stands in
//! (`lane`: between the terrace's edge or its hedge and the band's rail), `lane::CLEAR` from both.

use super::eave::{Lane, Seg, Side, base, edges, rings, seats, stations};
use super::lane::Blockers;
use super::names::{GATE_BAND, GUST_BAND, Item, JUNCTION_EAVE};
use super::rows::finish_of;
use super::solids::{SEAT, roll};
use super::{FLAGS, span};
use crate::game::layers::DetailLayer;
use crate::game::{DetailInputs, DetailPart};
use crate::names::Mat;

/// The rolls' spacing along the eave, studs (the plan's T7: one per 8 studs of the outline).
pub const PITCH: f64 = 8.0;
/// A roll's diameter, studs: a tile row that reads from the terrace without hiding the eave.
pub const DIA: f64 = 1.6;
/// The shortest roll: as long as it is thick.
pub const MIN_LEN: f64 = DIA;

/// The band the rolls lie on: of the tower's block or segment bands, the highest below GUST's junction roof (every
/// band on SKY GATE, which has no junction).
fn band(inputs: &DetailInputs<'_>) -> Option<Vec<Seg>> {
    let ring = |site| rings(&inputs.t.prims, inputs.place, Mat::Giwa, site);
    let under = ring(JUNCTION_EAVE)
        .iter()
        .map(|r| base(r))
        .fold(f64::INFINITY, f64::min);
    ring(GUST_BAND)
        .into_iter()
        .chain(ring(GATE_BAND))
        .filter(|r| base(r) < under)
        .max_by(|a, b| base(a).total_cmp(&base(b)))
}

/// The rolls of the inputs' tower.
pub fn rolls(inputs: &DetailInputs<'_>) -> Vec<DetailPart> {
    let Some(ring) = band(inputs) else {
        return Vec::new();
    };
    let Some(finish) = ring.first().and_then(|seg| finish_of(inputs, &seg.tag)) else {
        return Vec::new();
    };
    let mut out = Vec::new();
    for (seg, edge) in ring.iter().zip(edges(&ring, Side::Top)) {
        let face = seg.face(Side::Top);
        let Some(lane) = Lane::of(&face) else {
            continue;
        };
        let plates = lane.plates(&face);
        let corners = face.quad.map(|p| lane.local(p));
        let across = span(corners.iter().map(|p| p.y));
        let up = span(corners.iter().map(|p| p.z));
        let within = [[0.0, lane.len], across, [up[0] - SEAT, up[1] + DIA]];
        let blockers = Blockers::near(inputs, &lane, &finish, within);
        for x in stations(lane.len, PITCH) {
            let whole = seats(&lane, &plates, x, across);
            if whole.is_empty() {
                continue;
            }
            let z = span(whole.iter().flat_map(|s| [s.a.z, s.b.z]).map(|z| z - lane.origin.z));
            let filled = [x - DIA / 2.0, x + DIA / 2.0];
            let Some(free) = blockers.free(filled, across, [z[0] - SEAT, z[1] + DIA]) else {
                continue;
            };
            // A roll on a slope leans its ends: it is drawn in so they stay in the clear stretch.
            for seat in seats(&lane, &plates, x, free).iter().filter_map(|s| s.within(DIA)) {
                if seat.len() < MIN_LEN {
                    continue;
                }
                if let Some(solid) = roll(&seat, DIA) {
                    out.push(DetailPart {
                        at: [Item::Rolls.index(), edge, 0],
                        solid,
                        finish: finish.clone(),
                        tag: seg.tag,
                        layer: DetailLayer::Roll,
                        flags: FLAGS,
                        name: None,
                    });
                }
            }
        }
    }
    out
}
