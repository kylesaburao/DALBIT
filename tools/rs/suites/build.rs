//! Hashes this crate's sources, the cache, common and whichsuites crates' sources and the workspace's `Cargo.lock`
//! into `CODE_HASH`, the runner's part of every result-cache key: a change to how suites are found, walked, run, judged
//! or keyed is a miss.

use std::error::Error;
use std::path::Path;

/// The source folders hashed, relative to this crate's folder.
const CODE_DIRS: [&str; 4] = ["src", "../cache/src", "../common/src", "../whichsuites/src"];
/// The environment variable the crate reads with `env!`.
const CODE_HASH_VAR: &str = "CODE_HASH";

fn main() -> Result<(), Box<dyn Error>> {
    let manifest = Path::new(env!("CARGO_MANIFEST_DIR"));
    let dirs: Vec<_> = CODE_DIRS.iter().map(|dir| manifest.join(dir)).collect();
    let lock = manifest.join(cache::WORKSPACE_LOCK);
    let hash = cache::code_hash_with_files(&dirs, &[(cache::CARGO_LOCK, &lock)])?;
    for path in dirs.iter().chain([&lock]) {
        println!("cargo:rerun-if-changed={}", path.display());
    }
    println!("cargo:rustc-env={CODE_HASH_VAR}={}", hash.to_hex());
    Ok(())
}
