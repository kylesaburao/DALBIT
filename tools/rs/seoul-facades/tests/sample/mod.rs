//! The fixture sampler (`sample_oracle`): cross-checks the study's exports against the node harness's output (every
//! piece, each tower's seeds, site, collar bay and fin foot, and the lit-room grids cell for cell), then writes each
//! tower's fixture and copies the lit-room grids.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod csv;
mod study;

use std::collections::BTreeMap;
use std::fmt::Write as _;
use std::path::Path;

use seoul_facades::SPEC_SHA256;
use seoul_facades::names::StudyTower;
use serde_json::{Map, Value, json};

use super::support::{
    EXPORT_HALF, FIXTURES, JSON_EXT, ROOMS_FILE, SLACK, TOL, field, meta, read_json, rooms, tower_fixture,
};
use csv::{BoxRow, Rows, TriRow};

/// Every `EVERY`th record of a key is sampled, and its last.
pub const EVERY: usize = 10;
/// Floats per box (a column-major `Matrix4`), per triangle's corners or normals, per triangle's texture coordinates
/// and per blob, in the export.
const BOX_FLOATS: usize = 16;
const TRI_FLOATS: usize = 9;
const UV_FLOATS: usize = 6;
const BLOB_FLOATS: usize = 6;
/// A column-major `Matrix4`: three axis columns of four floats, the translation from float 12.
const AXES: usize = 3;
const COLUMN_STRIDE: usize = 4;
const TRANSLATION_AT: usize = 12;
/// Half a step of the harness csv's `toFixed(6)` (with the export's [`EXPORT_HALF`]). The csv holds a box's columns as
/// sizes and unit vectors, so a matrix element rebuilt from them is off by up to `CSV_HALF * (1 + size)`; the export's
/// element by `EXPORT_HALF`. A triangle's floats are in the csv as they are, so each is within
/// `EXPORT_HALF + CSV_HALF` ([`TRI_BOUND`]), with [`SLACK`].
const CSV_HALF: f64 = 0.5e-6;
/// The bound on a triangle's float: the export's and the csv's rounding.
const TRI_BOUND: f64 = EXPORT_HALF + CSV_HALF + SLACK;
/// The harness's per-tower seeds.
const GROUPS_FILE: &str = "groups.json";
const SEED_AT: &str = "seedAt";
const SEED_END: &str = "seedEnd";
/// The harness's record of the spec it ran (in `rooms.json`, `groups.json` and `spec-data.json`).
const HARNESS_SHA256: &str = "specSha256";

/// Cross-checks and writes every fixture.
pub fn run(export: &Path, harness: &Path) {
    let room_text = std::fs::read_to_string(harness.join(ROOMS_FILE)).unwrap();
    let room_json: Value = serde_json::from_str(&room_text).unwrap();
    assert_eq!(room_json[HARNESS_SHA256], SPEC_SHA256, "the harness ran the spec");
    let groups = read_json(&harness.join(GROUPS_FILE));
    assert_eq!(
        groups[HARNESS_SHA256], SPEC_SHA256,
        "the harness's groups are the spec's"
    );
    let spec_data = read_json(&harness.join(study::SPEC_DATA_FILE));
    assert_eq!(
        spec_data[HARNESS_SHA256], SPEC_SHA256,
        "the harness's data blocks are the spec's"
    );
    let mut rows = Rows::read(harness);
    for tower in StudyTower::BUILD_ORDER {
        let key = tower.as_str();
        let exp = read_json(&export.join(key).with_extension(JSON_EXT));
        let m = &exp[field::META];
        assert_eq!(m[meta::TOWER], key);
        assert_eq!(m[meta::SEED_START], groups[SEED_AT][key], "{key}: seedStart");
        assert_eq!(m[meta::SEED_END], groups[SEED_END][key], "{key}: seedEnd");
        study::check_meta(key, m, &groups, &spec_data[study::SPEC_DATA_SITES]);
        let tags = cross_check(key, &exp, &mut rows);
        std::fs::write(tower_fixture(key), fixture(&exp, &tags)).unwrap();
    }
    assert_eq!(
        room_json[rooms::SEED_AFTER],
        groups[SEED_AT][StudyTower::BUILD_ORDER[0].as_str()]
    );
    study::check_lit(&room_json, &read_json(&export.join(study::LIT_FILE)));
    std::fs::write(Path::new(FIXTURES).join(ROOMS_FILE), room_text).unwrap();
}

/// Each box's, triangle's and blob's harness tag, by group and material, then index.
type Tags = BTreeMap<(String, String), Vec<Value>>;

/// Every box, triangle and blob of `key`'s export against the harness's rows; returns their tags.
fn cross_check(key: &str, exp: &Value, rows: &mut Rows) -> Tags {
    let mut tags = Tags::new();
    let (mut worst_t, mut worst_s, mut worst_m, mut n) = (0f64, 0f64, 0f64, 0usize);
    for (mat, values) in exp[field::BOXES].as_object().unwrap() {
        let flat = floats(values);
        let found = rows.boxes(key, mat);
        assert_eq!(
            found.len() * BOX_FLOATS,
            flat.len(),
            "{key} {mat}: the harness's box count"
        );
        for (e, row) in flat.chunks(BOX_FLOATS).zip(&found) {
            let (t, s, m) = box_error(e, row);
            worst_t = worst_t.max(t);
            worst_s = worst_s.max(s);
            worst_m = worst_m.max(m);
            n += 1;
        }
        tags.insert(
            (field::BOXES.to_owned(), mat.clone()),
            found.iter().map(|r| r.tag.clone()).collect(),
        );
    }
    let (mut worst_tri, mut n_tri) = (0f64, 0usize);
    for (mat, values) in exp[field::TRIS].as_object().unwrap() {
        let found = rows.tris(key, mat);
        let pos = floats(&values[field::POS]);
        let nor = floats(&values[field::NOR]);
        let uv = floats(&values[field::UV]);
        assert_eq!(
            found.len() * TRI_FLOATS,
            pos.len(),
            "{key} {mat}: the harness's triangle count"
        );
        assert_eq!(nor.len(), pos.len(), "{key} {mat}: a normal per corner");
        let with_uv = !uv.is_empty();
        if with_uv {
            assert_eq!(found.len() * UV_FLOATS, uv.len(), "{key} {mat}: uv per triangle");
        }
        for (i, row) in found.iter().enumerate() {
            let d = tri_error(&pos, &nor, with_uv.then_some(&uv[..]), i, row);
            assert!(
                d <= TRI_BOUND,
                "{key} {mat} triangle {i}: off by {d} (bound {TRI_BOUND})"
            );
            worst_tri = worst_tri.max(d);
            n_tri += 1;
        }
        tags.insert(
            (field::TRIS.to_owned(), mat.clone()),
            found.iter().map(|r| r.tag.clone()).collect(),
        );
    }
    let (mut worst_b, mut n_blob) = (0f64, 0usize);
    for (mat, values) in exp[field::BLOBS].as_object().unwrap() {
        let flat = floats(values);
        let found = rows.blobs(key, mat);
        assert_eq!(
            found.len() * BLOB_FLOATS,
            flat.len(),
            "{key} {mat}: the harness's blob count"
        );
        for (e, row) in flat.chunks(BLOB_FLOATS).zip(&found) {
            let d = e
                .iter()
                .zip(&row.values)
                .map(|(a, b)| (a - b).abs())
                .fold(0.0, f64::max);
            assert!(d <= TOL, "{key} {mat}: blob off by {d}");
            worst_b = worst_b.max(d);
            n_blob += 1;
        }
        tags.insert(
            (field::BLOBS.to_owned(), mat.clone()),
            found.iter().map(|r| r.tag.clone()).collect(),
        );
    }
    rows.assert_used(key);
    println!(
        "{key}: {n} boxes equal the harness's (translation {worst_t:.2e}, size {worst_s:.2e}, element {worst_m:.2e} \
         within its rounding bound); {n_tri} triangles (largest {worst_tri:.2e}, bound {TRI_BOUND:.2e}); {n_blob} blobs \
         ({worst_b:.2e})"
    );
    tags
}

/// One box's largest translation, size and matrix-element errors; panics past the bounds.
fn box_error(e: &[f64], row: &BoxRow) -> (f64, f64, f64) {
    let mut worst = (0f64, 0f64, 0f64);
    for axis in 0..AXES {
        let t = (e[TRANSLATION_AT + axis] - row.centre[axis]).abs();
        assert!(t <= TOL, "translation off by {t}");
        worst.0 = worst.0.max(t);
        let column = &e[COLUMN_STRIDE * axis..COLUMN_STRIDE * axis + AXES];
        let size = column.iter().map(|v| v * v).sum::<f64>().sqrt();
        let s = (size - row.size[axis]).abs();
        assert!(s <= TOL, "size off by {s}");
        worst.1 = worst.1.max(s);
        let bound = EXPORT_HALF + CSV_HALF * (1.0 + row.size[axis]) + SLACK;
        for (k, v) in column.iter().enumerate() {
            let m = (v - row.unit[axis][k] * row.size[axis]).abs();
            assert!(m <= bound, "element off by {m} (bound {bound})");
            worst.2 = worst.2.max(m);
        }
    }
    worst
}

/// Triangle `i` of a material's export arrays against its harness row: the largest difference over its corners,
/// normals and texture coordinates. Panics when the export and the harness disagree on its having texture coordinates.
fn tri_error(pos: &[f64], nor: &[f64], uv: Option<&[f64]>, i: usize, row: &TriRow) -> f64 {
    let span = i * TRI_FLOATS..(i + 1) * TRI_FLOATS;
    let mut pairs: Vec<(f64, f64)> = pos[span.clone()].iter().copied().zip(row.pos).collect();
    pairs.extend(nor[span].iter().copied().zip(row.nor));
    match (uv, row.uv) {
        (Some(uv), Some(want)) => pairs.extend(uv[i * UV_FLOATS..(i + 1) * UV_FLOATS].iter().copied().zip(want)),
        (None, None) => {}
        _ => panic!("triangle {i}: the export and the harness disagree on its uv"),
    }
    pairs.into_iter().map(|(a, b)| (a - b).abs()).fold(0.0, f64::max)
}

/// A JSON array of numbers.
fn floats(values: &Value) -> Vec<f64> {
    values.as_array().unwrap().iter().map(|v| v.as_f64().unwrap()).collect()
}

/// The sampled indices of a key of `count` records.
fn sampled(count: usize) -> Vec<usize> {
    let mut at: Vec<usize> = (0..count).step_by(EVERY).collect();
    if count > 0 && at.last() != Some(&(count - 1)) {
        at.push(count - 1);
    }
    at
}

/// `values[i * width..(i + 1) * width]` as a JSON array, the numbers as the export wrote them.
fn slice(values: &Value, i: usize, width: usize) -> Value {
    Value::Array(values.as_array().unwrap()[i * width..(i + 1) * width].to_vec())
}

/// One group's (`boxes`, `tris` or `blobs`) text: per key its count and samples, one sample a line.
fn group(name: &str, records: &Map<String, Value>, sample: impl Fn(&str, &Value, usize) -> Value) -> String {
    let mut out = format!("\"{name}\": {{");
    for (k, (mat, values)) in records.iter().enumerate() {
        let count = match name {
            field::TRIS => values[field::POS].as_array().unwrap().len() / TRI_FLOATS,
            field::BOXES => values.as_array().unwrap().len() / BOX_FLOATS,
            _ => values.as_array().unwrap().len() / BLOB_FLOATS,
        };
        let lines: Vec<String> = sampled(count)
            .into_iter()
            .map(|i| format!("  {}", sample(mat, values, i)))
            .collect();
        let sep = if k == 0 { "" } else { "," };
        let _ = write!(
            out,
            "{sep}\n {}: {{\"{}\": {count}, \"{}\": [",
            json!(mat),
            field::COUNT,
            field::SAMPLES
        );
        if !lines.is_empty() {
            let _ = write!(out, "\n{}\n ", lines.join(",\n"));
        }
        out.push_str("]}");
    }
    out.push_str("\n}");
    out
}

/// A tower's fixture text.
fn fixture(exp: &Value, tags: &Tags) -> String {
    let m = &exp[field::META];
    let kept: Map<String, Value> = meta::KEPT.iter().map(|k| ((*k).to_owned(), m[*k].clone())).collect();
    let tag = |group: &str, mat: &str, i: usize| tags[&(group.to_owned(), mat.to_owned())][i].clone();
    let boxes = group(
        field::BOXES,
        exp[field::BOXES].as_object().unwrap(),
        |mat, v, i| json!({ field::INDEX: i, field::MATRIX: slice(v, i, BOX_FLOATS), field::TAG: tag(field::BOXES, mat, i) }),
    );
    let tris = group(field::TRIS, exp[field::TRIS].as_object().unwrap(), |mat, v, i| {
        let mut rec = json!({ field::INDEX: i, field::POS: slice(&v[field::POS], i, TRI_FLOATS),
            field::NOR: slice(&v[field::NOR], i, TRI_FLOATS), field::TAG: tag(field::TRIS, mat, i) });
        if !v[field::UV].as_array().unwrap().is_empty() {
            rec[field::UV] = slice(&v[field::UV], i, UV_FLOATS);
        }
        rec
    });
    let blobs = group(
        field::BLOBS,
        exp[field::BLOBS].as_object().unwrap(),
        |mat, v, i| json!({ field::INDEX: i, field::VALUES: slice(v, i, BLOB_FLOATS), field::TAG: tag(field::BLOBS, mat, i) }),
    );
    let mut out = format!(
        "{{\"{}\": {}, \"{}\": {EVERY},\n\"{}\": {},\n{boxes},\n{tris},\n{blobs}",
        field::SPEC_SHA256,
        json!(SPEC_SHA256),
        field::EVERY,
        field::META,
        Value::Object(kept)
    );
    if let Some(ceiling) = exp.get(field::CEILING) {
        let mut rest = ceiling.as_object().unwrap().clone();
        let rows = rest.remove(field::ROWS).unwrap();
        let rows: Vec<String> = rows.as_array().unwrap().iter().map(|r| format!(" {r}")).collect();
        let head = Value::Object(rest).to_string();
        let _ = write!(
            out,
            ",\n\"{}\": {}, \"{}\": [\n{}\n]}}",
            field::CEILING,
            &head[..head.len() - 1],
            field::ROWS,
            rows.join(",\n")
        );
    }
    out.push_str("\n}\n");
    out
}
