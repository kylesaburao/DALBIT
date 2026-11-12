//! Which of the study's `line` pieces play with the show (brief 60 item 14), by their tags. Html lines are the spec's
//! at main eeda0bd9d, the sites wave 1's builders tag their pieces with.
//!
//! **Eave lines:** the lip ring (`lipProf`) over each eave whose corners lift:
//! - `band`'s lip (line 353), on every band: GUST's four (598), NEEDLE's pagoda tiers (766) and crown tiers (775), SKY
//!   GATE's two segment bands (897) and the lintel's (908);
//! - the collar's lip (line 458), on each tower's collar;
//! - GUST's junction roof lip (line 614), the band-like eave over the junction storey.
//!
//! **Chamfer lines:** the `vline`s up the chamfers:
//! - GUST's, two on each chamfer of every tier (line 550);
//! - NEEDLE's, two on each chamfer of every course ("light lines on the corner piers", line 666);
//! - SKY GATE's, one up each corner mass, the leg ends' included (line 863, "solid concrete corner masses and leg
//!   ends, a light line up each").
//!
//! **Steady** (every other `line` piece): GUST's tier eave lines (544), core lines (562), the junction floor's line
//! (620) and X lines (629, 630); the collar's X lines, end-pier and jamb lines and head lines (459 to 504); NEEDLE's fin
//! and drip lines (695, 696, 701, 741, 742) and keel lines (712); SKY GATE's terrace edges (820), lift-stop lines (851,
//! 857), bay lines (867) and the opening's outline (906); the park's lines (945 to 989).

use super::ShowRole;
use crate::names::{Builder, Helper, Mat};
use crate::study::PieceTag;

/// GUST's junction roof lip: `T.ring('line', R3, JT - 2, lipProf(14, 10, 12, 10), 80)` (html line 614).
const JUNCTION_LIP: (Builder, u32) = (Builder::Gust, 614);

/// The chamfer lines' `vline` calls, by builder and html line: GUST's tier lines on a chamfer (550), NEEDLE's on the
/// corner piers (666), SKY GATE's on the corner masses and leg ends (863).
const CHAMFER_LINES: [(Builder, u32); 3] = [(Builder::Gust, 550), (Builder::Needle, 666), (Builder::Gate, 863)];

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
