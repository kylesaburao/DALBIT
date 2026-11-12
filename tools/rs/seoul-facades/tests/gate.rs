//! SKY GATE's port against its export (`tests/fixtures/gate.json`): built from the fixture's `seedStart`, the tower
//! (with its park) has the export's record count under every material, every sampled record within the plan's
//! tolerance and with the export's builder, site and helper, leaves the seed at `seedEnd` and stops its collar at
//! `meta.collarBay` (`support::parity`). A second test checks the segments alone (`build_gate_segments`, html lines
//! 1027 to 1127), the first records under each material, so the gate's own pieces are checked apart from the park's. A
//! failure names the first mismatch by its tag.
//!
//! `cargo test -p seoul-facades --test gate`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_facades::names::{Builder, StudyTower};
use seoul_facades::study::Tower;
use seoul_facades::study::gate::{build_gate, build_gate_segments};
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use serde_json::Value;
use support::parity::{self, Scope};
use support::{field, meta, read_json};

/// The html line `buildGate` calls `buildPark` at: the segments' pieces are drawn before it.
const PARK_CALL_LINE: u64 = 1128;

fn fixture() -> Value {
    read_json(&support::tower_fixture(StudyTower::Gate.as_str()))
}

/// Whether the export tags `sample` as drawn by the gate before [`PARK_CALL_LINE`], so the segments draw it.
fn drawn_by_the_segments(sample: &Value) -> bool {
    let tag = &sample[field::TAG];
    tag[field::BUILDER] == Builder::Gate.as_str() && tag[field::SITE].as_u64().unwrap() < PARK_CALL_LINE
}

#[test]
fn sky_gate_matches_its_export() {
    let fx = fixture();
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    let bay = build_gate(&mut t, &mut rng, &SiteData::load().unwrap()).unwrap();
    parity::assert_tower("SKY GATE", &fx, &t, rng.seed(), &bay);
}

#[test]
fn sky_gate_segments_match_their_export_prefix() {
    let fx = fixture();
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    build_gate_segments(&mut t, &mut rng).unwrap();
    let required = drawn_by_the_segments;
    if let Err(first) = parity::check_pieces(&fx, &t, Scope::Prefix { required: &required }) {
        panic!("SKY GATE's segments: first mismatch: {first}");
    }
}
