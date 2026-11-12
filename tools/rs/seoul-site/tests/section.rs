//! The Site's run end to end (package S8a) on the repo: every layer's nodes registered, fed and built, the fills in
//! `FILL_ORDER`, the keep-out tiles feeding the pieces. Run: `cargo test -p seoul-site --test section`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "support/site_run.rs"]
mod site_run;

use seoul_site::names::kinds::{FILL_ORDER, GROVES, PATH_LAMPS, RING_FURNITURE};

#[test]
fn every_layer_builds_and_the_fills_follow_fill_order() {
    let b = site_run::build();
    let kinds: Vec<&str> = b.fills.iter().chain(&b.pieces).map(|id| id.kind()).collect();
    let mut order = kinds.clone();
    order.dedup();
    let want: Vec<&str> = FILL_ORDER.iter().copied().filter(|k| order.contains(k)).collect();
    assert_eq!(order, want);
    assert_eq!(&kinds[kinds.len() - 3..], [RING_FURNITURE, PATH_LAMPS, GROVES]);
    let elements = b.elements().unwrap();
    let parts: usize = elements.iter().map(|(_, e)| e.rows.parts.len()).sum();
    let pieces: usize = elements.iter().map(|(_, e)| e.facts.pieces.len()).sum();
    eprintln!("{} fills, {parts} parts, {pieces} pieces", b.fills.len());
    for (id, e) in &elements {
        eprintln!("  {id}: {} parts, {} pieces", e.rows.parts.len(), e.facts.pieces.len());
    }
    assert!(parts > 0 && pieces > 0);
}
