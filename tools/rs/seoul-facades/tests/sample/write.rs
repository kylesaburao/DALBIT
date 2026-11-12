//! The fixture writer: a tower's sampled records (every [`EVERY`]th of a key and its last), with their tags, its kept
//! meta and SKY GATE's ceiling whole, as the fixture's text.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fmt::Write as _;

use seoul_facades::SPEC_SHA256;
use serde_json::{Map, Value, json};

use super::super::support::{field, meta};
use super::{BLOB_FLOATS, BOX_FLOATS, EVERY, TRI_FLOATS, Tags, UV_FLOATS};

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
pub(super) fn fixture(exp: &Value, tags: &Tags) -> String {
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
