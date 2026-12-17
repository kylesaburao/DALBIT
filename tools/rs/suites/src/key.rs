//! A suite's result-cache key (the director's condition (a), 2026-11-11): the fingerprint of everything that decides
//! its verdict. In order:
//!
//! 1. this tool's code hash (its crate's and the cache crate's sources and the workspace's `Cargo.lock`, from
//!    `build.rs`), so a runner change is a miss;
//! 2. the interpreters: the bytes of the `luau`, `python3` and `sh` binaries the run's PATH finds (Python's through
//!    `sys.executable`, as `python3` may be a shim), and `sys.version`;
//! 3. the environment variables a suite reads ([`SUITE_ENV`]), each value or its absence;
//! 4. the suite's name and command;
//! 5. its closure ([`crate::closure::closure_digest`]): every file it reads, transitively, by content, and each
//!    folder it reads by name, by listing and content;
//! 6. the shared test infrastructure (whichsuites' `FULL_SUITE_FILES`), by content;
//! 7. Kit's files (whichsuites' `KIT_FILES`) when it takes Kit;
//! 8. each `git:<ref>:<path>` source in its command, by the blob the ref resolves to now;
//! 9. for a suite run through luau_bundle.py, which clones all of studio/: the ignored files under studio/ (not in the
//!    walk's tree), by path and content, but the OS's and Python's own caches ([`IGNORED_NOT_READ`]);
//! 10. for a suite whose closure holds hold.py, the machine's hold file (seoul_plan's refusal reads it);
//! 11. each formatter or linter its closure runs ([`crate::scan::formatters`]): the binary PATH finds, by content, its
//!     `--version` and its configuration files.
//!
//! A suite the scan marks ([`crate::scan`]) or that reads a whole subtree has no key: it always runs.

use std::collections::BTreeMap;
use std::path::Path;
use std::process::{Command, Stdio};
use std::sync::{Mutex, PoisonError};

use cache::{Fingerprint, FingerprintBuilder};
use whichsuites::consts::{BUNDLE_RUNNER, FULL_SUITE_FILES, KIT_FILES};

use crate::closure::{Closure, FileHashes, add_file, closure_digest};
use crate::error::Error;
use crate::repo;
use crate::scan::formatters::{FORMATTERS, Formatter};
use crate::scan::{Marks, Scanner, scanned};
use crate::select::Suite;

/// This tool's code hash (`build.rs`).
pub const CODE_HASH: &str = env!("CODE_HASH");
/// The environment variables a suite's verdict can depend on, found by a search of studio/ for `os.environ`,
/// `getenv` and `$VAR` reads: `PLAIN_ENV` (studio/gates/luau_bundle.py:48), `HOLD_FILE_ENV` (studio/gates/hold.py:44),
/// `SEOUL_REGEN_ENV` (studio/gates/hold.py:45) and `TSV_ENV` (studio/context/seoul_plan_compact.py:39). The runner's
/// own `MOONLIGHT_LOCK_HELD` and `MOONLIGHT_FULL_SUITE_HELD` hold pids that change every run and only steer slot
/// taking, so they are left out, as is PATH (the binaries it finds are keyed by content).
pub const SUITE_ENV: [&str; 4] = [
    "MOONLIGHT_LUAU_PLAIN",
    "MOONLIGHT_HOLD_FILE",
    "SEOUL_REGEN",
    "SEOUL_COMPACT_TSV",
];
/// The interpreters keyed by content.
const LUAU: &str = "luau";
const SH: &str = "sh";
const PYTHON: &str = "python3";
/// Asks Python for its executable and version.
const PYTHON_IDENTITY: [&str; 2] = ["-c", "import sys; print(sys.executable); print(sys.version)"];
/// The PATH variable and its separator.
const PATH_VAR: &str = "PATH";
const PATH_SEPARATOR: char = ':';
/// A `git:<ref>:<path>` source's prefix and separator (`GIT_PREFIX`, studio/gates/luau_bundle.py:55;
/// `GIT_SEPARATOR`, :57).
const GIT_PREFIX: &str = "git:";
const GIT_SEPARATOR: char = ':';
/// What a key says for a git source that doesn't resolve, a missing file or variable.
const UNRESOLVED: &str = "unresolved";
const UNSET: &str = "unset";
/// The ignored files under studio/ no suite reads: the OS's folder metadata and Python's bytecode caches.
pub const IGNORED_NOT_READ: [&str; 3] = [".DS_Store", "__pycache__/", ".pyc"];
/// The git arguments listing the ignored files under studio/.
const IGNORED_LISTING: [&str; 6] = [
    "ls-files",
    "--others",
    "--ignored",
    "--exclude-standard",
    "--",
    "studio",
];
/// Quotes a shell word may carry.
const QUOTES: [char; 2] = ['\'', '"'];
/// Fingerprint domains.
const KEY_DOMAIN: &str = "suites.result";
const TOOLS_DOMAIN: &str = "suites.tools";
const IGNORED_DOMAIN: &str = "suites.ignored";
const FORMATTER_DOMAIN: &str = "suites.formatter";
/// Asks a formatter for its version.
const VERSION_FLAG: &str = "--version";

/// A suite's key, or why it has none.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Keyed {
    /// Its key.
    Key(Fingerprint),
    /// Why it is never cached.
    Uncacheable(String),
}

/// What every key of one run shares, computed once.
pub struct KeyContext {
    root: std::path::PathBuf,
    files: FileHashes,
    base: Fingerprint,
    scanner: Scanner,
    marks: Mutex<BTreeMap<String, Marks>>,
    formatters: Mutex<BTreeMap<usize, Fingerprint>>,
    ignored: Mutex<Option<Fingerprint>>,
    incomplete_bundle: bool,
}

/// The path of the first `name` on PATH.
fn on_path(name: &str) -> Option<std::path::PathBuf> {
    let path = std::env::var_os(PATH_VAR)?;
    let path = path.to_string_lossy().into_owned();
    path.split(PATH_SEPARATOR)
        .map(|dir| Path::new(dir).join(name))
        .find(|p| p.is_file())
}

/// Adds a binary's bytes (through its symlinks), or [`UNRESOLVED`], to a builder.
fn add_binary(b: FingerprintBuilder, path: Option<&Path>) -> Result<FingerprintBuilder, Error> {
    let Some(path) = path else {
        return Ok(b.str(UNRESOLVED));
    };
    let bytes = std::fs::read(path).map_err(|e| Error::Read(path.display().to_string(), e.to_string()))?;
    Ok(b.fingerprint(&Fingerprint::of_bytes(&bytes)))
}

/// The interpreters' fingerprint.
///
/// # Errors
/// When a binary can't be read or Python can't say what it is.
pub fn tools_fingerprint() -> Result<Fingerprint, Error> {
    let identity = Command::new(PYTHON)
        .args(PYTHON_IDENTITY)
        .stdin(Stdio::null())
        .output()
        .map_err(|e| Error::io("python3's identity", e))?;
    let identity = String::from_utf8_lossy(&identity.stdout).into_owned();
    let executable = identity.lines().next().map(Path::new);
    let b = FingerprintBuilder::new(TOOLS_DOMAIN).str(&identity);
    let b = add_binary(b, executable)?;
    let b = add_binary(b, on_path(LUAU).as_deref())?;
    Ok(add_binary(b, on_path(SH).as_deref())?.finish())
}

impl KeyContext {
    /// The shared part of every key for the repo at `root`.
    ///
    /// # Errors
    /// When an interpreter can't be read, or a pattern doesn't compile.
    pub fn new(root: &Path) -> Result<Self, Error> {
        let mut b = FingerprintBuilder::new(KEY_DOMAIN)
            .str(CODE_HASH)
            .fingerprint(&tools_fingerprint()?);
        for name in SUITE_ENV {
            b = b
                .str(name)
                .str(&std::env::var(name).unwrap_or_else(|_| UNSET.to_owned()));
        }
        Ok(Self {
            root: root.to_path_buf(),
            files: FileHashes::new(root),
            base: b.finish(),
            scanner: Scanner::new()?,
            marks: Mutex::new(BTreeMap::new()),
            formatters: Mutex::new(BTreeMap::new()),
            ignored: Mutex::new(None),
            incomplete_bundle: false,
        })
    }

    /// A private tree has no Git database. Account for unlisted bundle inputs before using it.
    pub(crate) fn snapshot(root: &Path, checkout: &Path) -> Result<Self, Error> {
        let mut context = Self::new(root)?;
        let listing = repo::git(checkout, &IGNORED_LISTING)?;
        if !listing
            .lines()
            .any(|p| !IGNORED_NOT_READ.iter().any(|n| p.ends_with(n) || p.contains(n)))
        {
            *context.ignored.lock().unwrap_or_else(PoisonError::into_inner) =
                Some(FingerprintBuilder::new(IGNORED_DOMAIN).finish());
        } else {
            context.incomplete_bundle = true;
        }
        Ok(context)
    }

    /// One file's scan marks, read once per run.
    fn marks(&self, path: &str) -> Marks {
        if let Some(found) = self.marks.lock().unwrap_or_else(PoisonError::into_inner).get(path) {
            return *found;
        }
        let text = std::fs::read(self.root.join(path)).map(|b| String::from_utf8_lossy(&b).into_owned());
        let marks = text.map(|t| self.scanner.marks(path, &t)).unwrap_or_default();
        self.marks
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .insert(path.to_owned(), marks);
        marks
    }

    /// The marks of each code file of the closure (every one is scanned, the shared test infrastructure included).
    fn closure_marks<'c>(&self, closure: &'c Closure) -> Vec<(&'c str, Marks)> {
        closure
            .files
            .iter()
            .filter(|f| scanned(f))
            .map(|f| (f.as_str(), self.marks(f)))
            .collect()
    }

    /// Why the suite is never cached, or `None`.
    pub fn uncacheable(&self, suite: &Suite, closure: &Closure) -> Option<String> {
        let deep = closure.folders.iter().any(|(_, deep)| *deep);
        self.scanner
            .uncacheable(&suite.name, &self.closure_marks(closure), deep)
    }

    /// A formatter's fingerprint: its binary by content, its `--version` and its configuration files (once per run).
    fn formatter(&self, i: usize, tool: &Formatter) -> Result<Fingerprint, Error> {
        if let Some(found) = self.formatters.lock().unwrap_or_else(PoisonError::into_inner).get(&i) {
            return Ok(*found);
        }
        let version = Command::new(tool.name)
            .arg(VERSION_FLAG)
            .stdin(Stdio::null())
            .output()
            .map_or_else(
                |_| UNRESOLVED.to_owned(),
                |o| String::from_utf8_lossy(&o.stdout).into_owned(),
            );
        let b = FingerprintBuilder::new(FORMATTER_DOMAIN).str(tool.name).str(&version);
        let mut b = add_binary(b, on_path(tool.name).as_deref())?;
        for config in tool.configs {
            b = add_file(b, &self.files, config)?;
        }
        let found = b.finish();
        self.formatters
            .lock()
            .unwrap_or_else(PoisonError::into_inner)
            .insert(i, found);
        Ok(found)
    }

    /// The ignored files under studio/ a luau_bundle clone carries, by path and content (once per run).
    fn ignored(&self) -> Result<Fingerprint, Error> {
        if let Some(found) = *self.ignored.lock().unwrap_or_else(PoisonError::into_inner) {
            return Ok(found);
        }
        let listing = repo::git(&self.root, &IGNORED_LISTING)?;
        let mut paths: Vec<&str> = listing
            .lines()
            .filter(|p| !IGNORED_NOT_READ.iter().any(|n| p.ends_with(n) || p.contains(n)))
            .collect();
        paths.sort_unstable();
        let mut b = FingerprintBuilder::new(IGNORED_DOMAIN);
        for path in paths {
            b = add_file(b, &self.files, path)?;
        }
        let found = b.finish();
        *self.ignored.lock().unwrap_or_else(PoisonError::into_inner) = Some(found);
        Ok(found)
    }

    /// The blob each `git:<ref>:<path>` word of `cmd` resolves to now.
    fn git_sources(&self, mut b: FingerprintBuilder, cmd: &str) -> FingerprintBuilder {
        for word in cmd.split_whitespace().map(|w| w.trim_matches(QUOTES)) {
            let Some(spec) = word.strip_prefix(GIT_PREFIX) else {
                continue;
            };
            let blob = match spec.split_once(GIT_SEPARATOR) {
                Some((reference, path)) if !reference.is_empty() && !path.is_empty() => {
                    repo::git(&self.root, &["rev-parse", "--verify", "--quiet", spec])
                        .map(|s| s.trim().to_owned())
                        .unwrap_or_else(|_| UNRESOLVED.to_owned())
                }
                _ => UNRESOLVED.to_owned(),
            };
            b = b.str(word).str(&blob);
        }
        b
    }

    /// The suite's key, or why it has none.
    ///
    /// # Errors
    /// When a file it reads exists but can't be read, or git can't list the ignored files.
    pub fn key(&self, suite: &Suite, closure: &Closure) -> Result<Keyed, Error> {
        if self.incomplete_bundle && suite.cmd.contains(BUNDLE_RUNNER) {
            return Ok(Keyed::Uncacheable("bundle includes ignored inputs".into()));
        }
        if suite.cmd.contains(GIT_PREFIX) {
            return Ok(Keyed::Uncacheable("reads live Git refs".into()));
        }
        let marks = self.closure_marks(closure);
        let deep = closure.folders.iter().any(|(_, deep)| *deep);
        if let Some(why) = self.scanner.uncacheable(&suite.name, &marks, deep) {
            return Ok(Keyed::Uncacheable(why));
        }
        let runs = marks.iter().fold(0, |acc, (_, m)| acc | m.formatters);
        let mut b = FingerprintBuilder::new(KEY_DOMAIN)
            .fingerprint(&self.base)
            .str(&suite.name)
            .str(&suite.cmd)
            .fingerprint(&closure_digest(&self.files, closure)?);
        for path in FULL_SUITE_FILES {
            b = add_file(b, &self.files, path)?;
        }
        if closure.takes_kit {
            for &path in KIT_FILES.iter() {
                b = add_file(b, &self.files, path)?;
            }
        }
        b = self.git_sources(b, &suite.cmd);
        if suite.cmd.contains(BUNDLE_RUNNER) {
            b = b.fingerprint(&self.ignored()?);
        }
        for (i, tool) in FORMATTERS.iter().enumerate().filter(|(i, _)| runs & (1 << i) != 0) {
            b = b.fingerprint(&self.formatter(i, tool)?);
        }
        Ok(Keyed::Key(b.finish()))
    }
}
