//! The committed HudIconShapes.luau is a fresh generation from the committed spec (the binary's `--check`, run
//! offline): fails when the spec, the generator or the file changed without the others following.
#![allow(clippy::unwrap_used)]

use std::fs;
use std::path::Path;

/// The repo root, from this crate's folder (tools/rs/hudicons).
fn repo() -> &'static Path {
    Path::new(env!("CARGO_MANIFEST_DIR")).ancestors().nth(3).unwrap()
}

#[test]
fn the_committed_file_matches_a_fresh_generation() {
    let generated = hudicons::generate_repo(repo()).unwrap();
    let committed = fs::read_to_string(hudicons::out_path(repo())).unwrap();
    assert!(
        committed == generated.text,
        "{} differs from a fresh generation",
        hudicons::OUT
    );
}

#[test]
fn every_glyph_has_a_shape_on_the_grid() {
    let generated = hudicons::generate_repo(repo()).unwrap();
    for (name, s) in &generated.shapes {
        assert!(
            !(s.rings.is_empty() && s.rects.is_empty() && s.lines.is_empty() && s.dots.is_empty()),
            "{name}"
        );
    }
}
