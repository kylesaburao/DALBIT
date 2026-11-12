//! The Below pages before GUST's service lift was re-placed, for the tests whose oracle is GUST's lift where the Python
//! placed it: the pages at [`UNMOVED`] (NEEDLE's lift already moved, GUST's not), committed byte for byte under
//! [`FIXTURE`] (its README says how they were made), copied under a scratch repo beside the Kit files and the archive
//! the node reads.
#![allow(clippy::unwrap_used, clippy::expect_used, dead_code)]

use std::path::{Path, PathBuf};

use kit::Kit;
use seoul_below::node::PAGES_DIR;
use seoul_below::pages::Pages;

/// The commit whose Below pages hold GUST's lift unmoved (b5r-64-shaft, NEEDLE's move and the heads fact): the
/// fixture's source.
pub const UNMOVED: &str = "7637f6d50";
/// The fixture folder, under the crate.
const FIXTURE: &str = "tests/fixtures/unmoved";
/// Each fixture file and the page name the node reads it under.
const FILES: [(&str, &str); 5] = [
    ("below_0.luau.txt", "SeoulPlanBelow.luau"),
    ("below_1.luau.txt", "SeoulPlanBelow1.luau"),
    ("below_2.luau.txt", "SeoulPlanBelow2.luau"),
    ("below_3.luau.txt", "SeoulPlanBelow3.luau"),
    ("below_4.luau.txt", "SeoulPlanBelow4.luau"),
];

/// The repo.
pub fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// Copies a folder's files and folders under `to`.
fn copy_tree(from: &Path, to: &Path) {
    std::fs::create_dir_all(to).unwrap();
    for e in std::fs::read_dir(from).unwrap() {
        let e = e.unwrap();
        if e.file_type().unwrap().is_dir() {
            copy_tree(&e.path(), &to.join(e.file_name()));
        } else {
            std::fs::copy(e.path(), to.join(e.file_name())).unwrap();
        }
    }
}

/// A scratch repo `name` under cargo's test scratch space with the Kit files, the archive and the pages at
/// [`UNMOVED`].
pub fn root(name: &str) -> PathBuf {
    let root = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    if root.exists() {
        std::fs::remove_dir_all(&root).unwrap();
    }
    for file in Kit::load(&repo()).unwrap().files() {
        let to = root.join(file);
        std::fs::create_dir_all(to.parent().unwrap()).unwrap();
        std::fs::copy(repo().join(file), to).unwrap();
    }
    let archive = seoul_core::archive::ARCHIVE;
    copy_tree(&repo().join(archive), &root.join(archive));
    let pages = root.join(PAGES_DIR);
    std::fs::create_dir_all(&pages).unwrap();
    let fixture = Path::new(env!("CARGO_MANIFEST_DIR")).join(FIXTURE);
    for (from, to) in FILES {
        std::fs::copy(fixture.join(from), pages.join(to)).unwrap();
    }
    root
}

/// The pages at [`UNMOVED`] under the scratch repo `root`.
pub fn pages(root: &Path) -> Pages {
    Pages::read(&root.join(PAGES_DIR)).unwrap()
}
