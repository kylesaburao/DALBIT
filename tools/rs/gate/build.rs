//! Hashes this crate's sources into `CODE_HASH`, the "gate's own constants" part of every cache key: any change to
//! the gate's code (a constant, a count, a parser, the payload format) changes the hash, so every entry misses.

use std::error::Error;
use std::path::Path;

/// The source folders hashed, relative to this crate's folder.
const CODE_DIRS: [&str; 1] = ["src"];
/// The environment variable the crate reads with `env!`.
const CODE_HASH_VAR: &str = "CODE_HASH";

fn main() -> Result<(), Box<dyn Error>> {
    let manifest = Path::new(env!("CARGO_MANIFEST_DIR"));
    let dirs: Vec<_> = CODE_DIRS.iter().map(|dir| manifest.join(dir)).collect();
    let hash = cache::code_hash(&dirs)?;
    for dir in &dirs {
        println!("cargo:rerun-if-changed={}", dir.display());
    }
    println!("cargo:rustc-env={CODE_HASH_VAR}={}", hash.to_hex());
    Ok(())
}
