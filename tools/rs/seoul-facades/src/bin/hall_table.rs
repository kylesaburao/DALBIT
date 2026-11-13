//! `hall_table`: cuts the hall and park's table (`data/hall_pieces.json`, `game::hall::table`) from gust-hall's design
//! artifact, so the data file is made, never hand-edited (brief 66; `docs/detail-notes/66/hall-park.md`).
//!
//! ```text
//! hall_table <html> <commit> <out>
//! ```
//!
//! `<html>` is the artifact (`docs/detail-notes/66/hall-park.html`) as committed at `<commit>`, for example written by
//! `git show <commit>:docs/detail-notes/66/hall-park.html`; `<out>` the data file. The tool finds the artifact's one
//! embedded `var HALL = {...};` line and writes its sections the build reads ([`SECTIONS`]), then the two of its checks
//! the junction's build reads ([`CHECKS`]: the facade rows the hall's balcony openings cut and the Soffit lights its
//! east columns take out), each value as the artifact holds it, a class without its prose, every list one item to a
//! line. The same artifact always gives the
//! same bytes, so a rerun followed by `git diff --exit-code` proves the committed file is the artifact's.
//!
//! Run: `cargo run -p seoul-facades --bin hall_table -- <html> <commit> tools/rs/seoul-facades/data/hall_pieces.json`
//! (from `tools/rs`).

use std::error::Error;
use std::fmt::Write as _;
use std::process::ExitCode;

use serde_json::{Map, Value};

/// The artifact, relative to the repo's root.
const ARTIFACT: &str = "docs/detail-notes/66/hall-park.html";
/// The embedded table's line starts so.
const PREFIX: &str = "var HALL = ";
/// And ends so.
const SUFFIX: char = ';';
/// The sections cut, in the file's order.
const SECTIONS: [&str; 13] = [
    "version",
    "frame",
    "K",
    "FIN",
    "classes",
    "plantKinds",
    "keep",
    "pieces",
    "plants",
    "seats",
    "lights",
    "perKey",
    "totals",
];
/// The checks cut from the table's `checks`, each written as a section of its own name, in the file's order after
/// [`SECTIONS`].
const CHECKS: [&str; 2] = ["facadeCut", "acceptedLightsInColumns"];
/// The table's checks.
const CHECKS_KEY: &str = "checks";
/// The sections written one item to a line.
const LISTS: [&str; 8] = [
    "classes",
    "keep",
    "pieces",
    "plants",
    "seats",
    "lights",
    "facadeCut",
    "acceptedLightsInColumns",
];
/// A class's fields the build reads; its prose (`rule`), drawing order (`sight`) and lean flag are the page's.
const CLASS_FIELDS: [&str; 9] = [
    "id", "name", "fin", "group", "layer", "collide", "shadow", "count", "phase",
];
/// The file's first section: where it was cut from.
const SOURCE: &str = "source";

fn main() -> ExitCode {
    match run() {
        Ok(()) => ExitCode::SUCCESS,
        Err(e) => {
            eprintln!("hall_table: {e}");
            ExitCode::FAILURE
        }
    }
}

fn run() -> Result<(), Box<dyn Error>> {
    let args: Vec<String> = std::env::args().skip(1).collect();
    let [html, commit, out] = args.as_slice() else {
        return Err("usage: hall_table <html> <commit> <out>".into());
    };
    let text = std::fs::read_to_string(html)?;
    std::fs::write(out, cut(&text, commit)?)?;
    Ok(())
}

/// The data file's text from the artifact's `text`, cut at `commit`.
fn cut(text: &str, commit: &str) -> Result<String, Box<dyn Error>> {
    let mut lines = text.lines().filter_map(|l| l.strip_prefix(PREFIX));
    let (Some(line), None) = (lines.next(), lines.next()) else {
        return Err(format!("the artifact has no single `{PREFIX}` line").into());
    };
    let body = line
        .trim_end()
        .strip_suffix(SUFFIX)
        .ok_or("the HALL line has no closing `;`")?;
    let hall: Map<String, Value> = serde_json::from_str(body)?;
    let source = format!(
        "{ARTIFACT} at {commit}: its embedded HALL's {} and its checks' {}, each value verbatim, the classes without \
         their prose (gust-hall's design; made by src/bin/hall_table.rs)",
        SECTIONS.join(", "),
        CHECKS.join(", ")
    );
    let mut out = format!("{{{}:{}", Value::from(SOURCE), Value::from(source));
    let checks = hall
        .get(CHECKS_KEY)
        .and_then(Value::as_object)
        .ok_or_else(|| format!("the HALL table has no {CHECKS_KEY}"))?;
    let sections = SECTIONS
        .iter()
        .map(|name| (*name, hall.get(*name)))
        .chain(CHECKS.iter().map(|name| (*name, checks.get(*name))));
    for (name, value) in sections {
        let value = value.ok_or_else(|| format!("the HALL table has no {name}"))?;
        let value = if name == "classes" {
            classes(value)?
        } else {
            value.clone()
        };
        write!(out, ",\n{}:", Value::from(name))?;
        match value {
            Value::Array(items) if LISTS.contains(&name) => {
                let items: Vec<String> = items.iter().map(Value::to_string).collect();
                write!(out, "[\n{}\n]", items.join(",\n"))?;
            }
            other => write!(out, "{other}")?,
        }
    }
    out.push_str("}\n");
    Ok(out)
}

/// The classes, each cut to [`CLASS_FIELDS`].
fn classes(value: &Value) -> Result<Value, Box<dyn Error>> {
    let rows = value.as_array().ok_or("the HALL classes are not a list")?;
    let mut out = Vec::with_capacity(rows.len());
    for row in rows {
        let row = row.as_object().ok_or("a HALL class is not an object")?;
        let kept: Map<String, Value> = CLASS_FIELDS
            .iter()
            .filter_map(|f| row.get(*f).map(|v| ((*f).to_owned(), v.clone())))
            .collect();
        out.push(Value::Object(kept));
    }
    Ok(Value::Array(out))
}
