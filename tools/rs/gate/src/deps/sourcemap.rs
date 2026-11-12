//! Rojo's sourcemap as the require resolver needs it: every instance's name and files, and each file's instances'
//! ancestors.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use crate::analyze::normalize;
use crate::py::json::Value;

/// A sourcemap node's keys.
pub(crate) const NAME: &str = "name";
pub(crate) const FILE_PATHS: &str = "filePaths";
pub(crate) const CHILDREN: &str = "children";

/// The sourcemap, indexed.
#[derive(Debug, Default)]
pub struct Sourcemap {
    /// Each instance name's files (every file path any instance of that name lists).
    pub by_name: BTreeMap<String, BTreeSet<PathBuf>>,
    /// Each file's own instances' files and their ancestors' files.
    pub lineage: BTreeMap<PathBuf, BTreeSet<PathBuf>>,
    /// Every file the sourcemap lists.
    pub files: BTreeSet<PathBuf>,
}

/// A sourcemap file path as an absolute path: resolved through links when it exists (the file luau-lsp reads),
/// else joined to the repo.
pub fn resolve(repo: &Path, relative: &str) -> PathBuf {
    let joined = normalize(&repo.join(relative));
    std::fs::canonicalize(&joined).unwrap_or(joined)
}

impl Sourcemap {
    /// Indexes a decoded sourcemap; file paths are relative to `repo`.
    pub fn new(repo: &Path, root: &Value) -> Self {
        let mut map = Self::default();
        map.walk(repo, root, &[]);
        map
    }

    fn walk(&mut self, repo: &Path, node: &Value, ancestors: &[PathBuf]) {
        let files: Vec<PathBuf> = match node.get(FILE_PATHS) {
            Some(Value::Array(items)) => items
                .iter()
                .filter_map(Value::as_str)
                .map(|f| resolve(repo, f))
                .collect(),
            _ => Vec::new(),
        };
        if let Some(name) = node.get(NAME).and_then(Value::as_str) {
            self.by_name
                .entry(name.to_owned())
                .or_default()
                .extend(files.iter().cloned());
        }
        self.files.extend(files.iter().cloned());
        let mut line: Vec<PathBuf> = ancestors.to_vec();
        line.extend(files.iter().cloned());
        for file in &files {
            self.lineage
                .entry(file.clone())
                .or_default()
                .extend(line.iter().cloned());
        }
        if let Some(Value::Array(children)) = node.get(CHILDREN) {
            for child in children {
                self.walk(repo, child, &line);
            }
        }
    }
}
