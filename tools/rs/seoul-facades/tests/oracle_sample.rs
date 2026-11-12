//! The oracle's writers, run by hand (both `#[ignore]`d); `oracle/README.md` gives the whole procedure.
//!
//! - `sample_oracle` writes `tests/fixtures/<tower>.json` from the study's full per-tower exports (the `#export` view
//!   of the spec, in the folder [`EXPORT_VAR`] names) and copies the harness's `rooms.json` (from the harness's output
//!   folder, [`HARNESS_VAR`]). First it cross-checks the two: every box, triangle and blob of the export against the
//!   harness's `boxes.csv`, `tris.csv` and `blobs.csv`, record by record per material, and each tower's seeds against
//!   `groups.json`, so the export and the spec the harness ran (sha256-checked) agree.
//!   `SEOUL_FACADES_EXPORT=<dir> SEOUL_FACADES_HARNESS=<dir> cargo test -p seoul-facades -- --ignored sample_oracle`
//! - `extract_spec_data` cuts `data/park.json` and `data/ceil.rle` from the spec ([`HTML_VAR`]), refusing any file
//!   whose sha256 isn't [`seoul_facades::SPEC_SHA256`], and checks each [`StudyFn`]'s line names it.
//!   `SEOUL_FACADES_HTML=<facade-3d.html> cargo test -p seoul-facades -- --ignored extract_spec_data`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod sample;
mod support;

use std::path::PathBuf;

use seoul_facades::SPEC_SHA256;
use seoul_facades::names::StudyFn;
use support::{CEIL_FILE, DATA, PARK_FILE, sha256_hex};

/// Names the folder holding the study's exports, `<tower>.json` each.
const EXPORT_VAR: &str = "SEOUL_FACADES_EXPORT";
/// Names the harness's output folder (`node oracle/harness.js <html> <out>`).
const HARNESS_VAR: &str = "SEOUL_FACADES_HARNESS";
/// Names the spec file.
const HTML_VAR: &str = "SEOUL_FACADES_HTML";
/// The spec line holding the park's data, and its end.
const PARK_START: &str = "var PARK = ";
/// The end of the park's line.
const PARK_END: &str = ";";
/// The spec line holding the ceiling's data.
const CEIL_START: &str = "var CEIL = '";
/// The end of the ceiling's line.
const CEIL_END: &str = "';";

fn dir_var(name: &str) -> PathBuf {
    PathBuf::from(std::env::var(name).unwrap_or_else(|_| panic!("set {name}")))
}

#[test]
#[ignore = "writes the fixtures from the study's exports: oracle/README.md"]
fn sample_oracle() {
    sample::run(&dir_var(EXPORT_VAR), &dir_var(HARNESS_VAR));
}

#[test]
#[ignore = "cuts the data files from the spec: oracle/README.md"]
fn extract_spec_data() {
    let html = dir_var(HTML_VAR);
    let bytes = std::fs::read(&html).unwrap();
    let sha256 = sha256_hex(&bytes);
    assert_eq!(sha256, SPEC_SHA256, "{} is not the spec", html.display());
    let text = String::from_utf8(bytes).unwrap();
    let lines: Vec<&str> = text.split('\n').collect();
    for func in StudyFn::ALL {
        let line = lines[func.line() as usize - 1];
        assert!(
            line.contains(func.as_str()),
            "line {} doesn't name {}: {line}",
            func.line(),
            func.as_str()
        );
    }
    let cut = |start: &str, end: &str| -> String {
        let found: Vec<&str> = lines.iter().filter(|l| l.starts_with(start)).copied().collect();
        assert_eq!(found.len(), 1, "one line starts {start:?}");
        found[0]
            .strip_prefix(start)
            .unwrap()
            .strip_suffix(end)
            .unwrap()
            .to_owned()
    };
    let data = PathBuf::from(DATA);
    std::fs::write(data.join(PARK_FILE), cut(PARK_START, PARK_END)).unwrap();
    std::fs::write(data.join(CEIL_FILE), cut(CEIL_START, CEIL_END)).unwrap();
}
