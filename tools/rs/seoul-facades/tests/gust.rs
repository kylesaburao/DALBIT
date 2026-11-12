//! GUST's port against the study's export (`tests/fixtures/gust.json`), through `support::parity`: built from the
//! fixture's `seedStart`, its box, triangle and blob counts per material are exact, every sampled record (with its
//! tag) agrees within the export's rounding, the seed it leaves is `seedEnd` and its collar's bay is `meta.collarBay`.
//! A failure names the first mismatching record by its tag (builder, site, helper, call).
//!
//! `cargo test -p seoul-facades --test gust`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_facades::names::StudyTower;
use seoul_facades::study::Tower;
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use support::{meta, parity, read_json, tower_fixture};

#[test]
fn gust_matches_the_studys_export() {
    let fx = read_json(&tower_fixture(StudyTower::Gust.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    let bay = build_gust(&mut t, &mut rng, &SiteData::load().unwrap()).unwrap();
    parity::assert_tower("GUST", &fx, &t, rng.seed(), &bay);
}
