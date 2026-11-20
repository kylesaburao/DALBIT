//! The walk for another tool (run_suites' result-cache key): the repo as `--reach` reads it
//! ([`Repo`]: its root, its tree and its suites), each named suite's reach ([`reach`], the lines `--reach` prints), and
//! owned closures ([`closures`]), so a caller holds no [`Tree`] or [`Reader`] (both single-threaded and borrowed).

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Path, PathBuf};

use crate::discover::{SUITE_ROOTS, SuiteFiles, discover, suite_script, test_files};
use crate::disk::Disk;
use crate::error::Error;
use crate::git::{Git, toplevel};
use crate::patterns::Patterns;
use crate::py::path::{SEP, join};
use crate::py::text::{decode, splitlines};
use crate::reads::{Folder, Reader};
use crate::suites::{build_suite, takes_kit};
use crate::tree::Tree;

/// The git arguments listing the tree the walk sees: tracked files, and untracked ones not ignored (`repo_tree`).
pub const TREE_LISTING: [&str; 4] = ["ls-files", "--cached", "--others", "--exclude-standard"];

/// The test files on disk, read as run_suites.py reads them (`open(path, errors="replace")`).
pub struct RepoFiles<'a> {
    repo: &'a str,
}

impl<'a> RepoFiles<'a> {
    /// The files under `repo`, an absolute path.
    pub fn new(repo: &'a str) -> Self {
        Self { repo }
    }
}

impl SuiteFiles for RepoFiles<'_> {
    fn read(&self, path: &str) -> Result<String, Error> {
        let full = join(self.repo, path);
        fs::read(&full)
            .map(|bytes| decode(&bytes))
            .map_err(|source| Error::Io { what: full, source })
    }

    fn exists(&self, path: &str) -> bool {
        Path::new(&join(self.repo, path)).exists()
    }
}

/// The repo a run reads: its root, git, and its files (tracked, and untracked but not ignored).
pub struct Repo {
    /// The git top folder.
    pub path: PathBuf,
    /// The top folder as text.
    pub root: String,
    /// Git in the top folder.
    pub git: Git,
    /// The tree's files, repo-relative ([`TREE_LISTING`]).
    pub files: Vec<String>,
}

impl Repo {
    /// The repo holding `dir`, with its tree listed.
    ///
    /// # Errors
    /// When `dir` is in no repo or git fails.
    pub fn open(dir: &Path) -> Result<Self, Error> {
        let path = toplevel(dir)?;
        let root = path.to_string_lossy().into_owned();
        let git = Git::new(&path);
        let listed = git.run(&TREE_LISTING)?;
        let files = splitlines(&listed.stdout).into_iter().map(str::to_owned).collect();
        Ok(Self { path, root, git, files })
    }

    /// The suites, as run_suites.py discovers them, over the tree's files under the suite roots
    /// ([`crate::discover::SUITE_ROOTS`], from [`TREE_LISTING`]): a new test
    /// file not yet added to git is a suite too, as the diff counts it changed. (name, command) in path order.
    ///
    /// # Errors
    /// When a test file can't be read.
    pub fn suites(&self, p: &Patterns) -> Result<Vec<(String, String)>, Error> {
        let listed: Vec<&str> = self
            .files
            .iter()
            .map(String::as_str)
            .filter(|path| {
                SUITE_ROOTS
                    .iter()
                    .any(|root| path.strip_prefix(root).is_some_and(|rest| rest.starts_with(SEP)))
            })
            .collect();
        discover(p, &test_files(&listed), &RepoFiles::new(&self.root))
    }
}

/// For each suite of `suites` named in `names`, the other suites whose own script its closure reads (`suite_reach`,
/// what `--reach` prints).
pub fn reach(
    repo: &Repo,
    p: &Patterns,
    suites: &[(String, String)],
    names: &BTreeSet<String>,
) -> BTreeMap<String, BTreeSet<String>> {
    let disk = Disk::new(&repo.root);
    let tree = Tree::new(&disk, &repo.files);
    suite_reach(&tree, p, suites, names)
}

/// For each suite of `suite_list` in `names`, the other suites whose own script its closure reads (`suite_reach`).
pub fn suite_reach(
    tree: &Tree<'_>,
    p: &Patterns,
    suite_list: &[(String, String)],
    names: &BTreeSet<String>,
) -> BTreeMap<String, BTreeSet<String>> {
    let mut reader = Reader::new(tree, p);
    let scripts: BTreeMap<String, &str> = suite_list
        .iter()
        .map(|(name, _)| (suite_script(name), name.as_str()))
        .collect();
    let mut reach = BTreeMap::new();
    for (name, cmd) in suite_list {
        if names.contains(name) {
            let files = build_suite(tree, p, &mut reader, name, cmd).files;
            let reached = files
                .iter()
                .filter_map(|f| scripts.get(f))
                .filter(|s| **s != name)
                .map(|s| (*s).to_owned());
            reach.insert(name.clone(), reached.collect());
        }
    }
    reach
}

/// A suite's closure, owned (`Suite.files` with `Suite.built`, `Suite.reach_folders` and `takes_kit`).
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Closure {
    /// Every file it reads, transitively, and the Rust it builds ([`crate::crates`]), repo-relative: a result-cache key
    /// over them misses when the crate a generator's suite builds changes.
    pub files: BTreeSet<String>,
    /// The folders it reads by a name the walk can't resolve, and its command's `ls:` folders.
    pub folders: BTreeSet<Folder>,
    /// Whether it takes Kit's text.
    pub takes_kit: bool,
}

/// The closure of each of `wanted` (name, command), in its order, walked over the repo's tree with one shared
/// [`Reader`].
pub fn closures(repo: &Repo, p: &Patterns, wanted: &[(String, String)]) -> Vec<Closure> {
    let disk = Disk::new(&repo.root);
    let tree = Tree::new(&disk, &repo.files);
    let mut reader = Reader::new(&tree, p);
    wanted
        .iter()
        .map(|(name, cmd)| {
            let suite = build_suite(&tree, p, &mut reader, name, cmd);
            let takes_kit = takes_kit(&suite, &mut reader);
            let mut files = suite.files;
            files.extend(suite.built);
            Closure {
                files,
                folders: suite.reach_folders,
                takes_kit,
            }
        })
        .collect()
}
