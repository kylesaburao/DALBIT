//! The data map is complete and true: every file in each crate's `data/` and `oracle/` folder has one entry, no entry
//! is Rust source, each entry's file exists (a source outside the workspace too), and each program it names is the
//! crate's `tests/<name>.rs`. Run: `cargo test -p checkset --test data` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};

use checkset::data::{CODE_EXT, DATA_DIRS, MAP, OUTSIDE, Readers, entry, outside_sources};

/// A test program's file in its crate.
const TESTS_DIR: &str = "tests";

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("..")
}

/// Every file under `dir`, as a path from the workspace root.
fn files_under(dir: &Path, from: &Path, out: &mut Vec<String>) {
    for item in fs::read_dir(dir).unwrap() {
        let path = item.unwrap().path();
        if path.is_dir() {
            files_under(&path, from, out);
        } else {
            out.push(path.strip_prefix(from).unwrap().to_string_lossy().into_owned());
        }
    }
}

#[test]
fn every_data_and_oracle_file_is_mapped() {
    let root = root();
    let mut found = Vec::new();
    for krate in fs::read_dir(&root).unwrap() {
        let krate = krate.unwrap().path();
        for dir in DATA_DIRS {
            let folder = krate.join(dir);
            if folder.is_dir() {
                files_under(&folder, &root, &mut found);
            }
        }
    }
    assert!(!found.is_empty());
    let unmapped: Vec<&String> = found.iter().filter(|path| entry(path).is_none()).collect();
    assert!(unmapped.is_empty(), "unmapped: {unmapped:?}");
    let inside: BTreeSet<&str> = MAP
        .iter()
        .map(|entry| entry.path)
        .filter(|path| !path.starts_with(OUTSIDE))
        .collect();
    let found: BTreeSet<&str> = found.iter().map(String::as_str).collect();
    assert_eq!(inside, found, "a mapped file that isn't in a data or oracle folder");
}

#[test]
fn every_entry_is_one_existing_non_code_file() {
    let root = root();
    let mut seen = BTreeSet::new();
    for entry in MAP {
        assert!(seen.insert(entry.path), "{} is mapped twice", entry.path);
        assert!(!entry.path.ends_with(CODE_EXT), "{}", entry.path);
        assert!(root.join(entry.path).is_file(), "{} doesn't exist", entry.path);
    }
    assert!(outside_sources().count() > 0);
}

#[test]
fn every_mapped_program_exists() {
    let root = root();
    for entry in MAP {
        if let Readers::Programs(names) = entry.readers {
            assert!(!names.is_empty(), "{} names no program", entry.path);
            for name in names {
                let file = root.join(entry.krate).join(TESTS_DIR).join(format!("{name}{CODE_EXT}"));
                assert!(file.is_file(), "{}: no {}", entry.path, file.display());
            }
        }
    }
}
