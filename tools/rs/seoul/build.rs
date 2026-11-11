//! Hashes the sources whose code shapes the plan's outputs (the binary's nodes) into `CODE_HASH`, their code
//! fingerprint: this crate's `src` and that of every path dependency in its `[dependencies]` closure
//! (`cache::code_closure_of`, read from the manifests, so a datum, kit or geometry change is a miss), and the
//! workspace's `Cargo.lock`. Cargo reruns it when any of those folders, the closure's manifests or the lock changes.

use std::error::Error;
use std::path::PathBuf;

/// The environment variable the crate reads with `env!`.
const CODE_HASH_VAR: &str = "CODE_HASH";

fn main() -> Result<(), Box<dyn Error>> {
    // Read when the script runs, not baked in when it compiles: a shared target dir reuses the compiled script for
    // every checkout, and each must hash its own sources.
    let manifest = PathBuf::from(std::env::var(cache::MANIFEST_DIR_VAR)?);
    let closure = cache::code_closure_of(&manifest)?;
    let lock = manifest.join(cache::WORKSPACE_LOCK);
    let hash = cache::code_hash_with_files(&closure.dirs, &[(cache::CARGO_LOCK, &lock)])?;
    for path in closure.dirs.iter().chain(&closure.manifests).chain([&lock]) {
        println!("cargo:rerun-if-changed={}", path.display());
    }
    println!("cargo:rustc-env={CODE_HASH_VAR}={}", hash.to_hex());
    Ok(())
}
