//! The section crates' views of each other's layers agree (design `docs/detail-notes/62/rust-production-stadium.md`
//! section 5). Production and Stadium depend on neither each other nor the Roof, so each names the other sections'
//! kinds it reads with their layers; this test, in the binary that runs them all, holds those copies to the owners'
//! own tables:
//!
//! - every Production kind has one row in Stadium's `FOREIGN`, at Production's own layer;
//! - every Stadium kind Production reads (`ids::stadium::LAYERS`) is at Stadium's own layer;
//! - every Roof kind either names (Production's `ids::roof::LAYERS`, Stadium's `FOREIGN` Roof rows) is at the Roof's
//!   own layer.
//!
//! Each crate has its own `Layer` enum; they are compared by variant name. Run: `cargo test -p seoul --test layers`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fmt::Debug;

use seoul_production::names::ids as production_ids;
use seoul_production::names::kinds as production_kinds;
use seoul_roof::names::{ids as roof_ids, kinds as roof_kinds};
use seoul_stadium::names::{ids as stadium_ids, kinds as stadium_kinds};

/// A layer's variant name, the one thing the crates' `Layer` enums share.
fn name(layer: impl Debug) -> String {
    format!("{layer:?}")
}

#[test]
fn the_section_segments_agree() {
    assert_eq!(stadium_ids::PRODUCTION, production_ids::SECTION);
    assert_eq!(production_ids::STADIUM, stadium_ids::SECTION);
    assert_eq!(stadium_ids::ROOF, roof_ids::SECTION);
    assert_eq!(production_ids::ROOF, roof_ids::SECTION);
}

#[test]
fn stadium_classes_every_production_kind_at_its_own_layer() {
    let mut rows: BTreeMap<&str, Vec<String>> = BTreeMap::new();
    for (section, kind, layer) in stadium_ids::FOREIGN {
        if section == stadium_ids::PRODUCTION {
            rows.entry(kind).or_default().push(name(layer));
        }
    }
    for k in production_kinds::KINDS {
        let found = rows
            .get(k.name)
            .unwrap_or_else(|| panic!("production.{}: no row in Stadium's FOREIGN", k.name));
        assert_eq!(
            found.len(),
            1,
            "production.{}: {} rows in Stadium's FOREIGN",
            k.name,
            found.len()
        );
        assert_eq!(
            found[0],
            name(k.layer),
            "production.{}: Stadium's layer against Production's",
            k.name
        );
    }
    assert_eq!(
        rows.len(),
        production_kinds::KINDS.len(),
        "Stadium's FOREIGN names a Production kind Production lacks"
    );
}

#[test]
fn production_classes_each_stadium_kind_at_its_own_layer() {
    for (kind, layer) in production_ids::stadium::LAYERS {
        let own = stadium_kinds::kind_of(kind).unwrap_or_else(|| panic!("stadium.{kind}: no Stadium kind"));
        assert_eq!(
            name(layer),
            name(own.layer),
            "stadium.{kind}: Production's layer against Stadium's"
        );
    }
}

#[test]
fn every_roof_kind_named_is_at_the_roofs_layer() {
    let stadium_roof = stadium_ids::FOREIGN
        .iter()
        .filter(|(section, _, _)| *section == stadium_ids::ROOF)
        .map(|&(_, kind, layer)| ("Stadium", kind, name(layer)));
    let production_roof = production_ids::roof::LAYERS
        .iter()
        .map(|&(kind, layer)| ("Production", kind, name(layer)));
    let mut count = 0;
    for (reader, kind, layer) in stadium_roof.chain(production_roof) {
        let own = roof_kinds::kind_of(kind).unwrap_or_else(|| panic!("roof.{kind} ({reader}'s): no Roof kind"));
        assert_eq!(
            layer,
            name(own.layer),
            "roof.{kind}: {reader}'s layer against the Roof's"
        );
        count += 1;
    }
    assert!(count > 0, "neither crate names a Roof kind");
}
