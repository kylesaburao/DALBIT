//! Which of the study's `line` pieces play with the show (brief 60 item 14), by their tags. Html lines are the spec's
//! at main b6a96f5a4, the sites wave 1's builders tag their pieces with.
//!
//! **Eave lines:** the lip ring (`lipProf`) over each eave whose corners lift:
//! - `band`'s lip (line 381), on every band: GUST's four (825), NEEDLE's pagoda tiers (994) and crown tiers (1003), SKY
//!   GATE's two segment bands (1126) and the lintel's (1137);
//! - the collar's lip (line 486), on each tower's collar;
//! - GUST's junction roof lip (line 841), the band-like eave over the junction storey.
//!
//! **Chamfer lines:** the `vline`s up the chamfers:
//! - GUST's, two on each chamfer of every tier (line 777);
//! - NEEDLE's, two on each chamfer of every course ("light lines on the corner piers", line 894);
//! - SKY GATE's, one up each corner mass, the leg ends' included (line 1092, "solid concrete corner masses and leg
//!   ends, a light line up each").
//!
//! **Steady** (every other `line` piece): GUST's tier eave lines (771), core lines (789), the junction floor's line
//! (847) and X lines (856, 857); the collar's X lines, end-pier and jamb lines and head lines (487 to 532); NEEDLE's fin
//! and drip lines (923, 924, 929, 969, 970) and keel lines (940); SKY GATE's terrace edges (1049), lift-stop lines (1080,
//! 1086), bay lines (1096) and the opening's outline (1135); the park's lines (1175 to 1219).

use super::ShowRole;
use crate::names::{Builder, Helper, Mat};
use crate::study::PieceTag;
use crate::study::gate::sites as gate;
use crate::study::gust::sites as gust;
use crate::study::needle;

/// GUST's junction roof lip: `T.ring('line', R3, JT - 2, lipProf(14, 10, 12, 10), 80)`.
const JUNCTION_LIP: (Builder, u32) = (Builder::Gust, gust::junction::ROOF_LIP);

/// The chamfer lines' `vline` calls, by builder and html line: GUST's tier lines on a chamfer, NEEDLE's on the corner
/// piers, SKY GATE's on the corner masses and leg ends.
const CHAMFER_LINES: [(Builder, u32); 3] = [
    (Builder::Gust, gust::tier::SLOT_LINES),
    (Builder::Needle, needle::sites::CORNER_LINE),
    (Builder::Gate, gate::frames::MASS_LINE),
];

/// The role a ring segment of `mat` drawn at `tag` plays, or `None` when it stays steady.
pub fn play_of_ring(mat: Mat, tag: &PieceTag) -> Option<ShowRole> {
    let lip = matches!(tag.helper, Helper::Band | Helper::Collar)
        || (tag.helper == Helper::Inline && (tag.builder, tag.site) == JUNCTION_LIP);
    (mat == Mat::Line && lip).then_some(ShowRole::Eave)
}

/// The role a box of `mat` drawn at `tag` plays, or `None` when it stays steady.
pub fn play_of_box(mat: Mat, tag: &PieceTag) -> Option<ShowRole> {
    let chamfer = tag.helper == Helper::Vline && CHAMFER_LINES.contains(&(tag.builder, tag.site));
    (mat == Mat::Line && chamfer).then_some(ShowRole::Chamfer)
}
