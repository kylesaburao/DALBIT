//! Listing and removing entries, for a tool that bounds several items of one thing itself. Each test names the failure
//! it catches:
//! - `list_names_each_entry_of_a_prefix`: an item read back wrong from its file name (an escaped `#`, `/`, an
//!   uppercase letter or a leading dot), another prefix's entry listed, or a temp file or stray name listed as an
//!   entry;
//! - `a_missing_folder_lists_nothing`: a listing that fails, or makes the folder, before the tool's first write;
//! - `remove_deletes_one_entry`: a remove that deletes another fingerprint's or item's entry, or fails on one
//!   already gone.
//!
//! Every root is a fresh folder under the target's temp dir.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use cache::{Cache, Fingerprint, Listed, Lookup, TEMP_SUFFIX};

/// The tool name the tests cache under.
const TOOL: &str = "testtool";

fn test_root(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("cache-list-tests")
        .join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

fn fp(text: &str) -> Fingerprint {
    Fingerprint::of_bytes(text.as_bytes())
}

/// Each listed entry's item and fingerprint.
fn items(listed: &[Listed]) -> Vec<(String, Fingerprint)> {
    listed.iter().map(|l| (l.item.clone(), l.fingerprint)).collect()
}

#[test]
fn list_names_each_entry_of_a_prefix() {
    let root = test_root("list_names_each_entry_of_a_prefix");
    let cache = Cache::open(&root, TOOL).unwrap();
    let ours = ["Dir/x.luau#c#k2", "Dir/x.luau#c#k1", ".Dir/x.luau#c"];
    for (n, item) in ours.iter().enumerate() {
        cache.put(item, &fp(&n.to_string()), b"v").unwrap();
    }
    cache.put("other#c#k1", &fp("o"), b"v").unwrap();
    let temp = cache.entry_path("Dir/x.luau#c#k3", &fp("t")).unwrap();
    fs::write(format!("{}.1-0{TEMP_SUFFIX}", temp.display()), b"partial").unwrap();
    fs::write(cache.dir().join("stray.bin"), b"v").unwrap();
    fs::write(cache.dir().join(format!("a%2.{}.bin", fp("s").to_hex())), b"v").unwrap();
    fs::write(cache.dir().join(format!("%61.{}.bin", fp("s").to_hex())), b"v").unwrap();
    let listed = cache.list("Dir/x.luau#c#").unwrap();
    assert_eq!(
        items(&listed),
        [
            ("Dir/x.luau#c#k1".to_owned(), fp("1")),
            ("Dir/x.luau#c#k2".to_owned(), fp("0")),
        ]
    );
    assert!(listed.iter().all(|l| l.modified.is_some()));
    assert_eq!(cache.list("").unwrap().len(), ours.len() + 1);
    assert_eq!(
        items(&cache.list(".Dir").unwrap()),
        [(".Dir/x.luau#c".to_owned(), fp("2"))]
    );
}

#[test]
fn a_missing_folder_lists_nothing() {
    let root = test_root("a_missing_folder_lists_nothing");
    let cache = Cache::open(&root, TOOL).unwrap();
    assert_eq!(cache.list("").unwrap(), []);
    assert!(!cache.dir().exists());
}

#[test]
fn remove_deletes_one_entry() {
    let root = test_root("remove_deletes_one_entry");
    let cache = Cache::open(&root, TOOL).unwrap();
    cache.put("a#1", &fp("1"), b"one").unwrap();
    cache.put("a#2", &fp("2"), b"two").unwrap();
    cache.remove("a#1", &fp("2")).unwrap();
    cache.remove("a#1", &fp("1")).unwrap();
    cache.remove("a#1", &fp("1")).unwrap();
    assert_eq!(cache.get("a#1", &fp("1")).unwrap(), Lookup::Miss);
    assert_eq!(cache.get("a#2", &fp("2")).unwrap().into_bytes(), Some(b"two".to_vec()));
    assert_eq!(items(&cache.list("a#").unwrap()), [("a#2".to_owned(), fp("2"))]);
}
