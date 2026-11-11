//! Each suite's closure: every file it reads, transitively, and the folders it reads by a name the walk can't
//! resolve, from the whichsuites crate's walk (the one owner of discovery and closures), computed in-process for the
//! suites a run needs ([`Closures::walk`]). The hold's reach ([`hold_reach`], what `which_suites --reach` prints) and
//! the result cache's key ([`closure_digest`]) are built on it.
//!
//! The walk isn't cached: it reads the tree's texts once with one memo, and measured against the run it serves it
//! costs less than a key over the tree's contents would (tools/rs/README.md "suites").

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::Path;
use std::sync::{Mutex, PoisonError};

use cache::{Fingerprint, FingerprintBuilder};
pub use whichsuites::closures::Closure;
use whichsuites::closures::{self as walk, Repo};
use whichsuites::reads::Folder;
use whichsuites::run::{ERROR_PREFIX, EXIT_CRASH};

use crate::error::Error;
use crate::patterns::Patterns;
use crate::select::{Suite, pairs};
use crate::template::fill;

/// The line of an `--only` run under a hold of suites whose closures the walk couldn't give (`REACH_FAILED`,
/// studio/gates/run_suites.py:102): the Python runs `which_suites --reach`, this tool the same walk in-process, so
/// `code` is which_suites' exit on an error and `why` its error line.
pub const REACH_FAILED: &str = "REFUSED by the hold: which_suites --reach failed (exit {code}): {why}";
/// Fingerprint domain of a closure's digest.
const CLOSURE_DOMAIN: &str = "suites.closure";
/// Marks a missing file or folder in a digest.
const MISSING: &str = "missing";
/// A hidden name, left out of a folder's listing.
const DOT: char = '.';

/// The closures of the suites a run needs, by (name, command).
#[derive(Debug, Default)]
pub struct Closures {
    by_suite: BTreeMap<(String, String), Closure>,
}

impl Closures {
    /// Walks the repo holding `root` for each of `suites`.
    ///
    /// # Errors
    /// When the repo's tree can't be listed.
    pub fn walk<'s>(root: &Path, p: &Patterns, suites: impl IntoIterator<Item = &'s Suite>) -> Result<Self, Error> {
        let repo = Repo::open(root)?;
        let wanted = pairs(suites);
        let walked = walk::closures(&repo, &p.which, &wanted);
        Ok(Self {
            by_suite: wanted.into_iter().zip(walked).collect(),
        })
    }

    /// The suite's closure, when it was walked.
    pub fn get(&self, suite: &Suite) -> Option<&Closure> {
        self.by_suite.get(&(suite.name.clone(), suite.cmd.clone()))
    }
}

/// The file's bytes, or `None` when it is missing or a folder.
fn read_opt(path: &Path) -> Result<Option<Vec<u8>>, Error> {
    match fs::read(path) {
        Ok(bytes) => Ok(Some(bytes)),
        Err(e) if e.kind() == std::io::ErrorKind::NotFound => Ok(None),
        Err(e) if e.kind() == std::io::ErrorKind::IsADirectory => Ok(None),
        Err(e) => Err(Error::Read(path.display().to_string(), e.to_string())),
    }
}

/// Each file's sha256 under one root, read once per run: suites share most of their closures (Kit, Plan, the shared
/// modules), so a file is hashed once however many closures hold it.
#[derive(Debug)]
pub struct FileHashes {
    root: std::path::PathBuf,
    memo: Mutex<BTreeMap<String, Option<Fingerprint>>>,
}

impl FileHashes {
    /// No file hashed yet, under `root`.
    pub fn new(root: &Path) -> Self {
        Self {
            root: root.to_path_buf(),
            memo: Mutex::new(BTreeMap::new()),
        }
    }

    /// The root the paths are under.
    pub fn root(&self) -> &Path {
        &self.root
    }

    /// The sha256 of the file at `path` (repo-relative), or `None` when it is missing.
    ///
    /// # Errors
    /// When it exists but can't be read.
    pub fn hash(&self, path: &str) -> Result<Option<Fingerprint>, Error> {
        if let Some(found) = self.memo.lock().unwrap_or_else(PoisonError::into_inner).get(path) {
            return Ok(*found);
        }
        let hashed = read_opt(&self.root.join(path))?.map(|bytes| Fingerprint::of_bytes(&bytes));
        self.memo
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .insert(path.to_owned(), hashed);
        Ok(hashed)
    }
}

/// Adds a file's path and sha256 (or [`MISSING`]) to a builder.
///
/// # Errors
/// When the file exists but can't be read.
pub fn add_file(b: FingerprintBuilder, files: &FileHashes, path: &str) -> Result<FingerprintBuilder, Error> {
    let b = b.str(path);
    Ok(match files.hash(path)? {
        Some(hash) => b.fingerprint(&hash),
        None => b.str(MISSING),
    })
}

/// Adds a folder's listing (names not starting with a dot, sorted) and each listed file's bytes to a builder; for a
/// whole-subtree read only its path and flag go in (such a suite is never cached).
///
/// # Errors
/// When a listed file can't be read.
pub fn add_folder(b: FingerprintBuilder, files: &FileHashes, folder: &Folder) -> Result<FingerprintBuilder, Error> {
    let (path, deep) = folder;
    let b = b.str(path).u64(u64::from(*deep));
    if *deep {
        return Ok(b);
    }
    let Ok(listing) = fs::read_dir(files.root().join(path)) else {
        return Ok(b.str(MISSING));
    };
    let mut names: Vec<String> = listing
        .filter_map(Result::ok)
        .map(|e| e.file_name().to_string_lossy().into_owned())
        .filter(|n| !n.starts_with(DOT))
        .collect();
    names.sort();
    let mut b = b;
    for name in names {
        b = add_file(b, files, &format!("{path}/{name}"))?;
    }
    Ok(b)
}

/// The fingerprint of a closure's files and folders as they are on disk now.
///
/// # Errors
/// When a file exists but can't be read.
pub fn closure_digest(files: &FileHashes, closure: &Closure) -> Result<Fingerprint, Error> {
    let mut b = FingerprintBuilder::new(CLOSURE_DOMAIN).u64(u64::from(closure.takes_kit));
    for path in &closure.files {
        b = add_file(b, files, path)?;
    }
    for folder in &closure.folders {
        b = add_folder(b, files, folder)?;
    }
    Ok(b.finish())
}

/// For each suite of `discovered` named in `names`, the other suites it reaches: those whose own script its closure
/// reads (which_suites' `suite_reach`, run in-process on the same walk `--reach` uses; a folder read doesn't count).
///
/// # Errors
/// [`REACH_FAILED`]'s line, as the Python prints it for which_suites' failure, when the repo can't be read.
pub fn hold_reach(
    root: &Path,
    p: &Patterns,
    discovered: &[Suite],
    names: &[String],
) -> Result<BTreeMap<String, BTreeSet<String>>, String> {
    if names.is_empty() {
        return Ok(BTreeMap::new());
    }
    let failed = |error: whichsuites::error::Error| {
        let code = EXIT_CRASH.to_string();
        let why = format!("{ERROR_PREFIX}{error}");
        fill(REACH_FAILED, &[("code", &code), ("why", &why)])
    };
    let repo = Repo::open(root).map_err(failed)?;
    let wanted: BTreeSet<String> = names.iter().cloned().collect();
    Ok(walk::reach(&repo, &p.which, &pairs(discovered), &wanted))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_digest_follows_its_files_and_folders() {
        let dir = std::env::temp_dir().join(format!("suites-closure-{}", std::process::id()));
        fs::create_dir_all(dir.join("studio/a/tests")).unwrap();
        fs::write(dir.join("studio/a/tests/x.luau"), "print(1)").unwrap();
        let closure = Closure {
            files: BTreeSet::from(["studio/a/tests/x.luau".to_owned(), "studio/a/gone.luau".to_owned()]),
            folders: BTreeSet::from([("studio/a".to_owned(), false)]),
            takes_kit: true,
        };
        let before = closure_digest(&FileHashes::new(&dir), &closure).unwrap();
        assert_eq!(closure_digest(&FileHashes::new(&dir), &closure).unwrap(), before);
        fs::write(dir.join("studio/a/tests/x.luau"), "print(2)").unwrap();
        let edited = closure_digest(&FileHashes::new(&dir), &closure).unwrap();
        assert_ne!(edited, before);
        fs::write(dir.join("studio/a/new.luau"), "").unwrap();
        assert_ne!(closure_digest(&FileHashes::new(&dir), &closure).unwrap(), edited);
        fs::remove_dir_all(&dir).unwrap();
    }

    #[test]
    fn no_names_reach_nothing_without_a_walk() {
        let p = Patterns::new().unwrap();
        let reach = hold_reach(Path::new("/nonexistent"), &p, &[], &[]).unwrap();
        assert!(reach.is_empty());
        let line = hold_reach(Path::new("/"), &p, &[], &["x".to_owned()]).unwrap_err();
        assert!(line.starts_with("REFUSED by the hold: which_suites --reach failed (exit 1): which_suites: error: "));
    }
}
