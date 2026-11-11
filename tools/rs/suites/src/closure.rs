//! Each suite's closure: every file it reads, transitively, and the folders it reads by a name the walker can't
//! resolve. The hold's reach ([`reach`], which_suites.py `suite_reach`) and the result cache's key are built on it.
//!
//! This crate has no walker of its own: which_suites owns the walk (Python `which_suites.build_suite`, ported in the
//! whichsuites crate). A walker plugs in through [`ClosureSource`]; today's source is a [`Manifest`], a text file of
//! every suite's closure written by `run_suites_parity manifest` from the Python's `build_suite`. A manifest is used
//! only while it is fresh: the tree's file list must hash as it did when the manifest was written, and each suite's
//! closure files must hash as they did ([`closure_digest`]); a stale suite is an error, never a guess.

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::Path;
use std::sync::{Mutex, PoisonError};

use cache::{Fingerprint, FingerprintBuilder};

use crate::consts::STUDIO;
use crate::discover::Suite;
use crate::error::Error;

/// A folder read: its path and whether its whole subtree counts.
pub type Folder = (String, bool);

/// A suite's closure (which_suites.py's `Suite.files`, `Suite.reach_folders` and `takes_kit`).
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Closure {
    /// Every file it reads, transitively, repo-relative.
    pub files: BTreeSet<String>,
    /// The folders it reads by a name the walker can't resolve, and its command's `ls:` folders.
    pub folders: BTreeSet<Folder>,
    /// Whether it takes Kit's text (`takes_kit`).
    pub takes_kit: bool,
}

/// Where closures come from: the interface a walker implements.
pub trait ClosureSource {
    /// The suite's closure; `Err` says why there is none (not known, or stale).
    ///
    /// # Errors
    /// When the source has no fresh closure for the suite.
    fn closure(&self, suite: &Suite) -> Result<Closure, String>;
    /// The shared test infrastructure every suite runs on (which_suites.py `FULL_SUITE_FILES`).
    fn infra(&self) -> &[String];
    /// Kit's files, which a suite taking Kit reads (which_suites.py `KIT_FILES`).
    fn kit_files(&self) -> &[String];
}

/// The manifest's first line.
pub const MANIFEST_HEADER: &str = "run_suites closures 1";
/// Line tags.
const TAG_TREE: &str = "tree";
const TAG_INFRA: &str = "infra";
const TAG_KIT_FILE: &str = "kitfile";
const TAG_SUITE: &str = "suite";
const TAG_CMD: &str = "cmd";
const TAG_DIGEST: &str = "digest";
const TAG_FILE: &str = "file";
const TAG_FOLDER: &str = "folder";
const TAG_FOLDER_DEEP: &str = "deepfolder";
const TAG_TAKES_KIT: &str = "kit";
/// Separates a tag from its value.
const TAG_SEPARATOR: char = ' ';
/// Fingerprint domains.
const TREE_DOMAIN: &str = "suites.tree";
const CLOSURE_DOMAIN: &str = "suites.closure";
/// Marks a missing file or folder in a digest.
const MISSING: &str = "missing";
/// A hidden name, left out of a folder's listing.
const DOT: char = '.';

/// One suite's entry in a manifest.
#[derive(Debug, Clone)]
struct Entry {
    closure: Closure,
    digest: Fingerprint,
}

/// Every suite's closure at one state of the tree.
#[derive(Debug)]
pub struct Manifest {
    tree: Fingerprint,
    infra: Vec<String>,
    kit_files: Vec<String>,
    suites: BTreeMap<(String, String), Entry>,
    files: FileHashes,
}

/// The fingerprint of the tree's file list (`git ls-files --cached --others --exclude-standard`, which_suites.py
/// `repo_tree`), sorted.
pub fn tree_fingerprint(listing: &[String]) -> Fingerprint {
    let mut sorted: Vec<&String> = listing.iter().collect();
    sorted.sort();
    sorted.dedup();
    sorted
        .into_iter()
        .fold(FingerprintBuilder::new(TREE_DOMAIN), |b, p| b.str(p))
        .finish()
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

impl Manifest {
    /// A manifest of `suites` (each with its closure) for the tree whose listing is `listing`, digests read under
    /// `root` now.
    ///
    /// # Errors
    /// When a closure file can't be read.
    pub fn build(
        root: &Path,
        listing: &[String],
        infra: Vec<String>,
        kit_files: Vec<String>,
        suites: Vec<(Suite, Closure)>,
    ) -> Result<Self, Error> {
        let files = FileHashes::new(root);
        let mut map = BTreeMap::new();
        for (suite, closure) in suites {
            let digest = closure_digest(&files, &closure)?;
            map.insert((suite.name, suite.cmd), Entry { closure, digest });
        }
        Ok(Self {
            tree: tree_fingerprint(listing),
            infra,
            kit_files,
            suites: map,
            files,
        })
    }

    /// The manifest's text.
    pub fn render(&self) -> String {
        let mut out = format!("{MANIFEST_HEADER}\n{TAG_TREE} {}\n", self.tree.to_hex());
        for path in &self.infra {
            out.push_str(&format!("{TAG_INFRA} {path}\n"));
        }
        for path in &self.kit_files {
            out.push_str(&format!("{TAG_KIT_FILE} {path}\n"));
        }
        for ((name, cmd), entry) in &self.suites {
            out.push_str(&format!(
                "{TAG_SUITE} {name}\n{TAG_CMD} {cmd}\n{TAG_DIGEST} {}\n",
                entry.digest.to_hex()
            ));
            if entry.closure.takes_kit {
                out.push_str(&format!("{TAG_TAKES_KIT}\n"));
            }
            for path in &entry.closure.files {
                out.push_str(&format!("{TAG_FILE} {path}\n"));
            }
            for (path, deep) in &entry.closure.folders {
                let tag = if *deep { TAG_FOLDER_DEEP } else { TAG_FOLDER };
                out.push_str(&format!("{tag} {path}\n"));
            }
        }
        out
    }

    /// Reads a manifest for the tree at `root` whose listing is `listing`.
    ///
    /// # Errors
    /// When the text isn't a manifest, or the tree's file list changed since it was written.
    pub fn parse(text: &str, root: &Path, listing: &[String]) -> Result<Self, Error> {
        let bad = |why: &str| Error::Manifest(why.to_owned());
        let mut lines = text.lines();
        if lines.next() != Some(MANIFEST_HEADER) {
            return Err(bad("no manifest header"));
        }
        let mut tree = None;
        let (mut infra, mut kit_files) = (Vec::new(), Vec::new());
        let mut suites = BTreeMap::new();
        let mut current: Option<(String, String, Option<Fingerprint>, Closure)> = None;
        let flush = |current: &mut Option<(String, String, Option<Fingerprint>, Closure)>,
                     suites: &mut BTreeMap<(String, String), Entry>|
         -> Result<(), Error> {
            if let Some((name, cmd, digest, closure)) = current.take() {
                let digest = digest.ok_or_else(|| bad("a suite without a digest"))?;
                suites.insert((name, cmd), Entry { closure, digest });
            }
            Ok(())
        };
        for line in lines {
            let (tag, value) = line.split_once(TAG_SEPARATOR).unwrap_or((line, ""));
            match (tag, current.as_mut()) {
                (TAG_TREE, _) => tree = Some(Fingerprint::from_hex(value)?),
                (TAG_INFRA, _) => infra.push(value.to_owned()),
                (TAG_KIT_FILE, _) => kit_files.push(value.to_owned()),
                (TAG_SUITE, _) => {
                    flush(&mut current, &mut suites)?;
                    current = Some((value.to_owned(), String::new(), None, Closure::default()));
                }
                (TAG_CMD, Some(c)) => c.1 = value.to_owned(),
                (TAG_DIGEST, Some(c)) => c.2 = Some(Fingerprint::from_hex(value)?),
                (TAG_TAKES_KIT, Some(c)) => c.3.takes_kit = true,
                (TAG_FILE, Some(c)) => _ = c.3.files.insert(value.to_owned()),
                (TAG_FOLDER, Some(c)) => _ = c.3.folders.insert((value.to_owned(), false)),
                (TAG_FOLDER_DEEP, Some(c)) => _ = c.3.folders.insert((value.to_owned(), true)),
                _ => return Err(bad(&format!("unexpected line {line:?}"))),
            }
        }
        flush(&mut current, &mut suites)?;
        let tree = tree.ok_or_else(|| bad("no tree line"))?;
        if tree != tree_fingerprint(listing) {
            return Err(bad("stale: the tree's file list changed since it was written"));
        }
        Ok(Self {
            tree,
            infra,
            kit_files,
            suites,
            files: FileHashes::new(root),
        })
    }
}

impl ClosureSource for Manifest {
    fn closure(&self, suite: &Suite) -> Result<Closure, String> {
        let entry = self
            .suites
            .get(&(suite.name.clone(), suite.cmd.clone()))
            .ok_or_else(|| format!("{} is not in the manifest", suite.name))?;
        let now = closure_digest(&self.files, &entry.closure).map_err(|e| e.to_string())?;
        if now != entry.digest {
            return Err(format!(
                "{}'s closure files changed since the manifest was written",
                suite.name
            ));
        }
        Ok(entry.closure.clone())
    }

    fn infra(&self) -> &[String] {
        &self.infra
    }

    fn kit_files(&self) -> &[String] {
        &self.kit_files
    }
}

/// For each suite of `discovered` named in `names`, the other suites it reaches: those whose own script
/// (`studio/<name>`) its closure reads (which_suites.py `suite_reach`; a folder read doesn't count).
///
/// # Errors
/// When the source has no closure for a named suite.
pub fn reach(
    source: &dyn ClosureSource,
    discovered: &[Suite],
    names: &[String],
) -> Result<BTreeMap<String, BTreeSet<String>>, String> {
    let scripts: BTreeMap<String, &str> = discovered
        .iter()
        .map(|s| (format!("{STUDIO}/{}", s.name), s.name.as_str()))
        .collect();
    let mut out = BTreeMap::new();
    for suite in discovered.iter().filter(|s| names.contains(&s.name)) {
        let files = source.closure(suite)?.files;
        let reached = files
            .iter()
            .filter_map(|f| scripts.get(f))
            .filter(|n| **n != suite.name)
            .map(|n| (*n).to_owned())
            .collect();
        out.insert(suite.name.clone(), reached);
    }
    Ok(out)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn suite(name: &str) -> Suite {
        Suite {
            name: name.to_owned(),
            cmd: format!("luau studio/{name}"),
        }
    }

    #[test]
    fn manifest_round_trips_and_goes_stale() {
        let dir = std::env::temp_dir().join(format!("suites-closure-{}", std::process::id()));
        fs::create_dir_all(dir.join("studio/a/tests")).unwrap();
        fs::write(dir.join("studio/a/tests/x.luau"), "print(1)").unwrap();
        fs::write(dir.join("studio/a/tests/y.luau"), "require('x')").unwrap();
        let listing = vec!["studio/a/tests/x.luau".to_owned(), "studio/a/tests/y.luau".to_owned()];
        let y = Closure {
            files: BTreeSet::from(["studio/a/tests/x.luau".to_owned(), "studio/a/tests/y.luau".to_owned()]),
            folders: BTreeSet::from([("studio/a".to_owned(), false)]),
            takes_kit: true,
        };
        let suites = vec![
            (suite("a/tests/y.luau"), y.clone()),
            (suite("a/tests/x.luau"), Closure::default()),
        ];
        let m = Manifest::build(&dir, &listing, vec!["i".into()], vec!["k".into()], suites).unwrap();
        let parsed = Manifest::parse(&m.render(), &dir, &listing).unwrap();
        assert_eq!(parsed.render(), m.render());
        assert_eq!(parsed.closure(&suite("a/tests/y.luau")).unwrap(), y);
        let discovered = vec![suite("a/tests/x.luau"), suite("a/tests/y.luau")];
        let r = reach(&parsed, &discovered, &["a/tests/y.luau".to_owned()]).unwrap();
        assert_eq!(r["a/tests/y.luau"], BTreeSet::from(["a/tests/x.luau".to_owned()]));
        fs::write(dir.join("studio/a/tests/x.luau"), "print(2)").unwrap();
        let reread = Manifest::parse(&m.render(), &dir, &listing).unwrap();
        assert!(reread.closure(&suite("a/tests/y.luau")).is_err());
        assert!(Manifest::parse(&m.render(), &dir, &listing[..1]).is_err());
        fs::remove_dir_all(&dir).unwrap();
    }
}
