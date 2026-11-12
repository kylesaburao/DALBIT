//! Hashes this crate's sources, the cache, common and whichsuites crates' sources and the workspace's `Cargo.lock`
//! into `CODE_HASH`, the runner's part of every result-cache key: a change to how suites are found, walked, run, judged
//! or keyed is a miss.
//!
//! The crate's folder is read from `CARGO_MANIFEST_DIR` when the script runs, never with `env!`: every worktree shares
//! one target folder, and Cargo reuses the compiled script across checkouts, so a path baked in at compile time would
//! hash the sources of whichever checkout compiled it, and fail once that checkout is removed.

use std::error::Error;
use std::path::PathBuf;

/// The source folders hashed, relative to this crate's folder.
const CODE_DIRS: [&str; 4] = ["src", "../cache/src", "../common/src", "../whichsuites/src"];
/// The environment variable the crate reads with `env!`.
const CODE_HASH_VAR: &str = "CODE_HASH";
/// The variable Cargo sets to the crate's folder for each run of the script.
const MANIFEST_DIR_VAR: &str = "CARGO_MANIFEST_DIR";

fn main() -> Result<(), Box<dyn Error>> {
    let manifest = std::env::var_os(MANIFEST_DIR_VAR)
        .map(PathBuf::from)
        .ok_or_else(|| format!("{MANIFEST_DIR_VAR} is unset: run this build script through Cargo"))?;
    let dirs: Vec<_> = CODE_DIRS.iter().map(|dir| manifest.join(dir)).collect();
    let lock = manifest.join(cache::WORKSPACE_LOCK);
    let hash = cache::code_hash_with_files(&dirs, &[(cache::CARGO_LOCK, &lock)])?;
    for path in dirs.iter().chain([&lock]) {
        println!("cargo:rerun-if-changed={}", path.display());
    }
    println!("cargo:rustc-env={CODE_HASH_VAR}={}", hash.to_hex());
    Ok(())
}
