//! The oracle fixtures' stale check: a fixture whose sidecar holds the live inputs' fingerprint is fresh; when an input
//! changes (here Kit's `Detail.SEAM_W`, in a copy of the files Kit reads) the fixture is stale, the check prints its
//! STALE line, and an oracle test returns before comparing, so it passes.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use kit::Kit;
use seoul_core::consts::kit_refs::SEAM_W_PATH;
use seoul_core::oracle::{self, Freshness, OracleInput};

/// The fixture's name in the STALE line, which says it is this test's and expected, as `cargo test` shows it.
const NAME: &str = "probe (seoul-core oracle_inputs test, expected)";
/// The one input the probe fixture reads.
const INPUTS: [OracleInput; 1] = [OracleInput::Kit(&SEAM_W_PATH)];

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn scratch(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("oracle-inputs").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

/// A copy of the files Kit reads, with `SEAM_W`'s entry doubled.
fn changed_repo() -> PathBuf {
    let name = SEAM_W_PATH[1];
    let dir = scratch("repo");
    let kit = Kit::load(&repo()).unwrap();
    let mut edited = false;
    for file in kit.files() {
        let text = fs::read_to_string(repo().join(file)).unwrap();
        let entry = format!("\t{name} = ");
        let text = if !edited && text.contains(&entry) {
            edited = true;
            text.replacen(&entry, &format!("{entry}2 * "), 1)
        } else {
            text
        };
        let to = dir.join(file);
        fs::create_dir_all(to.parent().unwrap()).unwrap();
        fs::write(to, text).unwrap();
    }
    assert!(edited, "a Kit file holds {name}'s entry");
    dir
}

#[test]
fn a_changed_input_makes_the_fixture_stale_and_the_test_pass() {
    if std::env::var_os(oracle::RECORD_VAR).is_some() {
        return; // a record run rewrites every sidecar it checks, these probes' too
    }
    let fixtures = scratch("fixtures");
    let fixture = fixtures.join("probe.json");
    fs::write(&fixture, "{}\n").unwrap();
    let live = oracle::inputs_fingerprint(&repo(), &INPUTS).unwrap();
    fs::write(oracle::sidecar(&fixture), format!("{}\n", live.to_hex())).unwrap();
    assert_eq!(oracle::check(NAME, &fixture, live).unwrap(), Freshness::Fresh);
    assert!(
        oracle::fresh(NAME, &fixture, &repo(), &INPUTS).unwrap(),
        "fresh: compare"
    );

    let changed = changed_repo();
    let new = oracle::inputs_fingerprint(&changed, &INPUTS).unwrap();
    assert_ne!(new, live, "the changed entry changes the inputs' fingerprint");
    assert_eq!(
        oracle::check(NAME, &fixture, new).unwrap(),
        Freshness::Stale { old: live, new }
    );
    assert!(
        !oracle::fresh(NAME, &fixture, &changed, &INPUTS).unwrap(),
        "stale: the test returns before comparing, so it passes"
    );
    assert_eq!(
        oracle::stale_line(NAME, &live, &new),
        format!("STALE ORACLE {NAME}: inputs {} -> {}", live.to_hex(), new.to_hex())
    );
}

#[test]
fn a_missing_or_malformed_sidecar_is_an_error() {
    if std::env::var_os(oracle::RECORD_VAR).is_some() {
        return; // a record run rewrites every sidecar it checks, these probes' too
    }
    let fixtures = scratch("bad");
    let fixture = fixtures.join("bad.json");
    let live = oracle::inputs_fingerprint(&repo(), &[]).unwrap();
    assert!(oracle::check(NAME, &fixture, live).is_err(), "no sidecar");
    fs::write(oracle::sidecar(&fixture), "not a fingerprint\n").unwrap();
    assert!(oracle::check(NAME, &fixture, live).is_err(), "a malformed sidecar");
}
