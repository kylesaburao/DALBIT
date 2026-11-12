//! Every finish key the game packages write resolves to a swatch in this checkout's Kit (`studio/build/Kit.luau`, read
//! by `seoul_core::finishes`): the glass backing, each lit-room tone's `TowerRoom` entry, the seal strokes', the
//! planting's, and the ceiling painting's colours and seams.
//!
//! Run: `cargo test -p seoul-facades --test game_finishes` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use seoul_core::finishes::{FinishKey, Finishes};
use seoul_facades::game::ceiling::{FINISHES as CEILING, SEAM_FINISH};
use seoul_facades::game::planting::finish as planting;
use seoul_facades::game::rooms::BACKING_FINISH;
use seoul_facades::game::rooms::tone::{distinct_tones, tone_finishes};
use seoul_facades::game::seal::STROKE_FINISH;

/// The repository root, whose Kit the rows' finishes name.
fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The planting's keys (`game::planting::finish`).
const PLANTING: [&str; 9] = [
    planting::LEAF,
    planting::PINE,
    planting::MAPLE,
    planting::BAMBOO,
    planting::AZALEA,
    planting::TRUNK,
    planting::ROCK,
    planting::CANOPY,
    planting::STEEL,
];

/// Every key the game packages write.
fn game_keys() -> Vec<FinishKey> {
    let mut keys = vec![
        FinishKey::parse(BACKING_FINISH).unwrap(),
        FinishKey::parse(STROKE_FINISH).unwrap(),
    ];
    keys.extend(PLANTING.iter().map(|key| FinishKey::parse(key).unwrap()));
    keys.extend(
        CEILING
            .iter()
            .chain([&SEAM_FINISH])
            .map(|key| FinishKey::parse(key).unwrap()),
    );
    let tones = tone_finishes().expect("every lit-room tone has a finish key");
    keys.extend(tones.into_iter().flatten());
    keys.sort();
    keys.dedup();
    keys
}

#[test]
fn every_game_finish_resolves_in_the_kit() {
    let finishes = Finishes::load(&repo()).unwrap();
    let keys = game_keys();
    // The backing, the strokes, the planting's, one entry per distinct tone, the ceiling's colours and its seams.
    assert_eq!(
        keys.len(),
        2 + PLANTING.len() + distinct_tones().len() + CEILING.len() + 1
    );
    let missing: Vec<String> = keys
        .iter()
        .filter_map(|key| finishes.swatch(key).err().map(|e| format!("{key}: {e}")))
        .collect();
    assert!(missing.is_empty(), "finish keys with no swatch in Kit: {missing:#?}");
}
