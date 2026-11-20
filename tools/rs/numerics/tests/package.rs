//! The package's checks and the generator's formatting, on small fixtures (the first-song fixture of the old
//! test_numerics.py): the tracks against the coverage, the manifest's mode, the generated folder's inventory, the first
//! changed Kit read, and StyLua's batches (stylua on PATH).
//!
//! Run: cargo test -p numerics --test package
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::fs;
use std::path::{Path, PathBuf};

use serde_json::{Value, json};

use common::machine_lock::Pool;
use numerics::check::{check_mode, first_changed_read, validate};
use numerics::format::format_batch;
use numerics::inventory::directory_inventory;
use numerics::jobs::Workers;

const KEY: &str = "StadiumBigRoomHouseD";

fn coverage() -> Vec<Value> {
    vec![
        json!({"venueId": "hanmadang", "keys": [KEY], "kind": "scene-numerics", "schemaVersion": 1, "inputVersion": 1,
        "tracks": {KEY: {"duration": 10, "analysisRevision": 2, "scenes": ["hold"]}}}),
    ]
}

fn track() -> Value {
    json!({"kind": "scene-numerics", "schemaVersion": 1, "inputVersion": 1, "venueId": "hanmadang", "trackKey": KEY,
        "duration": 10, "analysisRevision": 2, "scenes": ["hold"]})
}

fn refusal(result: numerics::error::Result<()>) -> String {
    result.err().map(|e| e.to_string()).unwrap_or_default()
}

/// A folder of the test's own.
fn folder(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("numerics-package")
        .join(name);
    let _ = fs::remove_dir_all(&dir);
    fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn the_tracks_must_match_the_coverage() {
    let all = coverage();
    validate(&all, &json!([track()]), true).unwrap();
    assert!(refusal(validate(&all, &json!([]), true)).contains("missing/extra shipped numerical keys"));
    let mut wrong = track();
    wrong["analysisRevision"] = json!(3);
    assert_eq!(
        refusal(validate(&all, &json!([wrong]), true)),
        format!("stale numerical track input: {KEY}/analysisRevision")
    );
    let mut missing = track();
    missing["scenes"] = json!([]);
    assert_eq!(
        refusal(validate(&all, &json!([missing]), true)),
        format!("missing/extra numerical scene-stage data: {KEY}")
    );
    let mut other_kind = track();
    other_kind["kind"] = json!("complete-track");
    assert_eq!(
        refusal(validate(&all, &json!([other_kind]), true)),
        "incompatible numerical data version: kind"
    );
}

/// Catches a delivery's check passing on numerics generated on native, or an everyday check failing on them.
#[test]
fn a_check_notes_native_and_a_delivery_refuses_it() {
    for metadata in [json!({"luauMode": "native"}), json!({})] {
        let mut out = Vec::new();
        check_mode(&metadata, false, &mut out).unwrap();
        assert!(String::from_utf8_lossy(&out).starts_with("NOTE"));
        let message = refusal(check_mode(&metadata, true, &mut Vec::new()));
        assert!(message.contains("--plain"), "{message}");
    }
    let mut out = Vec::new();
    let plain = json!({"luauMode": "plain"});
    check_mode(&plain, false, &mut out).unwrap();
    check_mode(&plain, true, &mut out).unwrap();
    assert!(out.is_empty());
}

/// Catches a check not naming the read that changed, including a read only one side has.
#[test]
fn the_first_changed_read_names_the_path() {
    let current = |pairs: &[(&str, &str)]| -> BTreeMap<String, String> {
        pairs.iter().map(|(k, v)| ((*k).to_owned(), (*v).to_owned())).collect()
    };
    assert_eq!(first_changed_read(&json!({"a": "1"}), &current(&[("a", "1")])), None);
    assert_eq!(
        first_changed_read(&json!({"a": "1", "b": "2"}), &current(&[("a", "1"), ("b", "3")])),
        Some("b".to_owned())
    );
    assert_eq!(
        first_changed_read(&json!({"a": "1"}), &current(&[("a", "1"), ("c", "4")])),
        Some("c".to_owned())
    );
}

/// Catches an obsolete file in the generated folder being ignored, or a generation blocked by a file it is about to write.
#[test]
fn an_unlisted_file_blocks_and_a_missing_one_blocks_only_a_check() {
    let dir = folder("inventory");
    fs::write(dir.join("A.luau"), "return 1\n").unwrap();
    let listed = vec!["A.luau".to_owned(), "B.luau".to_owned()];
    assert!(directory_inventory(&dir, &listed, true).is_ok());
    let missing = directory_inventory(&dir, &listed, false)
        .err()
        .map(|e| e.to_string())
        .unwrap();
    assert!(missing.contains("missing=['B.luau']"), "{missing}");
    fs::write(dir.join("Unlisted.luau"), "return {}\n").unwrap();
    for allow in [true, false] {
        let blocked = directory_inventory(&dir, &listed, allow)
            .err()
            .map(|e| e.to_string())
            .unwrap();
        assert!(blocked.starts_with("generated directory inventory mismatch; unlisted=['Unlisted.luau']"));
        assert!(blocked.ends_with("; no files removed"));
    }
    fs::remove_file(dir.join("Unlisted.luau")).unwrap();
    fs::create_dir(dir.join("Sub")).unwrap();
    let nested = directory_inventory(&dir, &listed, true)
        .err()
        .map(|e| e.to_string())
        .unwrap();
    assert_eq!(nested, "unexpected generated directory/link: Sub");
}

fn workers(name: &str, size: usize) -> Workers {
    let path = folder(name).join("pool.lock");
    fs::write(&path, "").unwrap();
    Workers::on(Pool::new(path, Some(size), 0).unwrap())
}

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .ancestors()
        .nth(3)
        .unwrap()
        .to_path_buf()
}

/// Catches a batch changing the bytes a module formatted alone has, or losing the order.
#[test]
fn a_batch_formats_each_module_in_order_and_names_the_rejected_one() {
    let good: Vec<(String, String)> = vec![
        ("Second.luau".to_owned(), "local b=2\nreturn b\n".to_owned()),
        ("First.luau".to_owned(), "local a=1\nreturn a\n".to_owned()),
        ("Third.luau".to_owned(), "local t = {1,2,\n3}\nreturn t\n".to_owned()),
    ];
    let pool = workers("format", 2);
    let formatted = format_batch(&repo(), &good, &pool).unwrap();
    let names: Vec<&str> = formatted.iter().map(|(name, _)| name.as_str()).collect();
    assert_eq!(names, ["Second.luau", "First.luau", "Third.luau"]);
    assert_eq!(String::from_utf8_lossy(&formatted[0].1), "local b = 2\nreturn b\n");
    for (name, source) in &good {
        let alone = format_batch(&repo(), &[(name.clone(), source.clone())], &pool).unwrap();
        let in_batch = formatted.iter().find(|(have, _)| have == name).unwrap();
        assert_eq!(alone[0].1, in_batch.1, "{name}");
    }
    let mut bad = good;
    bad.push(("Broken.luau".to_owned(), "local = = {\n".to_owned()));
    let message = format_batch(&repo(), &bad, &pool).err().map(|e| e.to_string()).unwrap();
    assert!(
        message.contains("StyLua rejected generated modules ['Broken.luau']"),
        "{message}"
    );
    assert!(message.contains("inputs preserved at"), "{message}");
}
