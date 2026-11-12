//! The nodes' code hash covers their whole build path: the closure `build.rs` hashes reaches datum and kit (whose values
//! the forms and joints are computed from) through the manifests, and `CODE_HASH` is that closure's hash with the
//! workspace's `Cargo.lock`.
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::PathBuf;

use cache::{CARGO_LOCK, Fingerprint, MANIFEST_DIR_VAR, SRC_DIR, WORKSPACE_LOCK, code_dirs_of, code_hash_with_files};
use seoul_towers::nodes::CODE_HASH;

/// Crates the nodes' outputs depend on, which the closure must hold.
const BUILD_PATH: [&str; 6] = ["seoul-towers", "seoul-core", "seoul-towerkit", "datum", "kit", "geom"];

#[test]
fn the_code_hash_covers_datum_and_kit() {
    let manifest = PathBuf::from(std::env::var(MANIFEST_DIR_VAR).unwrap());
    let dirs = code_dirs_of(&manifest).unwrap();
    let workspace = manifest.parent().unwrap().canonicalize().unwrap();
    for krate in BUILD_PATH {
        assert!(
            dirs.contains(&workspace.join(krate).join(SRC_DIR)),
            "{krate} is in the closure: {dirs:?}"
        );
    }
    let lock = manifest.join(WORKSPACE_LOCK);
    let expected = code_hash_with_files(&dirs, &[(CARGO_LOCK, &lock)]).unwrap();
    assert_eq!(Fingerprint::from_hex(CODE_HASH).unwrap(), expected);
}
