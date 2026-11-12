//! [`GateCache`]: the gate's entries in the one shared cache, `cache/gate/` at the main checkout's root
//! (`cache::Cache::open_shared`), one per analyze target and one per linted file, each read only on its exact key and
//! named by repo-relative path, so every worktree reads the entries any of them wrote. A cache problem is a NOTE on
//! stderr and costs measuring, never a count, a failure or a line on stdout:
//! - a corrupt entry, or one that holds another file's record, is measured again (a NOTE per entry);
//! - a cache that can't be used (its folder can't be found, created or listed; an entry can't be read, written,
//!   renamed into place or its older entries deleted: a read-only folder, a sandbox that blocks writes) turns the cache
//!   off for the rest of the run, with one NOTE line, and every file it hasn't answered is measured.

use std::collections::BTreeMap;
use std::path::{Path, PathBuf};
use std::sync::Mutex;
use std::sync::atomic::{AtomicBool, Ordering};
use std::time::Duration;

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

    /// Writes `payload` at `item` and `key` (nothing once the cache is off).
    fn write(&self, item: &str, key: &Fingerprint, payload: &Value) {
        if self.off.load(Ordering::SeqCst) {
            return;
        }
        if let Err(e) = self.cache.put(item, key, dumps(payload).as_bytes()) {
            self.turn_off("a write", &e);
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
            let item = keys::item(ANALYZE_ITEM, &target.path);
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
            self.write(&keys::item(ANALYZE_ITEM, &target.path), &key, &payload);
        }
    }
}

impl LintMemo for GateCache<'_> {
    fn recall(&self, paths: &[String]) -> BTreeMap<String, LintCounts> {
        let mut found = BTreeMap::new();
        let mut keys = self.lint_keys.lock().unwrap_or_else(std::sync::PoisonError::into_inner);
        for path in paths {
            let key = keys::lint_key(&self.lint_global, path, keys::content(&self.repo.join(path)));
            let item = keys::item(LINT_ITEM, path);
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
            self.write(&keys::item(LINT_ITEM, path), &key, &Value::Array(items));
        }
    }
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
