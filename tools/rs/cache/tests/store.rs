//! The cache's entries: a missing folder is a miss, hits need the exact fingerprint, a put replaces the item's other
//! entries (and only that item's), corrupt entries are reported misses, names never collide, and every entry lives
//! under `<root>/cache/`, which the repo's `.gitignore` names. Every root is a fresh folder under the target's temp
//! dir.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use cache::{
    CACHE_DIR, Cache, CacheError, CorruptReason, ENTRY_SUFFIX, Fingerprint, HEADER_BYTES, Lookup, Replaced, TEMP_SUFFIX,
};

/// The tool name the tests cache under.
const TOOL: &str = "testtool";
/// The repo's ignore file, from this crate's folder.
const GITIGNORE: &str = "../../../.gitignore";
/// The line that keeps the cache out of git (docs/ops/rules.md "Computed-result cache").
const GITIGNORE_LINE: &str = "/cache/";

fn test_root(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("cache-store-tests")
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

/// The file names in the tool's folder, sorted.
fn files(cache: &Cache) -> Vec<String> {
    let mut names: Vec<String> = fs::read_dir(cache.dir())
        .unwrap()
        .map(|e| e.unwrap().file_name().into_string().unwrap())
        .collect();
    names.sort();
    names
}

#[test]
fn missing_folder_is_a_miss() {
    let root = test_root("missing_folder_is_a_miss");
    let cache = Cache::open(&root, TOOL).unwrap();
    assert!(!cache.dir().exists(), "open creates nothing");
    assert_eq!(cache.get("a.b", &fp("1")).unwrap(), Lookup::Miss);
    cache.clear().unwrap();
}

#[test]
fn hit_only_on_exact_fingerprint() {
    let root = test_root("hit_only_on_exact_fingerprint");
    let cache = Cache::open(&root, TOOL).unwrap();
    assert_eq!(cache.put("a.b", &fp("1"), b"one").unwrap(), Replaced::Nothing);
    let hit = cache.get("a.b", &fp("1")).unwrap();
    assert_eq!(
        hit,
        Lookup::Hit {
            bytes: b"one".to_vec(),
            digest: fp("one")
        }
    );
    assert_eq!(cache.get("a.b", &fp("2")).unwrap(), Lookup::Miss);
    assert_eq!(cache.get("a.c", &fp("1")).unwrap(), Lookup::Miss);
}

#[test]
fn put_replaces_the_items_other_entries() {
    let root = test_root("put_replaces_the_items_other_entries");
    let cache = Cache::open(&root, TOOL).unwrap();
    cache.put("a.b", &fp("1"), b"one").unwrap();
    cache.put("a.b.c", &fp("1"), b"other item").unwrap();
    cache.put("x.a.b", &fp("1"), b"other item").unwrap();
    assert_eq!(cache.put("a.b", &fp("2"), b"one").unwrap(), Replaced::Same);
    assert_eq!(
        cache.get("a.b", &fp("1")).unwrap(),
        Lookup::Miss,
        "the stale entry is gone"
    );
    assert_eq!(cache.get("a.b", &fp("2")).unwrap().into_bytes().unwrap(), b"one");
    assert_eq!(cache.put("a.b", &fp("3"), b"two").unwrap(), Replaced::Different);
    let names = files(&cache);
    let entries_of = |item: &str| names.iter().filter(|n| n.starts_with(&format!("{item}."))).count();
    assert_eq!(names.len(), 3, "one entry per item, no temp files: {names:?}");
    assert!(
        names
            .iter()
            .all(|n| n.ends_with(ENTRY_SUFFIX) && !n.ends_with(TEMP_SUFFIX))
    );
    assert_eq!(
        cache.get("a.b.c", &fp("1")).unwrap().into_bytes().unwrap(),
        b"other item"
    );
    assert_eq!(
        cache.get("x.a.b", &fp("1")).unwrap().into_bytes().unwrap(),
        b"other item"
    );
    assert_eq!(entries_of("x"), 1);
}

#[test]
fn corrupt_entries_are_reported_misses() {
    let root = test_root("corrupt_entries_are_reported_misses");
    let cache = Cache::open(&root, TOOL).unwrap();
    cache.put("a.b", &fp("1"), b"payload").unwrap();
    let path = cache.entry_path("a.b", &fp("1")).unwrap();
    let good = fs::read(&path).unwrap();
    let corrupt = |bytes: &[u8], reason: CorruptReason| {
        fs::write(&path, bytes).unwrap();
        match cache.get("a.b", &fp("1")).unwrap() {
            Lookup::Corrupt(warning) => {
                assert_eq!(warning.reason, reason);
                assert_eq!(warning.path, path);
                assert!(warning.to_string().contains("corrupt entry"), "{warning}");
            }
            other => panic!("{reason:?}: {other:?}"),
        }
    };
    corrupt(&good[..HEADER_BYTES - 1], CorruptReason::Truncated);
    corrupt(&[b"XXXXXXXX", &good[8..]].concat(), CorruptReason::BadMagic);
    corrupt(&good[..good.len() - 1], CorruptReason::BadLength);
    let mut flipped = good.clone();
    *flipped.last_mut().unwrap() ^= 1;
    corrupt(&flipped, CorruptReason::BadDigest);
    // A put reads only the earlier entries' headers, so it sees a bad header (not a bad payload).
    corrupt(&[b"XXXXXXXX", &good[8..]].concat(), CorruptReason::BadMagic);
    assert!(matches!(
        cache.put("a.b", &fp("2"), b"payload").unwrap(),
        Replaced::Corrupt(_)
    ));
    assert!(!path.exists(), "the corrupt entry is replaced");
    assert_eq!(files(&cache).len(), 1);
    let path = cache.entry_path("a.b", &fp("2")).unwrap();
    fs::write(&path, b"garbage").unwrap();
    let over = cache.put("a.b", &fp("2"), b"payload").unwrap();
    assert_eq!(
        over,
        Replaced::Nothing,
        "an entry at the same fingerprint is overwritten, not compared"
    );
    assert_eq!(cache.get("a.b", &fp("2")).unwrap().into_bytes().unwrap(), b"payload");
}

#[test]
fn item_names_never_collide() {
    let root = test_root("item_names_never_collide");
    let cache = Cache::open(&root, TOOL).unwrap();
    let items = ["Roof", "roof", "%52oof", "a/b", "a%2fb", ".x", "%2ex", "a b", "é"];
    for (index, item) in items.iter().enumerate() {
        cache.put(item, &fp("1"), index.to_string().as_bytes()).unwrap();
    }
    assert_eq!(files(&cache).len(), items.len());
    for (index, item) in items.iter().enumerate() {
        let path = cache.entry_path(item, &fp("1")).unwrap();
        assert_eq!(path.parent().unwrap(), cache.dir(), "{item}");
        let name = path.file_name().unwrap().to_str().unwrap();
        assert!(!name.starts_with('.'), "no hidden entry: {name}");
        assert!(name.bytes().all(|b| !b.is_ascii_uppercase()), "{name}");
        let bytes = cache.get(item, &fp("1")).unwrap().into_bytes().unwrap();
        assert_eq!(bytes, index.to_string().as_bytes(), "{item}");
    }
}

#[test]
fn entries_live_under_the_roots_cache_folder() {
    let root = test_root("entries_live_under_the_roots_cache_folder");
    let cache = Cache::open(&root, TOOL).unwrap();
    assert_eq!(cache.dir(), root.join(CACHE_DIR).join(TOOL));
    cache.put("a.b", &fp("1"), b"x").unwrap();
    let path = cache.entry_path("a.b", &fp("1")).unwrap();
    assert!(path.starts_with(root.join(CACHE_DIR)), "{}", path.display());
    assert!(path.is_file());
    let ignore = fs::read_to_string(Path::new(env!("CARGO_MANIFEST_DIR")).join(GITIGNORE)).unwrap();
    assert!(
        ignore.lines().any(|line| line.trim() == GITIGNORE_LINE),
        "the repo's .gitignore names {GITIGNORE_LINE}"
    );
}

#[test]
fn clear_removes_every_entry() {
    let root = test_root("clear_removes_every_entry");
    let cache = Cache::open(&root, TOOL).unwrap();
    cache.put("a.b", &fp("1"), b"x").unwrap();
    cache.clear().unwrap();
    assert!(!cache.dir().exists());
    assert!(root.join(CACHE_DIR).is_dir(), "only the tool's folder goes");
    assert_eq!(cache.get("a.b", &fp("1")).unwrap(), Lookup::Miss);
}

#[test]
fn bad_names_are_errors() {
    let root = test_root("bad_names_are_errors");
    for tool in ["", "Tool", "a.b", "a/b", ".."] {
        assert!(
            matches!(Cache::open(&root, tool), Err(CacheError::BadTool(_))),
            "{tool}"
        );
    }
    let cache = Cache::open(&root, TOOL).unwrap();
    assert!(matches!(cache.get("", &fp("1")), Err(CacheError::EmptyItem)));
    let long = "a".repeat(cache::MAX_ITEM_BYTES + 1);
    assert!(matches!(
        cache.put(&long, &fp("1"), b"x"),
        Err(CacheError::ItemTooLong(_))
    ));
}
