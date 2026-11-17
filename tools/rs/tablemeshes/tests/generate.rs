//! `tablemeshes gen` on a fixture manifest: the module it writes loads in `luau` and its `complete(item)` hands the item
//! out only when every mesh and wanted map has an id.
//!
//! - `complete_follows_the_ids`: catches a `complete` that hands out an item with no ids, with a mesh or a map id
//!   missing, or not once everything is set (the fixture's glass wants a colour and a roughness map on its body and a
//!   mesh for its liquid).
//! - `a_rerun_changes_nothing`: catches output that differs between runs, or a rerun that rewrites the file.
//! - `two_items_with_one_id_are_refused`: catches a silent last-wins between two export folders.
//!
//! Run: cargo test -p tablemeshes --test generate
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::{Command, Output};

const BIN: &str = env!("CARGO_BIN_EXE_tablemeshes");
const MANIFEST: &str = include_str!("fixtures/glass_manifest.json");
const DRIVER: &str = include_str!("fixtures/complete.luau");
/// The module's file name, as in the repo.
const MODULE: &str = "FoodMeshes.luau";

fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("tablemeshes-generate")
        .join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(dir.join("out/glass")).unwrap();
    fs::write(dir.join("out/glass/manifest.json"), MANIFEST).unwrap();
    dir
}

fn generate(dir: &Path, ids: &str) -> Output {
    fs::write(dir.join("ids.json"), ids).unwrap();
    Command::new(BIN)
        .args(["gen", "--out"])
        .arg(dir.join("out"))
        .arg("--ids")
        .arg(dir.join("ids.json"))
        .arg("--module")
        .arg(dir.join(MODULE))
        .arg("--repo")
        .arg(dir)
        .output()
        .unwrap()
}

/// What the driver prints after loading the generated module.
fn load(dir: &Path) -> String {
    fs::write(dir.join("complete.luau"), DRIVER).unwrap();
    let output = Command::new("luau")
        .arg("complete.luau")
        .current_dir(dir)
        .output()
        .unwrap();
    assert!(
        output.status.success(),
        "luau: {}{}",
        String::from_utf8_lossy(&output.stdout),
        String::from_utf8_lossy(&output.stderr)
    );
    String::from_utf8_lossy(&output.stdout).into_owned()
}

#[test]
fn complete_follows_the_ids() {
    let dir = test_dir("ids");
    let none = generate(&dir, "{}");
    assert!(none.status.success(), "{}", String::from_utf8_lossy(&none.stderr));
    let text = load(&dir);
    assert!(text.contains("glass false"), "{text}");
    assert!(text.contains("missing false"), "{text}");
    assert!(text.contains("stages fill1,fill0 1 2 1"), "{text}");
    assert!(text.contains("frozen true"), "{text}");
    // the body's mesh and one of its two maps, and not the liquid's mesh
    generate(&dir, r#"{"GlassBody": 11, "GlassColor": 12}"#);
    assert!(load(&dir).contains("glass false"));
    // everything but one map
    generate(&dir, r#"{"GlassBody": 11, "GlassColor": 12, "GlassDrink": 13}"#);
    assert!(load(&dir).contains("glass false"));
    generate(
        &dir,
        r#"{"GlassBody": 11, "GlassColor": 12, "SwatchRoughness005": 14, "GlassDrink": 13}"#,
    );
    let text = load(&dir);
    assert!(text.contains("glass true"), "{text}");
    assert!(text.contains("missing false"), "{text}");
}

#[test]
fn a_rerun_changes_nothing() {
    let dir = test_dir("rerun");
    generate(&dir, "{}");
    let first = fs::read_to_string(dir.join(MODULE)).unwrap();
    let again = generate(&dir, "{}");
    assert!(String::from_utf8_lossy(&again.stdout).contains("unchanged"));
    assert_eq!(fs::read_to_string(dir.join(MODULE)).unwrap(), first);
}

#[test]
fn two_items_with_one_id_are_refused() {
    let dir = test_dir("twice");
    fs::create_dir_all(dir.join("out/again")).unwrap();
    fs::write(dir.join("out/again/manifest.json"), MANIFEST).unwrap();
    let output = generate(&dir, "{}");
    assert_eq!(output.status.code(), Some(125));
    assert!(String::from_utf8_lossy(&output.stderr).contains("item glass is in"));
}
