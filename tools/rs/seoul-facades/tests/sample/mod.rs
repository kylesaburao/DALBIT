//! The fixture sampler (`sample_oracle`): cross-checks the study's exports against the node harness's output, then
//! writes each tower's fixture and copies the lit-room grids.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod csv;

use std::collections::BTreeMap;
use std::fmt::Write as _;
use std::path::Path;

use seoul_facades::SPEC_SHA1;
use seoul_facades::names::StudyTower;
use serde_json::{Map, Value, json};

use super::support::{FIXTURES, JSON_EXT, ROOMS_FILE, field, meta, read_json, rooms, tower_fixture};
use csv::{BoxRow, Rows};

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
/// The plan's tolerance on a record (section 1: the export rounds to 4 decimals).
const ORACLE_TOL: f64 = 1e-4;
/// Half a step of the export's 4 decimals and of the harness csv's `toFixed(6)`. The csv holds a box's columns as
/// sizes and unit vectors, so a matrix element rebuilt from them is off by up to `CSV_HALF * (1 + size)`; the export's
/// element by `EXPORT_HALF`.
const EXPORT_HALF: f64 = 0.5e-4;
const CSV_HALF: f64 = 0.5e-6;
/// Floating-point slack on those bounds.
const SLACK: f64 = 1e-9;
/// The harness's per-tower seeds.
const GROUPS_FILE: &str = "groups.json";
const SEED_AT: &str = "seedAt";
const SEED_END: &str = "seedEnd";
/// The harness's rooms' record of the spec it ran.
const ROOMS_SHA1: &str = "specSha1";

/// Cross-checks and writes every fixture.
pub fn run(export: &Path, harness: &Path) {
    let room_text = std::fs::read_to_string(harness.join(ROOMS_FILE)).unwrap();
    let room_json: Value = serde_json::from_str(&room_text).unwrap();
    assert_eq!(room_json[ROOMS_SHA1], SPEC_SHA1, "the harness ran the spec");
    let groups = read_json(&harness.join(GROUPS_FILE));
    let mut rows = Rows::read(harness);
    for tower in StudyTower::BUILD_ORDER {
        let key = tower.as_str();
        let exp = read_json(&export.join(key).with_extension(JSON_EXT));
        let m = &exp[field::META];
        assert_eq!(m[meta::TOWER], key);
        assert_eq!(m[meta::SEED_START], groups[SEED_AT][key], "{key}: seedStart");
        assert_eq!(m[meta::SEED_END], groups[SEED_END][key], "{key}: seedEnd");
        let tags = cross_check(key, &exp, &mut rows);
        std::fs::write(tower_fixture(key), fixture(&exp, &tags)).unwrap();
    }
    assert_eq!(
        room_json[rooms::SEED_AFTER],
        groups[SEED_AT][StudyTower::BUILD_ORDER[0].as_str()]
    );
    std::fs::write(Path::new(FIXTURES).join(ROOMS_FILE), room_text).unwrap();
}

/// Each box's and blob's harness tag, by material then index.
type Tags = BTreeMap<(String, String), Vec<Value>>;

/// Every box and blob of `key`'s export against the harness's rows; returns their tags.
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
    let mut worst_b = 0f64;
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
            assert!(d <= ORACLE_TOL, "{key} {mat}: blob off by {d}");
            worst_b = worst_b.max(d);
        }
        tags.insert(
            (field::BLOBS.to_owned(), mat.clone()),
            found.iter().map(|r| r.tag.clone()).collect(),
        );
    }
    rows.assert_used(key);
    println!(
        "{key}: {n} boxes equal the harness's (translation {worst_t:.2e}, size {worst_s:.2e}, element {worst_m:.2e} \
         within its rounding bound); blobs {worst_b:.2e}"
    );
    tags
}

/// One box's largest translation, size and matrix-element errors; panics past the bounds.
fn box_error(e: &[f64], row: &BoxRow) -> (f64, f64, f64) {
    let mut worst = (0f64, 0f64, 0f64);
    for axis in 0..AXES {
        let t = (e[TRANSLATION_AT + axis] - row.centre[axis]).abs();
        assert!(t <= ORACLE_TOL, "translation off by {t}");
        worst.0 = worst.0.max(t);
        let column = &e[COLUMN_STRIDE * axis..COLUMN_STRIDE * axis + AXES];
        let size = column.iter().map(|v| v * v).sum::<f64>().sqrt();
        let s = (size - row.size[axis]).abs();
        assert!(s <= ORACLE_TOL, "size off by {s}");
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
    let tris = group(field::TRIS, exp[field::TRIS].as_object().unwrap(), |_, v, i| {
        let mut rec = json!({ field::INDEX: i, field::POS: slice(&v[field::POS], i, TRI_FLOATS),
            field::NOR: slice(&v[field::NOR], i, TRI_FLOATS) });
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
        field::SPEC_SHA1,
        json!(SPEC_SHA1),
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
