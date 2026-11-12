//! L2's finish map (`lower::finish`, the plan's section 12): every study material maps to a finish key on every tower,
//! the key is one the row writer takes, and its entry exists in this checkout's Kit (`studio/build/Kit.luau`, read
//! through the `kit` crate by `seoul_core::finishes`).
//!
//! Run: `cargo test -p seoul-facades --test lower_finish` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};

use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::{FinishKey, Finishes};
use seoul_facades::lower::finish::finish;
use seoul_facades::names::Mat;

/// The repository root, whose Kit the finishes name.
fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

#[test]
fn every_material_maps_to_a_key_the_rows_take() {
    for &tower in &TowerKey::ALL {
        for &mat in Mat::ALL {
            let key = finish(mat, tower);
            let text = key.to_string();
            assert_eq!(FinishKey::parse(&text).ok(), Some(key), "{mat} on {tower:?}: {text}");
        }
    }
}

#[test]
fn every_entry_the_map_names_is_in_the_kit() {
    let finishes = Finishes::load(&repo()).unwrap();
    let missing: Vec<String> = TowerKey::ALL
        .iter()
        .flat_map(|&tower| Mat::ALL.iter().map(move |&mat| (mat, tower, finish(mat, tower))))
        .filter_map(|(mat, tower, key)| {
            finishes
                .swatch(&key)
                .err()
                .map(|e| format!("{mat} on {tower:?}: {key}: {e}"))
        })
        .collect();
    assert!(missing.is_empty(), "finish keys with no swatch in Kit: {missing:#?}");
}
