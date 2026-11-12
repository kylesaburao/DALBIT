//! SKY GATE's port against its export (`tests/fixtures/gate.json`): built from the fixture's `seedStart`, the tower
//! (with its park) has the export's record count under every material, every sampled record within the plan's
//! tolerance and with the export's builder, site and helper, and leaves the seed at `seedEnd`. A second test checks
//! the segments alone (`build_gate_segments`, html lines 798 to 898), the first records under each material, so the
//! gate's own pieces are checked apart from the park's. A failure names the first mismatch by its tag.
//!
//! `cargo test -p seoul-facades --test gate`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use seoul_facades::names::{Builder, Helper, Mat, StudyTower};
use seoul_facades::study::Tower;
use seoul_facades::study::gate::{build_gate, build_gate_segments};
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use serde_json::Value;
use support::{field, meta, read_json};

/// The plan's tolerance on a record (its section 1: the export rounds to 4 decimals).
const TOL: f64 = 1e-4;
/// The html line `buildGate` calls `buildPark` at: the segments' pieces are drawn before it.
const PARK_CALL_LINE: u64 = 899;

/// The fixture's three record groups: (its key, its name under `meta.counts`).
const BOXES: (&str, &str) = (field::BOXES, field::BOXES);
const TRIS: (&str, &str) = (field::TRIS, meta::TRIANGLES);
const BLOBS: (&str, &str) = (field::BLOBS, field::BLOBS);

/// One of our records as the fixture writes it: its floats in the export's fields, and its tag (boxes and blobs).
struct Record {
    fields: Vec<(&'static str, Vec<f64>)>,
    tag: Option<(Builder, u32, Helper, u32)>,
}

fn fixture() -> Value {
    read_json(&support::tower_fixture(StudyTower::Gate.as_str()))
}

fn seed(fx: &Value, key: &str) -> u32 {
    u32::try_from(fx[field::META][key].as_u64().unwrap()).unwrap()
}

/// Our records under `mat` in `group`.
fn records(t: &Tower, group: &str, mat: Mat) -> Vec<Record> {
    match group {
        field::BOXES => t
            .boxes
            .get(mat)
            .unwrap_or(&[])
            .iter()
            .map(|b| Record {
                fields: vec![(field::MATRIX, b.piece.to_vec())],
                tag: Some((b.tag.builder, b.tag.site, b.tag.helper, b.tag.call)),
            })
            .collect(),
        field::BLOBS => t
            .blobs
            .get(mat)
            .unwrap_or(&[])
            .iter()
            .map(|b| Record {
                fields: vec![(field::VALUES, b.piece.to_vec())],
                tag: Some((b.tag.builder, b.tag.site, b.tag.helper, b.tag.call)),
            })
            .collect(),
        _ => t
            .tris
            .get(mat)
            .unwrap_or(&[])
            .iter()
            .map(|tri| {
                let tri = &tri.piece;
                let mut fields = vec![
                    (field::POS, tri.p.iter().flatten().copied().collect()),
                    (field::NOR, tri.n.repeat(3)),
                ];
                if let Some(uv) = tri.uv {
                    fields.push((field::UV, uv.to_vec()));
                }
                Record { fields, tag: None }
            })
            .collect(),
    }
}

/// Why `ours` differs from the fixture's `sample`, or `None` when they agree.
fn mismatch(ours: &Record, sample: &Value) -> Option<String> {
    for (key, got) in &ours.fields {
        let Some(want) = sample[*key].as_array() else {
            return Some(format!("{key}: drawn, but the export's record has none"));
        };
        let want: Vec<f64> = want.iter().map(|v| v.as_f64().unwrap()).collect();
        if want.len() != got.len() {
            return Some(format!("{key}: {} floats, want {}", got.len(), want.len()));
        }
        if let Some(k) = (0..got.len()).find(|&k| (got[k] - want[k]).abs() > TOL) {
            return Some(format!("{key}[{k}] = {}, want {}", got[k], want[k]));
        }
    }
    if sample.get(field::UV).is_some() && !ours.fields.iter().any(|(key, _)| *key == field::UV) {
        return Some("no texture coordinates, want some".to_owned());
    }
    if let Some((builder, site, helper, _)) = ours.tag {
        let tag = &sample[field::TAG];
        let want = (
            tag[field::BUILDER].as_str().unwrap(),
            tag[field::SITE].as_u64().unwrap(),
            tag[field::HELPER].as_str().unwrap(),
        );
        if (builder.as_str(), u64::from(site), helper.as_str()) != want {
            return Some(format!("tag, want {want:?}"));
        }
    }
    None
}

fn describe(group: &str, mat: Mat, index: u64, ours: Option<&Record>) -> String {
    let tag = ours.and_then(|r| r.tag).map_or_else(
        || "untagged".to_owned(),
        |(b, s, h, c)| format!("builder {b}, site {s}, helper {h}, call {c}"),
    );
    format!("{group} {mat} #{index} ({tag})")
}

/// Checks `t`'s records against the fixture. `whole`: every count equals the export's and every sample is checked;
/// otherwise `t` holds the segments only, so it checks the samples below its counts and that every sample the export
/// tags as drawn by the gate before [`PARK_CALL_LINE`] is among them. Returns the first failure.
fn check(t: &Tower, fx: &Value, whole: bool) -> Result<(), String> {
    for (group, counted) in [BOXES, TRIS, BLOBS] {
        let counts = fx[field::META][meta::COUNTS][counted].as_object().unwrap();
        let ours_mats: Vec<Mat> = match group {
            field::BOXES => t.boxes.iter().filter(|(_, v)| !v.is_empty()).map(|(m, _)| m).collect(),
            field::BLOBS => t.blobs.iter().filter(|(_, v)| !v.is_empty()).map(|(m, _)| m).collect(),
            _ => t.tris.iter().filter(|(_, v)| !v.is_empty()).map(|(m, _)| m).collect(),
        };
        if let Some(mat) = ours_mats.iter().find(|m| !counts.contains_key(m.as_str())) {
            return Err(format!("{group} {mat}: drawn, but the export has none"));
        }
        for (key, want) in counts {
            let mat = Mat::parse(key).unwrap();
            let ours = records(t, group, mat);
            let want = want.as_u64().unwrap();
            let got = ours.len() as u64;
            if (whole && got != want) || got > want {
                return Err(format!("{group} {mat}: {got} records, want {want}"));
            }
            for sample in fx[group][key][field::SAMPLES].as_array().unwrap() {
                let index = sample[field::INDEX].as_u64().unwrap();
                let Some(rec) = usize::try_from(index).ok().and_then(|i| ours.get(i)) else {
                    let tag = &sample[field::TAG];
                    let gate_before_park = tag[field::BUILDER] == Builder::Gate.as_str()
                        && tag[field::SITE].as_u64().unwrap() < PARK_CALL_LINE;
                    if whole || gate_before_park {
                        return Err(format!("{}: missing", describe(group, mat, index, None)));
                    }
                    continue;
                };
                if let Some(why) = mismatch(rec, sample) {
                    return Err(format!("{}: {why}", describe(group, mat, index, Some(rec))));
                }
            }
        }
    }
    Ok(())
}

#[test]
fn sky_gate_matches_its_export() {
    let fx = fixture();
    let mut rng = Lcg(seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    build_gate(&mut t, &mut rng, &SiteData::load().unwrap()).unwrap();
    if let Err(first) = check(&t, &fx, true) {
        panic!("SKY GATE: first mismatch: {first}");
    }
    assert_eq!(rng.seed(), seed(&fx, meta::SEED_END), "the seed after SKY GATE");
}

#[test]
fn sky_gate_segments_match_their_export_prefix() {
    let fx = fixture();
    let mut rng = Lcg(seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    build_gate_segments(&mut t, &mut rng).unwrap();
    if let Err(first) = check(&t, &fx, false) {
        panic!("SKY GATE's segments: first mismatch: {first}");
    }
}
