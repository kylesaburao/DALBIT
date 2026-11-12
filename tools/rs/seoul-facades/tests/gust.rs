//! GUST's port against the study's export (`tests/fixtures/gust.json`): built from the fixture's `seedStart`, its box,
//! triangle and blob counts per material are exact, every sampled record (with its tag on boxes and blobs) agrees
//! within the export's rounding, and the seed it leaves is the fixture's `seedEnd`. A failure names the first
//! mismatching record by its tag (builder, site, helper, call).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::collections::BTreeMap;

use seoul_facades::names::{Mat, StudyTower};
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{PieceTag, Tower};
use serde_json::Value;
use support::{DATA, field, meta, read_json, tower_fixture};

/// The tolerance on a sampled value: the export rounds to 4 decimals (the plan's section 1,
/// `docs/detail-notes/64/rust-facades.md`).
const TOL: f64 = 1e-4;
/// The site data cut from the spec (`SITES` and `STADIUM`), under [`DATA`].
const SITE_FILE: &str = "site.json";

/// One record's values in the export's layout, with its tag (the triangles' carry none in the fixture).
struct Record {
    values: Vec<f64>,
    tag: PieceTag,
}

/// `values` as floats.
fn floats(values: &Value) -> Vec<f64> {
    values.as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect()
}

/// The built tower's record `i` of `mat` under `group`, in the export's layout (a triangle: `pos`, `nor`, then `uv`
/// when it has one).
fn record(t: &Tower, group: &str, mat: Mat, i: usize) -> Option<Record> {
    match group {
        field::BOXES => t.boxes.get(mat)?.get(i).map(|b| Record {
            values: b.piece.to_vec(),
            tag: b.tag,
        }),
        field::BLOBS => t.blobs.get(mat)?.get(i).map(|b| Record {
            values: b.piece.to_vec(),
            tag: b.tag,
        }),
        _ => t.tris.get(mat)?.get(i).map(|tri| {
            let p = &tri.piece;
            let mut values: Vec<f64> = p.p.iter().flatten().copied().collect();
            values.extend((0..p.p.len()).flat_map(|_| p.n));
            values.extend(p.uv.iter().flatten());
            Record { values, tag: tri.tag }
        }),
    }
}

/// A fixture sample's values in the export's layout.
fn sample_values(group: &str, sample: &Value) -> Vec<f64> {
    match group {
        field::BOXES => floats(&sample[field::MATRIX]),
        field::BLOBS => floats(&sample[field::VALUES]),
        _ => {
            let mut values = floats(&sample[field::POS]);
            values.extend(floats(&sample[field::NOR]));
            if let Some(uv) = sample.get(field::UV) {
                values.extend(floats(uv));
            }
            values
        }
    }
}

/// Where a mismatch is, by the built record's tag.
fn describe(tag: &PieceTag) -> String {
    format!(
        "builder {} site {} helper {} call {}",
        tag.builder, tag.site, tag.helper, tag.call
    )
}

/// The first sampled record of `group` that differs from the built tower, described.
fn first_mismatch(fx: &Value, t: &Tower, group: &str) -> Option<String> {
    for (key, rec) in fx[group].as_object().unwrap() {
        let mat = Mat::parse(key).unwrap();
        for sample in rec[field::SAMPLES].as_array().unwrap() {
            let i = sample[field::INDEX].as_u64().unwrap() as usize;
            let Some(got) = record(t, group, mat, i) else {
                return Some(format!("{group} {key} #{i}: not built"));
            };
            let want = sample_values(group, sample);
            let at = describe(&got.tag);
            if got.values.len() != want.len() {
                return Some(format!(
                    "{group} {key} #{i} ({at}): {} values, the export {}",
                    got.values.len(),
                    want.len()
                ));
            }
            if let Some(k) = (0..want.len()).find(|k| (got.values[*k] - want[*k]).abs() > TOL) {
                return Some(format!(
                    "{group} {key} #{i} ({at}): value {k} is {}, the export {}\n  built  {:?}\n  export {want:?}",
                    got.values[k], want[k], got.values
                ));
            }
            if let Some(tag) = sample.get(field::TAG) {
                let want_tag = (
                    tag[field::BUILDER].as_str().unwrap(),
                    tag[field::SITE].as_u64().unwrap(),
                    tag[field::HELPER].as_str().unwrap(),
                );
                let got_tag = (
                    got.tag.builder.as_str(),
                    u64::from(got.tag.site),
                    got.tag.helper.as_str(),
                );
                if got_tag != want_tag {
                    return Some(format!("{group} {key} #{i} ({at}): the export's tag is {want_tag:?}"));
                }
            }
        }
    }
    None
}

/// The built tower's record counts per material under `group`, leaving out empty keys.
fn built_counts(t: &Tower, group: &str) -> BTreeMap<String, usize> {
    let counts: Vec<(Mat, usize)> = match group {
        field::BOXES => t.boxes.iter().map(|(m, v)| (m, v.len())).collect(),
        field::BLOBS => t.blobs.iter().map(|(m, v)| (m, v.len())).collect(),
        _ => t.tris.iter().map(|(m, v)| (m, v.len())).collect(),
    };
    counts
        .into_iter()
        .filter(|(_, n)| *n > 0)
        .map(|(m, n)| (m.as_str().to_owned(), n))
        .collect()
}

/// The export's record counts per material under `counted` (its name in `meta.counts`), leaving out empty keys.
fn export_counts(fx: &Value, counted: &str) -> BTreeMap<String, usize> {
    fx[field::META][meta::COUNTS][counted]
        .as_object()
        .unwrap()
        .iter()
        .map(|(k, n)| (k.clone(), n.as_u64().unwrap() as usize))
        .filter(|(_, n)| *n > 0)
        .collect()
}

#[test]
fn gust_matches_the_studys_export() {
    let fx = read_json(&tower_fixture(StudyTower::Gust.as_str()));
    let seed = |name: &str| u32::try_from(fx[field::META][name].as_u64().unwrap()).unwrap();
    let mut rng = Lcg(seed(meta::SEED_START));
    let mut t = Tower::new();
    let data: SiteData = serde_json::from_value(read_json(&std::path::Path::new(DATA).join(SITE_FILE))).unwrap();
    build_gust(&mut t, &mut rng, &data).unwrap();

    let mut failures = Vec::new();
    for (group, counted) in [
        (field::BOXES, field::BOXES),
        (field::TRIS, meta::TRIANGLES),
        (field::BLOBS, field::BLOBS),
    ] {
        let (got, want) = (built_counts(&t, group), export_counts(&fx, counted));
        if got != want {
            failures.push(format!("{group} counts: built {got:?}\n  export {want:?}"));
        }
        if let Some(m) = first_mismatch(&fx, &t, group) {
            failures.push(m);
        }
    }
    let (got, want) = (rng.0, seed(meta::SEED_END));
    if got != want {
        failures.push(format!("seed after the build: {got}, the export's seedEnd {want}"));
    }
    assert!(
        failures.is_empty(),
        "GUST differs from the export:\n{}",
        failures.join("\n")
    );
}
