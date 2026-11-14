//! The sky car bays' table (`game::skycar::table`, `data/skycar_pieces.json`): it parses, its `source` names the bays
//! page on disk (`docs/detail-notes/68/bays/bays.js`) by its git blob id, each bay holds three pads, and its parts count
//! as the page counts them: 816 new parts for MOONLIGHT's pad set U with the 36-tall lobby and 297 for the Sky Garden's
//! ledge deck (the page's own totals, which `oracle/skycar_bays.js` prints as it writes the file). The blob id is
//! SHA-1 over "blob <byte length>\0" and the page's bytes, as `git hash-object` gives it, computed here from the file
//! with no git call, so a rebase leaves it alone and only a change to the page fails it. Run:
//! `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar_table` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use seoul_facades::game::skycar::table::{PADS, table};
use sha1::{Digest, Sha1};
use std::path::Path;

/// The page's totals for the accepted options (module doc).
const MOONLIGHT_PARTS: u32 = 816;
/// See [`MOONLIGHT_PARTS`].
const SKY_GARDEN_PARTS: u32 = 297;
/// The accepted bays page (brief 68 items 77 to 80, its stools as item 93 moves them), from the repo root.
const PAGE: &str = "docs/detail-notes/68/bays/bays.js";

/// The page's git blob id: SHA-1 over "blob <byte length>\0" and its bytes, in lower-case hex.
fn page_blob() -> String {
    let path = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..").join(PAGE);
    let bytes = std::fs::read(&path).unwrap_or_else(|e| panic!("{}: {e}", path.display()));
    let mut sha = Sha1::new();
    sha.update(format!("blob {}\0", bytes.len()).as_bytes());
    sha.update(&bytes);
    sha.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

#[test]
fn the_table_is_the_accepted_pages_model() {
    let t = table().unwrap();
    let blob = page_blob();
    assert!(
        t.source.contains(&format!("{PAGE} blob {blob}:")),
        "{PAGE} is blob {blob}, but data/skycar_pieces.json was made from another page: re-run the oracle \
         (oracle/skycar_bays.js) on the current page. Its source: {}",
        t.source
    );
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
