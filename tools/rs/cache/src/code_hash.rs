//! [`code_hash`]: one fingerprint of a crate's Rust sources, for a node's key, so a code change misses the cache.

use std::fs;
use std::io;
use std::path::{Path, PathBuf};

use crate::error::CacheError;
use crate::fingerprint::{Fingerprint, FingerprintBuilder};

/// The domain of a code hash.
const CODE_HASH_DOMAIN: &str = "cache.code_hash";
/// The extension of the files hashed.
const RUST_EXTENSION: &str = "rs";
/// Joins a relative path's parts, the same on every system.
const PATH_SEPARATOR: &str = "/";

/// The fingerprint of every `.rs` file under `dirs`: for each folder in the given order, its position, then its files
/// sorted by their `/`-separated path relative to it, each path with its contents. Absolute paths never enter the
/// hash, so every worktree and machine gets the same value for the same sources. A missing folder is an error.
///
/// A crate uses it from its `build.rs` (with `cache` under `[build-dependencies]`): hash its own `src` folder and
/// those of the crates whose code shapes its outputs, then hand the hex to the crate and tell Cargo when to rerun:
///
/// ```no_run
/// # fn main() -> Result<(), Box<dyn std::error::Error>> {
/// use std::path::Path;
/// let manifest = Path::new(env!("CARGO_MANIFEST_DIR"));
/// let dirs = [manifest.join("src"), manifest.join("../cache/src")];
/// let hash = cache::code_hash(&dirs)?;
/// for dir in &dirs {
///     println!("cargo:rerun-if-changed={}", dir.display());
/// }
/// println!("cargo:rustc-env=CODE_HASH={}", hash.to_hex());
/// # Ok(())
/// # }
/// ```
///
/// The crate then reads `env!("CODE_HASH")` and parses it with [`crate::Fingerprint::from_hex`]. Cargo reruns the
/// script when any file under a `rerun-if-changed` folder changes. The graph crate's own `build.rs` is a working
/// example.
pub fn code_hash<P: AsRef<Path>>(dirs: &[P]) -> Result<Fingerprint, CacheError> {
    let mut builder = FingerprintBuilder::new(CODE_HASH_DOMAIN).u64(dirs.len() as u64);
    for (index, dir) in dirs.iter().enumerate() {
        let mut files = Vec::new();
        collect(dir.as_ref(), dir.as_ref(), &mut files)?;
        files.sort();
        builder = builder.u64(index as u64).u64(files.len() as u64);
        for (relative, path) in files {
            let contents = fs::read(&path).map_err(|e| CacheError::io("read", &path, e))?;
            builder = builder.str(&relative).bytes(&contents);
        }
    }
    Ok(builder.finish())
}

/// Adds every `.rs` file under `dir` to `files`, as its path relative to `base` and its full path.
fn collect(base: &Path, dir: &Path, files: &mut Vec<(String, PathBuf)>) -> Result<(), CacheError> {
    let listing = fs::read_dir(dir).map_err(|e| CacheError::io("list", dir, e))?;
    for entry in listing {
        let path = entry.map_err(|e| CacheError::io("list", dir, e))?.path();
        let meta = fs::metadata(&path).map_err(|e| CacheError::io("stat", &path, e))?;
        if meta.is_dir() {
            collect(base, &path, files)?;
        } else if path.extension().is_some_and(|ext| ext == RUST_EXTENSION) {
            files.push((relative(base, &path)?, path));
        }
    }
    Ok(())
}

/// `path` relative to `base`, its parts joined by `/`.
fn relative(base: &Path, path: &Path) -> Result<String, CacheError> {
    let rest = path
        .strip_prefix(base)
        .map_err(|_| CacheError::io("relative", path, io::Error::other("not under its code-hash folder")))?;
    let parts: Option<Vec<&str>> = rest.iter().map(|part| part.to_str()).collect();
    parts
        .map(|parts| parts.join(PATH_SEPARATOR))
        .ok_or_else(|| CacheError::NonUtf8Path(path.to_owned()))
}
