//! The reader on the committed generated pages: every `studio/context/SeoulPlan*.luau` page and `SeoulShowPlan` reads
//! and renders back byte for byte; the whole Seoul tree resolves, with each section's Parts rows matching a
//! `python3 -I` text count of the same files; and the other generators' pages read with sane contents. The read time
//! of every SeoulPlan page prints (`cargo test --test real_pages -- --nocapture`). Nothing here hard-codes a count or a
//! page list: the pages regenerate as the plans change.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod common;

use std::collections::BTreeMap;
use std::path::PathBuf;
use std::process::Command;
use std::time::Instant;

use common::repo_root;
use luaupage::{Value, parse_page, read_tree};

/// The Seoul plan's folder and entry module.
const CONTEXT: &str = "studio/context";
const SEOUL_ENTRY: &str = "SeoulPlan";
const SHOW_PLAN: &str = "studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau";
/// The key of every section's part rows, and of the plan's root table.
const PARTS: &str = "Parts";
const ROOT: &str = "Root";
/// Root.version's hex digits (`seoul_plan_luau.VERSION_LEN`).
const VERSION_LEN: usize = 12;
const BYTES_PER_MB: f64 = 1_000_000.0;

/// The Python text count: per section, the lines that open a row (`\t\t{`) inside a `\tParts = {` block, over the
/// section's module and its pages. Prints `<Section> <count>` lines.
const PY_COUNT: &str = r#"
import re, sys
from pathlib import Path
counts = {}
for path in sorted(Path(sys.argv[1]).glob("SeoulPlan*.luau")):
    m = re.fullmatch(r"SeoulPlan([A-Z][A-Za-z]*?)(\d*)\.luau", path.name)
    if m is None:
        continue
    inside = False
    n = 0
    for line in path.read_text(encoding="utf-8").split("\n"):
        if line == "\tParts = {":
            inside = True
        elif inside and line == "\t},":
            inside = False
        elif inside and line.startswith("\t\t{"):
            n += 1
    counts[m.group(1)] = counts.get(m.group(1), 0) + n
for k, v in sorted(counts.items()):
    print(k, v)
"#;

fn seoul_pages() -> Vec<PathBuf> {
    let dir = repo_root().join(CONTEXT);
    let mut pages: Vec<PathBuf> = std::fs::read_dir(&dir)
        .unwrap()
        .map(|e| e.unwrap().path())
        .filter(|p| {
            let name = p.file_name().unwrap().to_string_lossy();
            name.starts_with(SEOUL_ENTRY) && name.ends_with(".luau")
        })
        .collect();
    pages.sort();
    assert!(!pages.is_empty(), "no SeoulPlan pages in {}", dir.display());
    pages
}

#[test]
fn seoul_pages_render_back_byte_for_byte() {
    let mut files = seoul_pages();
    files.push(repo_root().join(SHOW_PLAN));
    for path in files {
        let text = std::fs::read_to_string(&path).unwrap();
        let page = parse_page(&text).unwrap_or_else(|e| panic!("{}: {e}", path.display()));
        let back = page.render().unwrap_or_else(|e| panic!("{}: {e}", path.display()));
        if back != text {
            let line = back
                .lines()
                .zip(text.lines())
                .position(|(a, b)| a != b)
                .map_or(0, |i| i + 1);
            panic!("{} renders back differently from line {line}", path.display());
        }
    }
}

#[test]
fn seoul_tree_reads_with_the_python_counts() {
    let pages = seoul_pages();
    let bytes: usize = pages.iter().map(|p| std::fs::metadata(p).unwrap().len() as usize).sum();
    let start = Instant::now();
    for p in &pages {
        parse_page(&std::fs::read_to_string(p).unwrap()).unwrap();
    }
    let parse_secs = start.elapsed().as_secs_f64();
    let start = Instant::now();
    let tree = read_tree(&repo_root().join(CONTEXT).join(format!("{SEOUL_ENTRY}.luau"))).unwrap();
    let tree_secs = start.elapsed().as_secs_f64();
    let mb = bytes as f64 / BYTES_PER_MB;
    println!(
        "read {} SeoulPlan pages, {mb:.1} MB: parse {parse_secs:.3} s ({:.3} s per MB); read_tree {tree_secs:.3} s",
        pages.len(),
        parse_secs / mb
    );

    let plan = tree.as_map().unwrap();
    let root = plan.get(ROOT).and_then(Value::as_map).unwrap();
    assert!(matches!(root.get("version"), Some(Value::Str(v)) if v.len() == VERSION_LEN));

    let out = Command::new("python3")
        .arg("-I")
        .arg("-c")
        .arg(PY_COUNT)
        .arg(repo_root().join(CONTEXT))
        .output()
        .unwrap();
    assert!(
        out.status.success(),
        "the python count failed: {}",
        String::from_utf8_lossy(&out.stderr)
    );
    let python: BTreeMap<String, usize> = String::from_utf8(out.stdout)
        .unwrap()
        .lines()
        .map(|l| {
            let (k, v) = l.split_once(' ').unwrap();
            (k.to_owned(), v.parse().unwrap())
        })
        .collect();
    let mut rust: BTreeMap<String, usize> = BTreeMap::new();
    for (key, section) in plan.iter().filter(|(k, _)| *k != ROOT) {
        let parts = section.as_map().and_then(|m| m.get(PARTS));
        let rows = parts.map(|p| p.to_rows().unwrap()).unwrap_or_default();
        if let Some(width) = rows.first().map(Vec::len) {
            assert!(
                rows.iter().all(|r| r.len() == width),
                "{key}: Parts rows of differing widths"
            );
        }
        println!("{key}: {} Parts rows", rows.len());
        rust.insert(key.to_owned(), rows.len());
    }
    let python_nonzero: BTreeMap<String, usize> = python.into_iter().filter(|(_, n)| *n > 0).collect();
    let rust_nonzero: BTreeMap<String, usize> = rust.into_iter().filter(|(_, n)| *n > 0).collect();
    assert!(!rust_nonzero.is_empty(), "no section has Parts rows");
    assert_eq!(
        rust_nonzero, python_nonzero,
        "Parts rows per section: the reader against the python text count"
    );
}

#[test]
fn other_generated_pages_read() {
    let read = |rel: &str| -> Value {
        let path = repo_root().join(rel);
        let page = parse_page(&std::fs::read_to_string(&path).unwrap()).unwrap_or_else(|e| panic!("{rel}: {e}"));
        assert!(
            page.header.lines.first().unwrap().starts_with("-- Generated by"),
            "{rel}: no Generated by header"
        );
        page.ret
    };
    let district = read("studio/context/DistrictPlan.luau");
    let d = district.as_map().unwrap();
    assert!(matches!(d.get("GROUND_Z"), Some(Value::Number(n)) if n.value() == -2000.0));
    assert!(
        d.get("STREETS")
            .is_some_and(|s| matches!(s, Value::List(v) if !v.is_empty()))
    );
    assert!(d.get("LEVELS").and_then(Value::as_map).is_some());

    let context = read("studio/context/ContextPlan.luau");
    assert!(context.as_map().unwrap().get("TOWERS").is_some_and(|t| !t.is_empty()));
    let garden = read("studio/context/SkyGardenPlan.luau");
    assert!(
        garden
            .as_map()
            .unwrap()
            .get("PAVILION")
            .and_then(Value::as_map)
            .is_some()
    );
    let ceiling = read("studio/context/SkyCeilingPlan.luau");
    let rects = ceiling.as_map().unwrap().get("RECTS").unwrap().to_rows().unwrap();
    assert!(!rects.is_empty() && rects.iter().all(|r| r.len() == rects[0].len()));
    let plan = read("studio/build/Plan.luau");
    assert!(
        plan.as_map()
            .unwrap()
            .get("TARGETS")
            .is_some_and(|t| matches!(t, Value::List(v) if !v.is_empty()))
    );
}
