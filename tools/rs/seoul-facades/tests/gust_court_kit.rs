//! Kit.Updraft's court keys (`CourtBlock`, `CourtOffset`) copy J's block and outline offset, whose home is
//! `src/study/gust/blocks.rs` (`BLOCKS[2]`'s `w` and `d`, `JUNCTION_INSET`). This test reads both files' text and fails
//! when the two drift.
//!
//! Run: `cargo test -p seoul-facades --test gust_court_kit` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

/// J's index in `BLOCKS` (the third block, the study's block 2).
const J_BLOCK: usize = 2;

const BLOCKS_RS: &str = "tools/rs/seoul-facades/src/study/gust/blocks.rs";
const KIT_LUAU: &str = "studio/build/Kit.luau";

/// The repo root, three levels above this crate.
fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn read(rel: &str) -> String {
    fs::read_to_string(root().join(rel)).unwrap_or_else(|e| panic!("reading {rel}: {e}"))
}

/// The number after `prefix` on the first line of `text` that contains it, up to a `,` or `;`.
fn number_after(text: &str, prefix: &str, file: &str) -> f64 {
    let line = text
        .lines()
        .find(|l| l.contains(prefix))
        .unwrap_or_else(|| panic!("{file} has no line with `{prefix}`"));
    let rest = line[line.find(prefix).unwrap() + prefix.len()..].trim_start();
    let end = rest.find([',', ';', ' ']).unwrap_or(rest.len());
    rest[..end]
        .trim()
        .parse()
        .unwrap_or_else(|_| panic!("{file}: `{prefix}` is not followed by a number: {line}"))
}

#[test]
fn kit_court_keys_match_the_gust_blocks() {
    let rs = read(BLOCKS_RS);
    let blocks = &rs[rs.find("BLOCKS:").expect("BLOCKS in blocks.rs")..];
    let j = blocks
        .split("Block {")
        .nth(J_BLOCK + 1)
        .expect("J's Block entry in blocks.rs");
    let w = number_after(j, "w: ", BLOCKS_RS);
    let d = number_after(j, "d: ", BLOCKS_RS);
    let inset = number_after(&rs, "JUNCTION_INSET: f64 = ", BLOCKS_RS).abs();

    let kit = read(KIT_LUAU);
    let block = &kit[kit.find("CourtBlock = {").expect("CourtBlock in Kit.luau") + "CourtBlock = {".len()..];
    let kw = number_after(block, "", KIT_LUAU);
    let kd = number_after(&block[block.find(',').unwrap() + 1..], "", KIT_LUAU);
    let koff = number_after(&kit, "CourtOffset = ", KIT_LUAU);

    assert_eq!(
        (kw, kd, koff),
        (w, d, inset),
        "{KIT_LUAU} Kit.Updraft CourtBlock/CourtOffset drifted from {BLOCKS_RS} (J's block w, d and JUNCTION_INSET)"
    );
}
