//! Hashes the sources whose code shapes the facades into `CODE_HASH`, their code fingerprint: this crate's `src` and that
//! of every path dependency in its `[dependencies]` closure (`cache::code_closure_of`, read from the manifests), the
//! data files cut from the study, the interface band's copied rows, the junction's, the hall's and the sky car bays'
//! tables (`data/`, which the crate embeds), and the workspace's `Cargo.lock`. Cargo reruns it when any of those
//! folders, files, the closure's manifests or the lock changes.

use std::error::Error;
use std::path::PathBuf;

/// The environment variable the crate reads with `env!`.
const CODE_HASH_VAR: &str = "CODE_HASH";
/// The data files cut from the study, the interface band's rows copied from today's Towers page, the junction's
/// table cut from b7's accepted artifact, the hall's cut from gust-hall's and the sky car bays' made from the accepted
/// bays page's model (relative to the crate's folder), each hashed under its path.
const DATA_FILES: [&str; 8] = [
    "data/park.json",
    "data/ceil.rle",
    "data/site.json",
    "data/spec.sha256",
    "data/interface_rows.json",
    "data/junction_pieces.json",
    "data/hall_pieces.json",
    "data/skycar_pieces.json",
];

fn main() -> Result<(), Box<dyn Error>> {
    // Read when the script runs, not baked in when it compiles: a shared target dir reuses the compiled script for
    // every checkout, and each must hash its own sources.
    let manifest = PathBuf::from(std::env::var(cache::MANIFEST_DIR_VAR)?);
    let closure = cache::code_closure_of(&manifest)?;
    let lock = manifest.join(cache::WORKSPACE_LOCK);
    let mut files = vec![(cache::CARGO_LOCK, lock)];
    files.extend(DATA_FILES.map(|name| (name, manifest.join(name))));
    let hash = cache::code_hash_with_files(&closure.dirs, &files)?;
    for path in closure
        .dirs
        .iter()
        .chain(&closure.manifests)
        .chain(files.iter().map(|(_, path)| path))
    {
        println!("cargo:rerun-if-changed={}", path.display());
    }
    println!("cargo:rustc-env={CODE_HASH_VAR}={}", hash.to_hex());
    Ok(())
}
