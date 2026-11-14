//! The reader on the committed generated pages: every `studio/context/SeoulPlan*.luau` page and `SeoulShowPlan` reads
//! and renders back byte for byte; the whole Seoul tree resolves, with each section's Parts rows matching a
//! text count of the same files, line by line; and the other generators' pages read with sane contents. The read time
//! of every SeoulPlan page prints (`cargo test --test real_pages -- --nocapture`). Nothing here hard-codes a count or a
//! page list: the pages regenerate as the plans change.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod common;

use std::collections::BTreeMap;
use std::path::PathBuf;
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

/// A page file's extension.
const LUAU_EXT: &str = ".luau";
/// The block of a section's part rows, in its module or a page.
const PARTS_BLOCK: &str = "\tParts = {";
/// A self-contained page's row lists (`luaupage::rejoin`), which hold its part rows one tab deeper.
const ROWS_BLOCK: &str = "\tRows = {";
/// A block's last line.
const BLOCK_END: &str = "\t},";

/// The text count, by line and apart from the reader: per section, the lines that open a row (a `{` one tab deeper)
/// inside a `\tParts = {` block, or a `\t\tParts = {` block inside a `\tRows = {` block (a self-contained page's), over
/// the section's module and its pages.
fn text_counts() -> BTreeMap<String, usize> {
    let mut counts = BTreeMap::new();
    for path in seoul_pages() {
        let name = path.file_name().unwrap().to_string_lossy().into_owned();
        let section = name
            .strip_prefix(SEOUL_ENTRY)
            .and_then(|n| n.strip_suffix(LUAU_EXT))
            .unwrap()
            .trim_end_matches(|c: char| c.is_ascii_digit())
            .to_owned();
        if section.is_empty() {
            continue;
        }
        // The tabs before the open Parts block, and whether a Rows block is open.
        let mut block: Option<&str> = None;
        let mut rows = false;
        let mut n = 0;
        for line in std::fs::read_to_string(&path).unwrap().split('\n') {
            match block {
                None if line == ROWS_BLOCK => rows = true,
                None if rows && line == BLOCK_END => rows = false,
                None if line == PARTS_BLOCK && !rows => block = Some(""),
                None if rows && line.strip_prefix('\t') == Some(PARTS_BLOCK) => block = Some("\t"),
                None => {}
                Some(tabs) if line.strip_prefix(tabs) == Some(BLOCK_END) => block = None,
                Some(tabs) if line.strip_prefix(tabs).is_some_and(|l| l.starts_with("\t\t{")) => n += 1,
                Some(_) => {}
            }
        }
        *counts.entry(section).or_default() += n;
    }
    counts
}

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
fn seoul_tree_reads_with_the_text_counts() {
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

    let text = text_counts();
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
    let text_nonzero: BTreeMap<String, usize> = text.into_iter().filter(|(_, n)| *n > 0).collect();
    let rust_nonzero: BTreeMap<String, usize> = rust.into_iter().filter(|(_, n)| *n > 0).collect();
    assert!(!rust_nonzero.is_empty(), "no section has Parts rows");
    assert_eq!(
        rust_nonzero, text_nonzero,
        "Parts rows per section: the reader against the text count"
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
