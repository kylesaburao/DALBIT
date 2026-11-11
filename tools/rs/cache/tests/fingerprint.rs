//! Fingerprints and the builder: hex round trips, field separation, float bits, and the code hash (sorted relative
//! paths and contents, independent of where the folder is).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::fs;
use std::path::{Path, PathBuf};

use cache::{
    CARGO_LOCK, CacheError, FINGERPRINT_HEX_LEN, Fingerprint, FingerprintBuilder, SHORT_HEX_LEN, code_hash,
    code_hash_with_files,
};

/// The domain the tests build in.
const DOMAIN: &str = "test.domain";

fn test_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join("cache-tests").join(name);
    if dir.exists() {
        fs::remove_dir_all(&dir).unwrap();
    }
    fs::create_dir_all(&dir).unwrap();
    dir
}

#[test]
fn hex_round_trip_and_short_form() {
    let fp = Fingerprint::of_bytes(b"hello");
    let hex = fp.to_hex();
    assert_eq!(hex.len(), FINGERPRINT_HEX_LEN);
    // The sha256 of "hello", from `printf hello | shasum -a 256`.
    assert_eq!(hex, "2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824");
    assert_eq!(Fingerprint::from_hex(&hex).unwrap(), fp);
    assert_eq!(fp.short(), hex[..SHORT_HEX_LEN]);
    assert_eq!(fp.to_string(), hex);
    for bad in ["", "zz", &hex.to_uppercase(), &hex[1..], &format!("{hex}0")] {
        assert!(
            matches!(Fingerprint::from_hex(bad), Err(CacheError::BadHex(_))),
            "{bad}"
        );
    }
}

#[test]
fn fields_are_separated() {
    let split = |a: &str, b: &str| FingerprintBuilder::new(DOMAIN).str(a).str(b).finish();
    assert_ne!(split("ab", "c"), split("a", "bc"));
    assert_eq!(split("ab", "c"), split("ab", "c"));
    let as_str = FingerprintBuilder::new(DOMAIN).str("x").finish();
    let as_bytes = FingerprintBuilder::new(DOMAIN).bytes(b"x").finish();
    assert_ne!(as_str, as_bytes);
    assert_ne!(
        FingerprintBuilder::new(DOMAIN).u64(1).finish(),
        FingerprintBuilder::new(DOMAIN).i64(1).finish()
    );
    assert_ne!(
        FingerprintBuilder::new(DOMAIN).str("x").finish(),
        FingerprintBuilder::new("other.domain").str("x").finish()
    );
    let inner = Fingerprint::of_bytes(b"inner");
    assert_ne!(
        FingerprintBuilder::new(DOMAIN).fingerprint(&inner).finish(),
        FingerprintBuilder::new(DOMAIN).bytes(inner.as_bytes()).finish()
    );
}

#[test]
fn floats_hash_by_bits() {
    let of = |v: f64| FingerprintBuilder::new(DOMAIN).f64(v).finish();
    assert_ne!(of(0.0), of(-0.0));
    assert_eq!(of(1.5), of(1.5));
    assert_ne!(of(1.5), of(1.5000000000000002));
}

fn write(path: &Path, text: &str) {
    fs::create_dir_all(path.parent().unwrap()).unwrap();
    fs::write(path, text).unwrap();
}

#[test]
fn code_hash_reads_sorted_relative_rs_files() {
    let one = test_dir("code_hash_one");
    let two = test_dir("code_hash_two");
    for dir in [&one, &two] {
        write(&dir.join("lib.rs"), "pub mod a;");
        write(&dir.join("a/mod.rs"), "pub fn f() {}");
        write(&dir.join("notes.txt"), "ignored");
    }
    fs::write(two.join("notes.txt"), "a different note").unwrap();
    let first = code_hash(&[&one]).unwrap();
    assert_eq!(first, code_hash(&[&two]).unwrap(), "same sources in another folder");
    fs::write(two.join("a/mod.rs"), "pub fn g() {}").unwrap();
    assert_ne!(first, code_hash(&[&two]).unwrap(), "changed contents");
    fs::write(two.join("a/mod.rs"), "pub fn f() {}").unwrap();
    fs::rename(two.join("a/mod.rs"), two.join("a/other.rs")).unwrap();
    assert_ne!(first, code_hash(&[&two]).unwrap(), "renamed file");
    fs::rename(two.join("a/other.rs"), two.join("a/mod.rs")).unwrap();
    assert_eq!(first, code_hash(&[&two]).unwrap());
    assert_ne!(code_hash(&[&one, &two]).unwrap(), code_hash(&[&one]).unwrap());
    let missing = one.join("missing");
    assert!(matches!(code_hash(&[&missing]), Err(CacheError::Io { .. })));
}

#[test]
fn code_hash_with_files_covers_named_files() {
    let (one, two) = (test_dir("code_files_one"), test_dir("code_files_two"));
    for dir in [&one, &two] {
        write(&dir.join("src/lib.rs"), "pub fn f() {}");
        write(
            &dir.join("Cargo.lock"),
            "version = 4\n[[package]]\nname = \"sha2\"\nversion = \"0.10.8\"\n",
        );
    }
    let hash = |dir: &Path| code_hash_with_files(&[dir.join("src")], &[(CARGO_LOCK, dir.join("Cargo.lock"))]).unwrap();
    let first = hash(&one);
    assert_eq!(first, hash(&two), "the same sources and lock in another folder");
    assert_ne!(first, code_hash(&[one.join("src")]).unwrap(), "the lock is in it");
    fs::write(
        two.join("Cargo.lock"),
        "version = 4\n[[package]]\nname = \"sha2\"\nversion = \"0.10.9\"\n",
    )
    .unwrap();
    assert_ne!(first, hash(&two), "a dependency's version changed");
    let relabelled = code_hash_with_files(&[one.join("src")], &[("other.lock", one.join("Cargo.lock"))]).unwrap();
    assert_ne!(first, relabelled, "the label is in it");
    let missing = code_hash_with_files(&[one.join("src")], &[(CARGO_LOCK, one.join("missing.lock"))]);
    assert!(matches!(missing, Err(CacheError::Io { .. })));
}
