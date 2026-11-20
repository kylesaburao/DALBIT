//! [`GateCache`]: the gate's entries in the one shared cache, `cache/gate/` at the main checkout's root
//! (`cache::Cache::open_shared`), per analyze target and per linted file, each read only on its exact key and named
//! by repo-relative path and key, so every worktree reads the entries any of them wrote. A file keeps an entry per key
//! up to [`KEEP_PER_FILE`] of each kind, the newest by write time. A write lists no folder (`Cache::put_keyed`); a run
//! that wrote a file's entry deletes the older ones past that in one listing of the folder when its cache closes. A
//! cache problem is a NOTE on stderr and costs measuring, never a count, a
//! failure or a line on stdout:
//! - a corrupt entry, or one that holds another file's record, is measured again (a NOTE per entry);
//! - a cache that can't be used (its folder can't be found, created or listed; an entry can't be read, written,
//!   renamed into place or its older entries deleted: a read-only folder, a sandbox that blocks writes) turns the cache
//!   off for the rest of the run, with one NOTE line, and every file it hasn't answered is measured.

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::io;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::{Duration, SystemTime};

use cache::{Cache, Fingerprint, Lookup};

use crate::analyze::driver::Memo;
use crate::analyze::{ANALYZE_DEFS, ANALYZE_TOOL, Target};
use crate::deps::graph::{ALL_FILES, Graph};
use crate::deps::names::mentions;
use crate::deps::sourcemap::Sourcemap;
use crate::deps::view::Tree;
use crate::keys::{self, ANALYZE_ITEM, LINT_ITEM};
use crate::lint::selene::SELENE_TOOL;
use crate::lint::stylua::STYLUA_TOOL;
use crate::lint::{LintCounts, LintMemo};
use crate::out::Out;
use crate::proc::{Outcome, Runner};
use crate::py::json::{Value, dumps, loads};
use crate::py::text::strip;
use crate::record::{Analyzed, TOO_COMPLEX};

/// The cache's tool folder, `cache/gate/`.
pub const CACHE_TOOL: &str = "gate";
/// Asks a tool its version.
const VERSION_FLAG: &str = "--version";
/// How long a version query may take.
const VERSION_TIMEOUT: Duration = Duration::from_secs(60);
/// Starts the gate's cache notes on stderr.
const NOTE: &str = "NOTE cache";
/// The entries a file keeps of each kind (`keys::family`): its keys at the commits this machine's worktrees measure
/// at once (each run's base and tree, and other worktrees' runs) whose closures of the file differ. A run's base and
/// tree never evict each other's entries, and others' runs evict one only after this many newer keys of that file.
pub const KEEP_PER_FILE: usize = 8;

/// The gate's cache for one run.
pub struct GateCache<'a> {
    cache: Cache,
    repo: PathBuf,
    out: &'a Out,
    code: Fingerprint,
    luau_lsp: String,
    lint_global: Fingerprint,
    analyze_keys: Mutex<BTreeMap<String, Fingerprint>>,
    lint_keys: Mutex<BTreeMap<String, Fingerprint>>,
    /// The families this run wrote an entry of: the ones [`prune`] trims when the cache closes.
    written: Mutex<BTreeSet<String>>,
    /// Set by the first read or write that fails: no entry is read or written after it.
    off: AtomicBool,
}

/// A tool's `--version` line.
fn version(runner: &dyn Runner, repo: &Path, tool: &str) -> Result<String, String> {
    let cmd = [tool.to_owned(), VERSION_FLAG.to_owned()];
    match runner.run(&cmd, repo, VERSION_TIMEOUT) {
        Ok(Outcome::Done(run)) if run.code == 0 => Ok(strip(&run.stdout).to_owned()),
        Ok(Outcome::Done(run)) => Err(format!("{tool} {VERSION_FLAG} exited {}", run.code)),
        Ok(Outcome::TimedOut) => Err(format!("{tool} {VERSION_FLAG} timed out")),
        Err(e) => Err(e.to_string()),
    }
}

impl<'a> GateCache<'a> {
    /// The cache of the repo at `repo`; `None` (with a NOTE on stderr, and the run measures everything) when the
    /// tools' versions or the gate's code hash can't be read, since a key without them could be stale.
    pub fn open(repo: &Path, runner: &dyn Runner, out: &'a Out) -> Option<Self> {
        let opened = (|| {
            let code = keys::code_hash().ok_or("the gate's code hash is unreadable")?;
            let cache = Cache::open_shared(repo, CACHE_TOOL).map_err(|e| e.to_string())?;
            let luau_lsp = version(runner, repo, ANALYZE_TOOL)?;
            let selene = version(runner, repo, SELENE_TOOL)?;
            let stylua = version(runner, repo, STYLUA_TOOL)?;
            let lint_global = keys::lint_global(&code, &selene, &stylua, repo);
            Ok::<_, String>((cache, code, luau_lsp, lint_global))
        })();
        match opened {
            Ok((cache, code, luau_lsp, lint_global)) => Some(Self {
                cache,
                repo: repo.to_owned(),
                out,
                code,
                luau_lsp,
                lint_global,
                analyze_keys: Mutex::default(),
                lint_keys: Mutex::default(),
                written: Mutex::default(),
                off: AtomicBool::new(false),
            }),
            Err(why) => {
                out.err_line(&format!("{NOTE} off for this run: {why}; every file is measured"));
                None
            }
        }
    }

    fn note(&self, what: &str) {
        self.out.err_line(&format!("{NOTE} {what}"));
    }

    /// Turns the cache off for the rest of the run after a read or write that failed; only the first prints its NOTE.
    fn turn_off(&self, what: &str, error: &cache::CacheError) {
        if !self.off.swap(true, Ordering::SeqCst) {
            self.note(&format!(
                "{what} failed: {error}; the cache is off for the rest of this run, and every file it hasn't answered \
                 is measured"
            ));
        }
    }

    /// The payload at `item` and `key`, when there is a readable one (never once the cache is off).
    fn read(&self, item: &str, key: &Fingerprint) -> Option<Value> {
        if self.off.load(Ordering::SeqCst) {
            return None;
        }
        match self.cache.get(item, key) {
            Ok(Lookup::Hit { bytes, .. }) => {
                let value = String::from_utf8(bytes).ok().and_then(|t| loads(&t));
                if value.is_none() {
                    self.note(&format!("entry {item} unreadable; measured again"));
                }
                value
            }
            Ok(Lookup::Miss) => None,
            Ok(Lookup::Corrupt(warning)) => {
                self.note(&format!("{warning}; measured again"));
                None
            }
            Err(e) => {
                self.turn_off("a read", &e);
                None
            }
        }
    }

    /// Writes `payload` as the `kind` entry of `path` at `key` (nothing once the cache is off).
    fn write(&self, kind: &str, path: &str, key: &Fingerprint, payload: &Value) {
        if self.off.load(Ordering::SeqCst) {
            return;
        }
        match self
            .cache
            .put_keyed(&keys::item(kind, path, key), key, dumps(payload).as_bytes())
        {
            Ok(()) => {
                self.written
                    .lock()
                    .unwrap_or_else(std::sync::PoisonError::into_inner)
                    .insert(keys::family(kind, path));
            }
            Err(e) => self.turn_off("a write", &e),
        }
    }

    /// The analyze keys of `targets` (from the sourcemap at `sourcemap`, the require graph and each target's view of
    /// the sourcemap).
    ///
    /// A target has no key (`None`: it is analyzed every run and its record isn't kept) when its closure holds a
    /// require through an alias the gate can't place, which can load a file outside the sourcemap. No target has a
    /// key (the error) when two siblings share an instance path (`deps::view`).
    fn analyze_keys(&self, sourcemap: &Path, targets: &[Target]) -> Result<Vec<(Target, Option<Fingerprint>)>, String> {
        let bytes = std::fs::read(sourcemap).map_err(|e| format!("sourcemap unreadable: {e}"))?;
        let text = String::from_utf8_lossy(&bytes);
        let root = loads(&text).ok_or("the sourcemap is not JSON")?;
        let map = Sourcemap::new(&self.repo, &root);
        let roots: Vec<PathBuf> = targets.iter().map(|t| PathBuf::from(&t.absolute)).collect();
        let graph = Graph::build(&self.repo, &map, &roots);
        let defs_path = self.repo.join(ANALYZE_DEFS);
        let defs = keys::content(&defs_path);
        let defs_names =
            std::fs::read(&defs_path).map_or_else(|_| Default::default(), |b| mentions(&String::from_utf8_lossy(&b)));
        let tree = Tree::new(&self.repo, &root, &bytes, &self.luau_lsp, &defs_names);
        if let Some(path) = tree.duplicated() {
            return Err(format!(
                "the instance path {path} is shared or holds a name with a /, and luau-lsp reads only the last \
                 instance's file at it"
            ));
        }
        let global = keys::analyze_global(&self.code, &self.luau_lsp, defs);
        let seeds: Vec<Vec<usize>> = (0..graph.len())
            .map(|n| {
                let mut seeds = tree.named(graph.names(n));
                seeds.extend_from_slice(tree.listing(graph.path(n)));
                seeds
            })
            .collect();
        targets
            .iter()
            .map(|t| {
                let id = graph
                    .id(Path::new(&t.absolute))
                    .ok_or_else(|| format!("{} is not in the graph", t.absolute))?;
                let closure = graph.reachable(id);
                if closure.iter().any(|&n| graph.path(n).as_os_str() == ALL_FILES) {
                    return Ok((t.clone(), None));
                }
                let view = tree.view(closure.iter().flat_map(|&n| seeds[n].iter().copied()));
                let configs = keys::luau_configs(&self.repo, graph.paths_of(&closure));
                let key = keys::analyze_key(&global, t, &graph.closure_of(&closure), &configs, &view);
                Ok((t.clone(), Some(key)))
            })
            .collect()
    }
}

/// An analyze record as its entry holds it: a count or too-complex (nothing else is kept).
fn analyze_payload(target: &Target, record: &Analyzed) -> Option<Value> {
    let value = match record {
        Analyzed::Count(_) | Analyzed::TooComplex => record.to_value(),
        Analyzed::Failed(_) | Analyzed::TimedOut => return None,
    };
    Some(Value::Array(vec![Value::Str(target.path.clone()), value]))
}

/// The record an analyze entry holds, when it is the target's.
fn analyze_record(target: &Target, payload: &Value) -> Option<Analyzed> {
    let Value::Array(items) = payload else { return None };
    match items.as_slice() {
        [Value::Str(path), Value::Int(n)] if *path == target.path => u64::try_from(*n).ok().map(Analyzed::Count),
        [Value::Str(path), Value::Str(text)] if *path == target.path && text == TOO_COMPLEX => {
            Some(Analyzed::TooComplex)
        }
        _ => None,
    }
}

impl Memo for GateCache<'_> {
    fn recall(&self, sourcemap: &Path, targets: &[Target]) -> BTreeMap<String, Analyzed> {
        let keyed = match self.analyze_keys(sourcemap, targets) {
            Ok(keyed) => keyed,
            Err(why) => {
                self.note(&format!("analyze keys unavailable ({why}); every file is analyzed"));
                return BTreeMap::new();
            }
        };
        let mut found = BTreeMap::new();
        let mut keys = self
            .analyze_keys
            .lock()
            .unwrap_or_else(std::sync::PoisonError::into_inner);
        let unkeyed = keyed.iter().filter(|(_, key)| key.is_none()).count();
        if unkeyed > 0 {
            self.note(&format!(
                "{unkeyed} analyze targets require through an alias the gate can't place; they are analyzed every run"
            ));
        }
        for (target, key) in keyed {
            let Some(key) = key else { continue };
            let item = keys::item(ANALYZE_ITEM, &target.path, &key);
            match self.read(&item, &key).map(|v| analyze_record(&target, &v)) {
                Some(Some(record)) => {
                    found.insert(target.absolute.clone(), record);
                }
                Some(None) => self.note(&format!("entry {item} holds another file's record; analyzed again")),
                None => {}
            }
            keys.insert(target.absolute, key);
        }
        found
    }

    fn keep(&self, target: &Target, record: &Analyzed) {
        let key = self
            .analyze_keys
            .lock()
            .ok()
            .and_then(|keys| keys.get(&target.absolute).copied());
        if let (Some(key), Some(payload)) = (key, analyze_payload(target, record)) {
            self.write(ANALYZE_ITEM, &target.path, &key, &payload);
        }
    }
}

impl LintMemo for GateCache<'_> {
    fn recall(&self, paths: &[String]) -> BTreeMap<String, LintCounts> {
        let mut found = BTreeMap::new();
        let mut keys = self.lint_keys.lock().unwrap_or_else(std::sync::PoisonError::into_inner);
        for path in paths {
            let key = keys::lint_key(&self.lint_global, path, keys::content(&self.repo.join(path)));
            let item = keys::item(LINT_ITEM, path, &key);
            if let Some(value) = self.read(&item, &key) {
                match lint_counts(path, &value) {
                    Some(counts) => {
                        found.insert(path.clone(), counts);
                    }
                    None => self.note(&format!("entry {item} holds another file's counts; linted again")),
                }
            }
            keys.insert(path.clone(), key);
        }
        found
    }

    fn keep(&self, path: &str, counts: LintCounts) {
        let key = self.lint_keys.lock().ok().and_then(|keys| keys.get(path).copied());
        if let Some(key) = key {
            let mut items = vec![Value::Str(path.to_owned())];
            items.extend(counts.iter().map(|n| Value::Int(i128::from(*n))));
            self.write(LINT_ITEM, path, &key, &Value::Array(items));
        }
    }
}

impl Drop for GateCache<'_> {
    /// Trims the families this run wrote to [`KEEP_PER_FILE`] entries each.
    fn drop(&mut self) {
        let written = std::mem::take(
            self.written
                .get_mut()
                .unwrap_or_else(std::sync::PoisonError::into_inner),
        );
        if written.is_empty() || self.off.load(Ordering::SeqCst) {
            return;
        }
        if let Err(e) = prune(self.cache.dir(), &written, KEEP_PER_FILE) {
            self.note(&format!(
                "trimming the entries this run wrote failed: {e}; a later run that writes those files trims them"
            ));
        }
    }
}

/// Deletes each of `families`' entries in `dir` past its newest `keep` (by write time, then name). An entry another
/// process deleted first is fine.
pub fn prune(dir: &Path, families: &BTreeSet<String>, keep: usize) -> io::Result<()> {
    let mut found: BTreeMap<&str, Vec<(SystemTime, PathBuf)>> = BTreeMap::new();
    for entry in fs::read_dir(dir)? {
        let entry = entry?;
        let name = entry.file_name();
        let Some(family) = name.to_str().and_then(keys::family_of_entry) else {
            continue;
        };
        let Some(family) = families.get(family) else { continue };
        let Ok(time) = entry.metadata().and_then(|m| m.modified()) else {
            continue;
        };
        found.entry(family.as_str()).or_default().push((time, entry.path()));
    }
    for mut entries in found.into_values() {
        entries.sort_by(|a, b| b.cmp(a));
        for (_, path) in entries.into_iter().skip(keep) {
            match fs::remove_file(&path) {
                Err(e) if e.kind() != io::ErrorKind::NotFound => return Err(e),
                _ => {}
            }
        }
    }
    Ok(())
}

/// The counts a lint entry holds, when it is the path's.
fn lint_counts(path: &str, payload: &Value) -> Option<LintCounts> {
    let Value::Array(items) = payload else { return None };
    let [Value::Str(p), Value::Int(e), Value::Int(w), Value::Int(h)] = items.as_slice() else {
        return None;
    };
    if p != path {
        return None;
    }
    Some([
        u64::try_from(*e).ok()?,
        u64::try_from(*w).ok()?,
        u64::try_from(*h).ok()?,
    ])
}

#[cfg(test)]
mod tests {
    use std::time::UNIX_EPOCH;

    use cache::FingerprintBuilder;

    use super::*;
    use crate::temp::TempDir;

    /// Puts the `kind` entry of `path` at the key named `n` through the cache, written at `n` seconds; its file.
    fn entry(cache: &Cache, kind: &str, path: &str, n: u64) -> PathBuf {
        let key = FingerprintBuilder::new("test").u64(n).finish();
        let item = keys::item(kind, path, &key);
        cache.put_keyed(&item, &key, b"[]").unwrap();
        let file = cache.entry_path(&item, &key).unwrap();
        let handle = fs::File::options().write(true).open(&file).unwrap();
        handle.set_modified(UNIX_EPOCH + Duration::from_secs(n)).unwrap();
        file
    }

    #[test]
    fn prune_keeps_each_written_familys_newest() {
        let root = TempDir::new().unwrap();
        let cache = Cache::open(root.path(), CACHE_TOOL).unwrap();
        let a: Vec<PathBuf> = (1..=5).map(|n| entry(&cache, ANALYZE_ITEM, "a.luau", n)).collect();
        let lint: Vec<PathBuf> = (1..=5).map(|n| entry(&cache, LINT_ITEM, "a.luau", n)).collect();
        let b: Vec<PathBuf> = (1..=5).map(|n| entry(&cache, ANALYZE_ITEM, "b.luau", n)).collect();
        let other = cache.dir().join("analyze-old.bin");
        fs::write(&other, "").unwrap();
        let written = BTreeSet::from([keys::family(ANALYZE_ITEM, "a.luau"), keys::family(LINT_ITEM, "a.luau")]);
        prune(cache.dir(), &written, 2).unwrap();
        let left = |files: &[PathBuf]| files.iter().map(|f| f.exists()).collect::<Vec<_>>();
        assert_eq!(left(&a), [false, false, false, true, true], "the newest two");
        assert_eq!(left(&lint), [false, false, false, true, true], "each kind on its own");
        assert_eq!(left(&b), [true; 5], "a family this run didn't write");
        assert!(other.exists(), "a name that isn't an item's");
    }
}
