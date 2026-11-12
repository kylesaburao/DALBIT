//! NEEDLE's port against the study's export (`tests/fixtures/needle.json`), through `support::parity`: built from the
//! fixture's start seed, every material's box, triangle and blob counts equal the export's, every sampled record equals
//! the port's within the fixture's rounding and carries the same builder, helper and site, the seed left equals the
//! export's end seed, the collar's bay is `meta.collarBay`, and the drum-side fin's foot equals `meta.finFoot`. A
//! failure names the first mismatch by the port's tag.
//!
//! `cargo test -p seoul-facades --test needle`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_facades::names::StudyTower;
use seoul_facades::study::Tower;
use seoul_facades::study::needle::build_needle;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use support::{TOL, field, meta, parity, read_json};

/// `meta.finFoot`'s fields (the study's `T.finFoot`).
mod foot {
    /// The foot's level.
    pub const LEVEL: &str = "level";
    /// The envelope's top under it.
    pub const ENVELOPE_TOP: &str = "envelopeTop";
}

#[test]
fn needle_matches_the_study_export() {
    let fx = read_json(&support::tower_fixture(StudyTower::Needle.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    let (bay, foot) = build_needle(&mut t, &mut rng, &SiteData::load().unwrap()).unwrap();
    parity::assert_tower("NEEDLE", &fx, &t, rng.seed(), &bay);
    let want = &fx[field::META][meta::FIN_FOOT];
    assert!(!want.is_null(), "the export keeps NEEDLE's fin foot");
    let foot = foot.expect("the export has a fin foot, the port none");
    for (name, ours) in [(foot::LEVEL, foot.level), (foot::ENVELOPE_TOP, foot.envelope_top)] {
        let w = want[name].as_f64().unwrap();
        assert!(
            (w - ours).abs() <= TOL,
            "finFoot.{name}: the port has {ours}, the export {w}"
        );
    }
    println!("NEEDLE: finFoot level {} envelopeTop {}", foot.level, foot.envelope_top);
}
