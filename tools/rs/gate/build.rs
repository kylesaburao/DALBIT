//! Hashes this crate's and the cache crate's sources and the workspace's `Cargo.lock` into `CODE_HASH`, the "gate's own
//! constants" part of every cache key: any change to the gate's code (a constant, a count, a parser, the payload
//! format), to the cache crate's entry format or to a dependency's locked version changes the hash, so every entry
//! misses.
//!
//! The crate's folder is read from `CARGO_MANIFEST_DIR` when the script runs, never with `env!`: every worktree shares
//! one target folder, and Cargo reuses the compiled script across checkouts, so a path baked in at compile time would
//! hash the sources of whichever checkout compiled it, and fail once that checkout is removed.

use std::error::Error;
use std::path::PathBuf;

/// The source folders hashed, relative to this crate's folder.
const CODE_DIRS: [&str; 2] = ["src", "../cache/src"];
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
