//! The cache's entries: a missing folder is a miss, hits need the exact fingerprint, a put replaces the item's other
//! entries (and only that item's) while a keyed put replaces nothing, corrupt entries are reported misses, names never collide, and every entry lives
//! under `<root>/cache/`, which the repo's `.gitignore` names; every worktree resolves to the main checkout's shared
//! cache, and writers of one item in parallel never delete a newer entry or fail on one that vanished. Every root is a fresh folder under the target's temp
//! dir.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;
use std::time::{Duration, SystemTime};

use cache::{
    CACHE_DIR, Cache, CacheError, CorruptReason, ENTRY_SUFFIX, Fingerprint, HEADER_BYTES, Lookup, Replaced,
    TEMP_SUFFIX, shared_root,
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
fn put_keyed_writes_one_entry_and_deletes_nothing() {
    let root = test_root("put_keyed_writes_one_entry_and_deletes_nothing");
    let cache = Cache::open(&root, TOOL).unwrap();
    cache.put_keyed("a.b", &fp("1"), b"one").unwrap();
    cache.put_keyed("a.b", &fp("2"), b"two").unwrap();
    cache.put_keyed("a.b", &fp("2"), b"again").unwrap();
    assert_eq!(cache.get("a.b", &fp("1")).unwrap().into_bytes().unwrap(), b"one");
    assert_eq!(
        cache.get("a.b", &fp("2")).unwrap().into_bytes().unwrap(),
        b"again",
        "the same fingerprint is overwritten"
    );
    let names = files(&cache);
    assert_eq!(names.len(), 2, "the other fingerprint stays, no temp files: {names:?}");
    assert!(names.iter().all(|n| n.ends_with(ENTRY_SUFFIX)));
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

// The shared cache: every worktree of a repo resolves to the main checkout's `cache/`, and writers of one item in
// parallel never delete a newer entry or fail on one that vanished.

/// The tool name the shared-cache tests cache under.
const SHARED_TOOL: &str = "shared-test";

fn shared_test_root(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR"))
        .join("cache-shared-tests")
        .join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir.canonicalize().unwrap()
}

fn git(dir: &Path, args: &[&str]) {
    let status = Command::new("git")
        .args([
            "-c",
            "user.name=cache-test",
            "-c",
            "user.email=cache-test@invalid",
            "-c",
            "commit.gpgsign=false",
        ])
        .args(args)
        .current_dir(dir)
        .status()
        .unwrap();
    assert!(status.success(), "git {args:?}");
}

#[test]
fn a_linked_worktree_resolves_to_the_main_checkout() {
    let root = shared_test_root("worktree");
    let main = root.join("main");
    fs::create_dir_all(main.join("sub")).unwrap();
    fs::write(main.join("sub/file.txt"), "x").unwrap();
    git(&main, &["init", "-q"]);
    git(&main, &["add", "-A"]);
    git(&main, &["commit", "-qm", "first"]);
    git(&main, &["worktree", "add", "-q", "--detach", "../linked"]);
    let linked = root.join("linked");
    assert_eq!(shared_root(&main).unwrap(), main);
    assert_eq!(shared_root(&main.join("sub")).unwrap(), main);
    assert_eq!(shared_root(&linked).unwrap(), main);
    assert_eq!(shared_root(&linked.join("sub")).unwrap(), main);
    let cache = Cache::open_shared(&linked, SHARED_TOOL).unwrap();
    assert_eq!(cache.dir(), main.join(CACHE_DIR).join(SHARED_TOOL));
}

#[test]
fn a_newer_entry_from_another_writer_is_kept() {
    let root = shared_test_root("newer");
    let cache = Cache::open(&root, SHARED_TOOL).unwrap();
    cache.put("item", &fp("old"), b"old").unwrap();
    // Another process's entry, written after the put below starts: its time is in the future.
    cache.put("other", &fp("theirs"), b"theirs").unwrap();
    let theirs = cache.entry_path("item", &fp("theirs")).unwrap();
    fs::rename(cache.entry_path("other", &fp("theirs")).unwrap(), &theirs).unwrap();
    let later = SystemTime::now() + Duration::from_secs(3600);
    fs::File::options()
        .write(true)
        .open(&theirs)
        .unwrap()
        .set_modified(later)
        .unwrap();
    cache.put("item", &fp("mine"), b"mine").unwrap();
    assert!(
        matches!(cache.get("item", &fp("old")).unwrap(), Lookup::Miss),
        "the older entry goes"
    );
    assert!(
        matches!(cache.get("item", &fp("theirs")).unwrap(), Lookup::Hit { .. }),
        "the newer entry stays"
    );
    assert!(matches!(cache.get("item", &fp("mine")).unwrap(), Lookup::Hit { .. }));
}

#[test]
fn writers_of_one_item_in_parallel_never_fail() {
    const WRITERS: usize = 8;
    const PUTS: usize = 40;
    let root = shared_test_root("parallel");
    let cache = Cache::open(&root, SHARED_TOOL).unwrap();
    std::thread::scope(|scope| {
        for writer in 0..WRITERS {
            let cache = &cache;
            scope.spawn(move || {
                for put in 0..PUTS {
                    let key = format!("{writer}-{put}");
                    cache.put("item", &fp(&key), key.as_bytes()).unwrap();
                }
            });
        }
    });
    let mut left = 0;
    for writer in 0..WRITERS {
        for put in 0..PUTS {
            let key = format!("{writer}-{put}");
            match cache.get("item", &fp(&key)).unwrap() {
                Lookup::Hit { bytes, .. } => {
                    assert_eq!(bytes, key.as_bytes());
                    left += 1;
                }
                Lookup::Miss => {}
                Lookup::Corrupt(warning) => panic!("a corrupt entry: {warning:?}"),
            }
        }
    }
    assert!(left >= 1, "the item keeps an entry");
    let temps = fs::read_dir(cache.dir())
        .unwrap()
        .filter(|e| e.as_ref().unwrap().file_name().to_string_lossy().ends_with(TEMP_SUFFIX));
    assert_eq!(temps.count(), 0, "no temp file is left behind");
}

#[test]
fn partitioned_writers_and_readers_share_only_their_item() {
    let root = test_root("partitioned");
    let flat = Cache::open(&root, TOOL).unwrap();
    flat.put("item", &fp("0"), b"legacy").unwrap();
    let cache = flat.by_item();
    assert_eq!(cache.get("item", &fp("0")).unwrap(), Lookup::Miss);
    assert_eq!(cache.put("item", &fp("0"), b"x").unwrap(), Replaced::Nothing);
    assert_eq!(cache.put("item", &fp("1"), b"x").unwrap(), Replaced::Same);
    assert_eq!(cache.put("item", &fp("2"), b"y").unwrap(), Replaced::Different);
    std::thread::scope(|scope| {
        for i in 0..8 {
            let view = flat.by_item();
            scope.spawn(move || {
                for j in 0..10 {
                    let key = format!("worker{i}-{j}");
                    view.put("item", &fp(&key), key.as_bytes()).unwrap();
                    match view.get("item", &fp(&key)).unwrap() {
                        Lookup::Hit { bytes, .. } => assert_eq!(bytes, key.as_bytes()),
                        Lookup::Miss => {}
                        Lookup::Corrupt(w) => panic!("{w}"),
                    }
                }
            });
        }
    });
    let path = cache.entry_path("item", &fp("0")).unwrap();
    assert_eq!(fs::read_dir(path.parent().unwrap()).unwrap().count(), 1);
    assert_eq!(flat.get("item", &fp("0")).unwrap().into_bytes().unwrap(), b"legacy");
}
