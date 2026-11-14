//! The data map is complete and true: every file in each crate's `data/` and `oracle/` folder has one entry, no entry
//! is Rust source, each entry's file exists (each `outside.txt` line too, from the repository's top), and each program
//! it names is the crate's `tests/<name>.rs`; and `tools/land.sh` reads `outside.txt` itself, naming none of its paths.
//! Run: `cargo test -p checkset --test data` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeSet;
use std::fs;
use std::path::{Path, PathBuf};
use std::process::Command;

use checkset::data::{CODE_EXT, DATA_DIRS, MAP, OUTSIDE_READERS, Readers, TOP, entry, outside_sources};

/// A test program's file in its crate.
const TESTS_DIR: &str = "tests";
/// The outside sources' file, beside the manifest.
const OUTSIDE_NAME: &str = "outside.txt";
/// land.sh, from the repository's top.
const LAND: &str = "tools/land.sh";

fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("..")
}

/// The repository's top.
fn top() -> PathBuf {
    let out = Command::new("git")
        .args(["rev-parse", "--show-toplevel"])
        .current_dir(env!("CARGO_MANIFEST_DIR"))
        .output()
        .unwrap();
    assert!(out.status.success());
    PathBuf::from(String::from_utf8(out.stdout).unwrap().trim())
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
    let inside: BTreeSet<&str> = MAP.iter().map(|entry| entry.path).collect();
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
    let top = top();
    assert_eq!(outside_sources().count(), OUTSIDE_READERS.len());
    for source in outside_sources() {
        assert!(top.join(source).is_file(), "outside.txt: {source} doesn't exist");
        let entry = entry(&format!("{TOP}{source}")).unwrap();
        assert_eq!(entry.path, source);
    }
}

#[test]
fn land_sh_reads_outside_txt_and_names_none_of_its_paths() {
    let top = top();
    let file = Path::new(env!("CARGO_MANIFEST_DIR")).join(OUTSIDE_NAME);
    let from_top = file.canonicalize().unwrap();
    let from_top = from_top.strip_prefix(top.canonicalize().unwrap()).unwrap();
    let land = fs::read_to_string(top.join(LAND)).unwrap();
    assert!(
        land.contains(&*from_top.to_string_lossy()),
        "{LAND} doesn't name {}",
        from_top.display()
    );
    for source in outside_sources() {
        assert!(!land.contains(source), "{LAND} copies {source}");
    }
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
