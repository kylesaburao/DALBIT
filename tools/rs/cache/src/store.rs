//! [`Cache`]: one tool's entries under `<worktree>/cache/<tool>/`, read only on an exact fingerprint match and written
//! atomically, each write deleting the item's other entries.

use std::fs::{self, File, OpenOptions};
use std::io::{self, Read, Write};
use std::path::{Path, PathBuf};
use std::process::Command;
use std::sync::atomic::{AtomicU64, Ordering};
use std::time::SystemTime;

use crate::entry::{self, HEADER_BYTES};
use crate::error::{CacheError, CacheWarning};
use crate::fingerprint::Fingerprint;
use crate::name::{TEMP_SUFFIX, check_tool, encode_item, entry_fingerprint, entry_name};

/// The cache's one place, at the worktree's root and listed in `.gitignore` as `/cache/` (docs/ops/rules.md
/// "Computed-result cache").
pub const CACHE_DIR: &str = "cache";
/// Temp names tried before a put gives up (each try a new counter value).
const TEMP_TRIES: u32 = 64;

/// Per-item storage starts cold. Flat, explicitly keyed entries keep their own namespace.
const ITEM_LAYOUT: &str = "items-v1";

/// What [`Cache::get`] found.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Lookup {
    /// An entry at the exact fingerprint: its payload and the payload's sha256.
    Hit {
        /// The payload.
        bytes: Vec<u8>,
        /// The payload's sha256 (checked against the entry's header).
        digest: Fingerprint,
    },
    /// No entry at that fingerprint (or no cache folder).
    Miss,
    /// An entry at that fingerprint that is corrupt: a miss, never used, with the warning to report.
    Corrupt(CacheWarning),
}

impl Lookup {
    /// The payload of a hit.
    pub fn into_bytes(self) -> Option<Vec<u8>> {
        match self {
            Self::Hit { bytes, .. } => Some(bytes),
            Self::Miss | Self::Corrupt(_) => None,
        }
    }
}

/// What a [`Cache::put`] replaced: how the new payload compares with the item's entries at other fingerprints before
/// the write. Only their headers are read, to compare hashes; no older payload is ever returned or used.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Replaced {
    /// The item had no entry.
    Nothing,
    /// Every earlier entry held a payload with the new payload's sha256 (an unchanged rebuild).
    Same,
    /// An earlier entry held a different payload.
    Different,
    /// An earlier entry's header was corrupt (it is deleted all the same).
    Corrupt(CacheWarning),
}

/// One tool's cache: `<root>/cache/<tool>/`, where `root` is the worktree's root. Opening creates nothing; the folder
/// is made by the first [`Cache::put`], and a missing folder reads as a miss. Deleting the folder is always safe.
#[derive(Debug)]
pub struct Cache {
    dir: PathBuf,
    temp_counter: AtomicU64,
    partitioned: bool,
}

impl Cache {
    /// The cache of `tool` (characters from [`crate::TOOL_CHARS`]) under the worktree root `root`.
    pub fn open(root: &Path, tool: &str) -> Result<Self, CacheError> {
        check_tool(tool)?;
        Ok(Self {
            dir: root.join(CACHE_DIR).join(tool),
            temp_counter: AtomicU64::new(0),
            partitioned: false,
        })
    }

    /// A view for ordinary replace-on-write items. Each encoded item has its own directory.
    /// Reads see an atomic file or a miss. Writers lock only that directory through cleanup.
    #[must_use]
    pub fn by_item(&self) -> Self {
        Self {
            dir: self.dir.join(ITEM_LAYOUT),
            temp_counter: AtomicU64::new(0),
            partitioned: true,
        }
    }

    fn item_dir(&self, encoded: &str) -> PathBuf {
        if self.partitioned {
            self.dir.join(encoded)
        } else {
            self.dir.clone()
        }
    }

    /// The tool's folder, `<root>/cache/<tool>/`.
    pub fn dir(&self) -> &Path {
        &self.dir
    }

    /// The file an entry for `item` at `fingerprint` lives in.
    pub fn entry_path(&self, item: &str, fingerprint: &Fingerprint) -> Result<PathBuf, CacheError> {
        let encoded = encode_item(item)?;
        Ok(self.item_dir(&encoded).join(entry_name(&encoded, fingerprint)))
    }

    /// The entry for `item` at exactly `fingerprint`. Any other fingerprint, a missing file or folder is a miss; a
    /// corrupt entry is [`Lookup::Corrupt`].
    pub fn get(&self, item: &str, fingerprint: &Fingerprint) -> Result<Lookup, CacheError> {
        let path = self.entry_path(item, fingerprint)?;
        let bytes = match fs::read(&path) {
            Ok(bytes) => bytes,
            Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(Lookup::Miss),
            Err(error) => return Err(CacheError::io("read", path, error)),
        };
        Ok(match entry::decode(bytes) {
            Ok((bytes, digest)) => Lookup::Hit { bytes, digest },
            Err(reason) => Lookup::Corrupt(CacheWarning { path, reason }),
        })
    }

    /// Writes `payload` as `item`'s entry at `fingerprint`: to a temp file inside the tool's folder, flushed to disk,
    /// renamed into place, then every other entry for `item` deleted, so the item has one entry and a stale one can't
    /// be read. Says how the payload compares with the entries it replaced.
    pub fn put(&self, item: &str, fingerprint: &Fingerprint, payload: &[u8]) -> Result<Replaced, CacheError> {
        let encoded = encode_item(item)?;
        let dir = self.item_dir(&encoded);
        fs::create_dir_all(&dir).map_err(|e| CacheError::io("create", &dir, e))?;
        let _lock = if self.partitioned {
            let folder = File::open(&dir).map_err(|e| CacheError::io("open", &dir, e))?;
            folder.lock().map_err(|e| CacheError::io("lock", &dir, e))?;
            Some(folder)
        } else {
            None
        };
        let mut earlier = Self::entries_of(&dir, &encoded)?;
        // An entry already at this fingerprint is overwritten by the rename; only the other fingerprints are the
        // entries this put replaces (a corrupt one at this fingerprint was reported by the get that missed).
        earlier.retain(|(_, entry_fp)| entry_fp != fingerprint);
        let replaced = compare_earlier(&earlier, &Fingerprint::of_bytes(payload))?;
        let target = self.write_entry(&dir, &encoded, fingerprint, payload)?;
        // Another process (a second worktree, a parallel job) may have written this item at another fingerprint
        // since the listing: its entry is newer than this one and stays; only entries older than this write go.
        let written = modified(&target);
        for (path, _) in earlier {
            if self.partitioned || is_older(&path, written) {
                remove_if_present(&path)?;
            }
        }
        Ok(replaced)
    }

    /// Writes `payload` as `item`'s entry at `fingerprint` like [`Cache::put`] (temp file, flushed, renamed into
    /// place) but deletes nothing and never lists the folder, so a write costs the same in a folder of any size. For an
    /// item whose name already carries its fingerprint, so no other entry shares it and there is nothing to replace;
    /// the caller bounds how many entries a family of such items keeps.
    pub fn put_keyed(&self, item: &str, fingerprint: &Fingerprint, payload: &[u8]) -> Result<(), CacheError> {
        let encoded = encode_item(item)?;
        fs::create_dir_all(&self.dir).map_err(|e| CacheError::io("create", &self.dir, e))?;
        self.write_entry(&self.dir, &encoded, fingerprint, payload).map(drop)
    }

    /// Deletes the tool's folder and every entry in it; a missing folder is fine.
    pub fn clear(&self) -> Result<(), CacheError> {
        match fs::remove_dir_all(&self.dir) {
            Err(error) if error.kind() != io::ErrorKind::NotFound => Err(CacheError::io("clear", &self.dir, error)),
            _ => Ok(()),
        }
    }

    /// Every entry file of the encoded item, with its fingerprint, sorted by path.
    fn entries_of(dir: &Path, encoded: &str) -> Result<Vec<(PathBuf, Fingerprint)>, CacheError> {
        let listing = match fs::read_dir(dir) {
            Ok(listing) => listing,
            Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(Vec::new()),
            Err(error) => return Err(CacheError::io("list", dir, error)),
        };
        let mut entries = Vec::new();
        for dir_entry in listing {
            #[cfg(test)]
            VISITS.set(VISITS.get() + 1);
            let dir_entry = dir_entry.map_err(|e| CacheError::io("list", dir, e))?;
            let name = dir_entry.file_name();
            let Some(name) = name.to_str() else { continue };
            if let Some(fp) = entry_fingerprint(name, encoded) {
                entries.push((dir_entry.path(), fp));
            }
        }
        entries.sort();
        Ok(entries)
    }

    /// Writes the entry file of the encoded item at `fingerprint` to a temp file in the folder, flushed to disk,
    /// renames it into place and flushes the folder; the entry's path.
    fn write_entry(
        &self,
        dir: &Path,
        encoded: &str,
        fingerprint: &Fingerprint,
        payload: &[u8],
    ) -> Result<PathBuf, CacheError> {
        let target = dir.join(entry_name(encoded, fingerprint));
        let (temp_path, temp) = self.create_temp(&target)?;
        if let Err(error) = write_synced(temp, &entry::encode(payload)) {
            discard_temp(&temp_path);
            return Err(CacheError::io("write", temp_path, error));
        }
        if let Err(error) = fs::rename(&temp_path, &target) {
            discard_temp(&temp_path);
            return Err(CacheError::io("rename", temp_path, error));
        }
        sync_dir(dir)?;
        Ok(target)
    }

    /// A new temp file beside `target`, named `<entry name>.<pid>-<counter>.tmp`, created exclusively.
    fn create_temp(&self, target: &Path) -> Result<(PathBuf, File), CacheError> {
        let mut last_error = None;
        for _ in 0..TEMP_TRIES {
            let count = self.temp_counter.fetch_add(1, Ordering::Relaxed);
            let mut name = target.as_os_str().to_owned();
            name.push(format!(".{}-{count}{TEMP_SUFFIX}", std::process::id()));
            let path = PathBuf::from(name);
            match OpenOptions::new().write(true).create_new(true).open(&path) {
                Ok(file) => return Ok((path, file)),
                Err(error) if error.kind() == io::ErrorKind::AlreadyExists => last_error = Some((path, error)),
                Err(error) => return Err(CacheError::io("create temp", path, error)),
            }
        }
        let (path, error) = last_error.unwrap_or_else(|| (target.to_owned(), io::Error::other("no temp name tried")));
        Err(CacheError::io("create temp", path, error))
    }
}

/// How the payload with sha256 `digest` compares with the earlier entries' headers.
fn compare_earlier(earlier: &[(PathBuf, Fingerprint)], digest: &Fingerprint) -> Result<Replaced, CacheError> {
    let mut replaced = Replaced::Nothing;
    for (path, _) in earlier {
        match read_header(path)? {
            None => {}
            Some(Err(warning)) => return Ok(Replaced::Corrupt(warning)),
            Some(Ok(earlier_digest)) if earlier_digest != *digest => replaced = Replaced::Different,
            Some(Ok(_)) if replaced == Replaced::Nothing => replaced = Replaced::Same,
            Some(Ok(_)) => {}
        }
    }
    Ok(replaced)
}

/// The payload sha256 an entry's header names: `None` when the file is gone, a warning when the header is corrupt.
fn read_header(path: &Path) -> Result<Option<Result<Fingerprint, CacheWarning>>, CacheError> {
    let mut file = match File::open(path) {
        Ok(file) => file,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(CacheError::io("open", path, error)),
    };
    let file_len = file.metadata().map_err(|e| CacheError::io("stat", path, e))?.len();
    let mut header = Vec::with_capacity(HEADER_BYTES);
    (&mut file)
        .take(HEADER_BYTES as u64)
        .read_to_end(&mut header)
        .map_err(|e| CacheError::io("read", path, e))?;
    Ok(Some(entry::parse_header(&header, file_len).map_err(|reason| {
        CacheWarning {
            path: path.to_owned(),
            reason,
        }
    })))
}

/// Writes `bytes` to `file` and flushes them to disk.
fn write_synced(mut file: File, bytes: &[u8]) -> io::Result<()> {
    file.write_all(bytes)?;
    file.sync_all()
}

/// Flushes a folder's entries (a rename) to disk.
fn sync_dir(dir: &Path) -> Result<(), CacheError> {
    File::open(dir)
        .and_then(|folder| folder.sync_all())
        .map_err(|e| CacheError::io("sync", dir, e))
}

/// When the file at `path` was last written, `None` when that can't be read.
fn modified(path: &Path) -> Option<SystemTime> {
    fs::metadata(path).and_then(|m| m.modified()).ok()
}

/// Whether the entry at `path` was written strictly before `written` (this write's entry). An entry whose time can't
/// be read, or this write's own unknown time, counts as not older, so it is kept: a kept stale entry is never read
/// (reads need its exact fingerprint), while a deleted newer one would be lost.
fn is_older(path: &Path, written: Option<SystemTime>) -> bool {
    matches!((modified(path), written), (Some(entry), Some(written)) if entry < written)
}

/// Deletes `path`; already gone is fine.
fn remove_if_present(path: &Path) -> Result<(), CacheError> {
    match fs::remove_file(path) {
        Err(error) if error.kind() != io::ErrorKind::NotFound => Err(CacheError::io("delete", path, error)),
        _ => Ok(()),
    }
}

/// Deletes a temp file after a failed write. The write's own error is the one returned; a temp file that can't be
/// deleted is named on stderr, since it is never read (its suffix isn't an entry's) and `clear` removes it.
fn discard_temp(path: &Path) {
    if let Err(error) = fs::remove_file(path) {
        let _ = writeln!(io::stderr(), "cache: temp file {} not deleted: {error}", path.display());
    }
}

// The one shared cache (docs/ops/rules.md "Computed-result cache", "One place, shared"): `cache/` at the main
// checkout's root, found from any worktree or folder of the repo as the parent of `git rev-parse --git-common-dir`.

/// The git command whose answer is the main checkout's `.git` folder, from any linked worktree.
const COMMON_DIR_ARGS: [&str; 2] = ["rev-parse", "--git-common-dir"];
/// The program.
const GIT: &str = "git";

/// The main checkout's root for the repo that holds `start` (a folder): the parent of git's common folder, with
/// links resolved. Every worktree of one repo gets the same root.
pub fn shared_root(start: &Path) -> Result<PathBuf, CacheError> {
    let no_repo = |why: String| CacheError::NoRepo {
        start: start.to_owned(),
        why,
    };
    let output = Command::new(GIT)
        .args(COMMON_DIR_ARGS)
        .current_dir(start)
        .output()
        .map_err(|e| no_repo(format!("{GIT} didn't start: {e}")))?;
    if !output.status.success() {
        let stderr = String::from_utf8_lossy(&output.stderr);
        return Err(no_repo(format!(
            "{GIT} {} failed: {}",
            COMMON_DIR_ARGS.join(" "),
            stderr.trim()
        )));
    }
    let text = String::from_utf8(output.stdout).map_err(|_| no_repo("git's answer is not UTF-8".to_owned()))?;
    // git answers relative to `start` (`.git` in the main checkout) or absolute (from a linked worktree).
    let common = start.join(text.trim_end_matches(['\n', '\r']));
    let common = common
        .canonicalize()
        .map_err(|e| CacheError::io("resolve", &common, e))?;
    common
        .parent()
        .map(Path::to_owned)
        .ok_or_else(|| no_repo(format!("{} has no parent folder", common.display())))
}

impl Cache {
    /// The shared cache of `tool`: [`Cache::open`] at [`shared_root`] of `start`.
    pub fn open_shared(start: &Path, tool: &str) -> Result<Self, CacheError> {
        Self::open(&shared_root(start)?, tool)
    }
}

#[cfg(test)]
thread_local! {static VISITS: std::cell::Cell<usize>=const {std::cell::Cell::new(0)};}

#[cfg(test)]
#[test]
fn cold_graph_and_repeated_timing_writes_visit_only_the_item() {
    let root = std::env::temp_dir().join(format!("cache-visits-{}", std::process::id()));
    std::fs::create_dir(&root).unwrap_or_else(|e| panic!("{e}"));
    let cache = Cache::open(&root, "visits").unwrap_or_else(|e| panic!("{e}")).by_item();
    let key = Fingerprint::of_bytes(b"command");
    let nodes = 8 * 5; // graph/tests/run.rs layered fixture
    VISITS.set(0);
    for n in 0..nodes {
        cache
            .put(&n.to_string(), &key, b"cold")
            .unwrap_or_else(|e| panic!("{e}"));
    }
    assert_eq!(VISITS.get(), 0);
    for n in 0..nodes {
        cache
            .put(&n.to_string(), &key, b"time")
            .unwrap_or_else(|e| panic!("{e}"));
    }
    assert_eq!(VISITS.get(), nodes);
    fs::remove_dir_all(root).unwrap_or_else(|e| panic!("{e}"));
}
