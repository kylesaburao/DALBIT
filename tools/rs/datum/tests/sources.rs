//! Source items: one per item and Plan scalar, ids under `datum.`, values that decode to the datum's, and fingerprints
//! that follow exactly what decides each value: a Plan entry's text moves the values derived from it and nothing
//! else, and moving Plan's lines round keeps every fingerprint.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::sync::Arc;

use datum::{
    DESIGNS, Datum, DatumError, DesignName, GROUND_Z, Item, PLATE_KEY, SOURCE_PREFIX, STADIUM_LOW_DEPTH, TOWERS, Tower,
    Z_MAIN_KEY,
};
use graph::{Graph, decode};
use kit::{KIT_ENTRY, Kit, PALETTE_MODULE, PLAN_MODULE};
use serde::de::DeserializeOwned;

/// Kit's text: only the plan.
const KIT: &str = "local Plan = require(script.Parent.Plan)\nlocal Kit = {}\nKit.Plan = Plan\nreturn Kit\n";
/// The palette module (Kit doesn't require it here).
const PALETTE: &str = "return {}\n";
/// The plan: the three entries datum derives from, a table and a lower-case name.
const PLAN: &str = "return {\n\tPLATE = 136,\n\tZ_MAIN = 20,\n\tZ_LOWER = 0,\n\tDOOR = { 1, 2 },\n\tlower = 3,\n}\n";

/// A checkout under the test temp dir holding Kit with `plan` as Plan.luau.
fn checkout(name: &str, plan: &str) -> PathBuf {
    let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join("datum-sources").join(name);
    if root.exists() {
        fs::remove_dir_all(&root).unwrap();
    }
    for (path, text) in [(KIT_ENTRY, KIT), (PALETTE_MODULE, PALETTE), (PLAN_MODULE, plan)] {
        let file = root.join(path);
        fs::create_dir_all(file.parent().unwrap()).unwrap();
        fs::write(file, text).unwrap();
    }
    root
}

fn datum(name: &str, plan: &str) -> Result<Datum, DatumError> {
    Datum::load(&checkout(name, plan))
}

/// Item `item`'s source value, decoded.
fn decoded<T: DeserializeOwned>(d: &Datum, item: Item) -> T {
    decode(d.source(item).unwrap().value.as_bytes()).unwrap()
}

fn fp(d: &Datum, item: Item) -> cache::Fingerprint {
    d.source(item).unwrap().fingerprint
}

#[test]
fn every_item_is_a_source_under_datum_with_a_distinct_id() {
    let d = datum("ids", PLAN).unwrap();
    let sources = d.sources().unwrap();
    assert_eq!(sources.len(), Item::all().len());
    let ids: BTreeSet<&str> = sources.iter().map(|s| s.id.as_str()).collect();
    assert_eq!(ids.len(), sources.len(), "ids are distinct");
    assert!(ids.iter().all(|id| id.starts_with(&format!("{SOURCE_PREFIX}."))));
    assert!(ids.contains("datum.GROUND_Z") && ids.contains("datum.DESIGNS.hanji_lantern"));
    let fps: BTreeSet<_> = sources.iter().map(|s| s.fingerprint).collect();
    assert_eq!(fps.len(), sources.len(), "fingerprints are distinct");
    let mut graph = Graph::new();
    for s in sources.clone() {
        s.add_to(&mut graph).unwrap();
    }
    assert!(matches!(
        sources[0].clone().add_to(&mut graph),
        Err(DatumError::Graph(_))
    ));
}

#[test]
fn values_decode_to_the_datum() {
    let d = datum("decode", PLAN).unwrap();
    let ground: f64 = decoded(&d, Item::GroundZ);
    assert_eq!(ground.to_bits(), GROUND_Z.to_bits());
    let towers: Vec<Tower> = decoded(&d, Item::Towers);
    assert_eq!(&towers, &*TOWERS);
    let design: datum::JadePagoda = decoded(&d, Item::Design(DesignName::JadePagoda));
    assert_eq!(design, DESIGNS.jade_pagoda);
    let sky: datum::SkyPark = decoded(&d, Item::Design(DesignName::SkyPark));
    assert_eq!(sky, DESIGNS.sky_park, "a crown enum round-trips");
    let ring: datum::ConservatoryRing = decoded(&d, Item::Design(DesignName::ConservatoryRing));
    assert_eq!(ring, DESIGNS.conservatory_ring);
    let city: datum::City = decoded(&d, Item::City);
    assert_eq!(&city, &*datum::CITY);
    let routes: Vec<datum::TaxiRoute> = decoded(&d, Item::TaxiRoutes);
    assert_eq!(&routes, &*datum::TAXI_ROUTES);
    let detail: datum::Detail = decoded(&d, Item::Detail);
    assert_eq!(detail, datum::DETAIL);
    let derived = d.derived();
    assert_eq!((derived.plate, derived.own_tower_floor), (136.0, 20.0));
    assert_eq!(derived.fall_margin, STADIUM_LOW_DEPTH + 2.0 * 20.0);
    assert_eq!(derived.fall_z, GROUND_Z - derived.fall_margin);
    let plate: f64 = decode(d.plan_source(PLATE_KEY).unwrap().value.as_bytes()).unwrap();
    assert_eq!(plate, 136.0);
}

#[test]
fn a_plan_entry_moves_only_what_derives_from_it() {
    let base = datum("base", PLAN).unwrap();
    let edited = datum("edited", &PLAN.replace("Z_MAIN = 20", "Z_MAIN = 22")).unwrap();
    for item in [Item::ZMain, Item::OwnTowerFloor, Item::FallMargin, Item::FallZ] {
        assert_ne!(fp(&base, item), fp(&edited, item), "{}", item.name());
    }
    for item in [Item::Plate, Item::Centre, Item::ZLower, Item::GroundZ, Item::Towers] {
        assert_eq!(fp(&base, item), fp(&edited, item), "{}", item.name());
    }
    assert_ne!(
        base.plan_source(Z_MAIN_KEY).unwrap().fingerprint,
        edited.plan_source(Z_MAIN_KEY).unwrap().fingerprint
    );
}

#[test]
fn moving_plan_lines_keeps_every_fingerprint() {
    let moved = "return {\n\tDOOR = { 1, 2 },\n\tZ_LOWER = 0,\n\tlower = 3,\n\tZ_MAIN = 20,\n\n\tPLATE = 136,\n}\n";
    let base = datum("order-a", PLAN).unwrap();
    let other = datum("order-b", moved).unwrap();
    for item in Item::all() {
        assert_eq!(fp(&base, item), fp(&other, item), "{}", item.name());
    }
}

#[test]
fn plan_names_outside_the_pattern_or_not_numbers_are_missing() {
    let d = datum("missing", PLAN).unwrap();
    for name in ["lower", "DOOR", "NOPE"] {
        assert!(
            matches!(d.plan().value(name), Err(DatumError::PlanMissing { .. })),
            "{name}"
        );
    }
    assert!(matches!(
        datum("no-plate", &PLAN.replace("\tPLATE = 136,\n", "")),
        Err(DatumError::PlanMissing { .. })
    ));
    let kit = Arc::new(Kit::load(&checkout("shared", PLAN)).unwrap());
    let shared = Datum::from_kit(Arc::clone(&kit)).unwrap();
    assert_eq!(shared.plan().value(Z_MAIN_KEY).unwrap(), 20.0);
}
