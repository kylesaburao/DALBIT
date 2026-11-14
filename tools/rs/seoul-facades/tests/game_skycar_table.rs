//! The sky car bays' table (`game::skycar::table`, `data/skycar_pieces.json`): it parses, names the accepted page's
//! model at 8d60b07da, each bay holds three pads, and its parts count as the page counts them: 816 new parts for
//! MOONLIGHT's pad set U with the 36-tall lobby and 297 for the Sky Garden's ledge deck (the page's own totals, which
//! `oracle/skycar_bays.js` prints as it writes the file). Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar_table` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use seoul_facades::game::skycar::table::{PADS, table};

/// The page's totals for the accepted options (module doc).
const MOONLIGHT_PARTS: u32 = 816;
/// See [`MOONLIGHT_PARTS`].
const SKY_GARDEN_PARTS: u32 = 297;
/// The accepted page's commit (brief 68 items 77 to 80, its stools as item 93 moves them).
const ACCEPTED: &str = "8d60b07da";

#[test]
fn the_table_is_the_accepted_pages_model() {
    let t = table().unwrap();
    assert!(t.source.contains(ACCEPTED), "{}", t.source);
    for (bay, parts) in [(&t.moonlight, MOONLIGHT_PARTS), (&t.sky_garden, SKY_GARDEN_PARTS)] {
        assert_eq!(bay.opt.pads.len(), PADS);
        assert_eq!(
            bay.parts.iter().map(|p| p.count).sum::<u32>(),
            parts,
            "{}",
            bay.opt.name
        );
    }
}
