//! [`code_hash`]: one fingerprint of a crate's Rust sources, for a node's key, so a code change misses the cache;
//! [`code_hash_with_files`] adds named files beside them (the workspace's `Cargo.lock`, so a dependency's version
//! change misses it too).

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
/// The field that starts [`code_hash_with_files`]'s named files, after the folders'.
const FILES_FIELD: &str = "files";
/// The label of the workspace's lock file in a code hash.
pub const CARGO_LOCK: &str = "Cargo.lock";
/// The workspace's lock file relative to a member crate's folder (`CARGO_MANIFEST_DIR`): every crate is one folder
/// below `tools/rs`.
pub const WORKSPACE_LOCK: &str = "../Cargo.lock";

/// The fingerprint of every `.rs` file under `dirs`: for each folder in the given order, its position, then its files
/// sorted by their `/`-separated path relative to it, each path with its contents. Absolute paths never enter the
/// hash, so every worktree and machine gets the same value for the same sources. A missing folder is an error.
///
/// A crate's `build.rs` uses [`code_hash_with_files`] rather than this alone, with the workspace's `Cargo.lock` among
/// its files: a crate's outputs depend on its dependencies' code as much as its own.
pub fn code_hash<P: AsRef<Path>>(dirs: &[P]) -> Result<Fingerprint, CacheError> {
    Ok(hash_dirs(dirs)?.finish())
}

/// The fingerprint of every `.rs` file under `dirs` (as [`code_hash`]), then of each of `files` by its label and
/// contents, in the given order. A label is the caller's name for the file (`Cargo.lock`), so no absolute path
/// enters the hash; a missing file is an error.
///
/// Every crate that keys its outputs on a code hash computes it in its `build.rs` (with `cache` under
/// `[build-dependencies]`) with this, over [`crate::code_closure_of`]'s folders (its own `src` and those of every path
/// dependency it builds on, read from the manifests) and the workspace's `Cargo.lock` ([`CARGO_LOCK`], at
/// [`WORKSPACE_LOCK`] from a member crate), so a dependency's code or version change is a miss too. It hands the hex
/// to the crate and tells Cargo when to rerun, the closure's manifests included, so a new path dependency joins it. It
/// reads its folder when it runs ([`crate::MANIFEST_DIR_VAR`]), never through `env!`:
///
/// ```no_run
/// # fn main() -> Result<(), Box<dyn std::error::Error>> {
/// use std::path::PathBuf;
/// let manifest = PathBuf::from(std::env::var(cache::MANIFEST_DIR_VAR)?);
/// let closure = cache::code_closure_of(&manifest)?;
/// let lock = manifest.join(cache::WORKSPACE_LOCK);
/// let hash = cache::code_hash_with_files(&closure.dirs, &[(cache::CARGO_LOCK, &lock)])?;
/// for path in closure.dirs.iter().chain(&closure.manifests).chain([&lock]) {
///     println!("cargo:rerun-if-changed={}", path.display());
/// }
/// println!("cargo:rustc-env=CODE_HASH={}", hash.to_hex());
/// # Ok(())
/// # }
/// ```
///
/// The crate then reads `env!("CODE_HASH")` and parses it with [`crate::Fingerprint::from_hex`]. Cargo reruns the
/// script when a `rerun-if-changed` file, or any file under such a folder, changes.
pub fn code_hash_with_files<P: AsRef<Path>, Q: AsRef<Path>>(
    dirs: &[P],
    files: &[(&str, Q)],
) -> Result<Fingerprint, CacheError> {
    let mut builder = hash_dirs(dirs)?.str(FILES_FIELD).u64(files.len() as u64);
    for (label, path) in files {
        let path = path.as_ref();
        let contents = fs::read(path).map_err(|e| CacheError::io("read", path, e))?;
        builder = builder.str(label).bytes(&contents);
    }
    Ok(builder.finish())
}

/// The builder after every `.rs` file under `dirs`: for each folder in the given order, its position, then its files
/// sorted by their relative path, each path with its contents.
fn hash_dirs<P: AsRef<Path>>(dirs: &[P]) -> Result<FingerprintBuilder, CacheError> {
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
    Ok(builder)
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
