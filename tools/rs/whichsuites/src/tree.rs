//! The files the analysis reads (which_suites.py `Tree`): the repo-relative paths, their folders and stems, and each
//! file's text and real path through a [`Source`], so the analysis is pure and a test drives it with a fixture.

use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::rc::Rc;

use crate::py::path::{basename, dirname};

/// A file's text and real path: the disk ([`crate::disk::Disk`]) or a fixture.
pub trait Source {
    /// The file's text as Python's text mode reads it, or "" when it's absent or too large to be anything but data
    /// (`Tree.text`'s rule: larger than `MAX_SCAN_BYTES` and not a Kit module).
    fn text(&self, path: &str) -> String;
    /// The file's bytes, for a strict read (`open(path, encoding="utf-8")`), or the OS's error.
    fn bytes(&self, path: &str) -> std::io::Result<Vec<u8>>;
    /// The path through its symlinks, repo-relative, when it stays inside the root; else its normal form
    /// (`Tree.real`).
    fn real(&self, path: &str) -> String;
}

/// The stem separator (`basename.split(".")[0]`).
const STEM_END: char = '.';

/// The repo's files, indexed, with memoised texts and real paths.
pub struct Tree<'s> {
    source: &'s dyn Source,
    /// Every file.
    pub files: HashSet<String>,
    /// Every folder holding a file, at any depth.
    pub dirs: HashSet<String>,
    /// Files by stem, in the order given, duplicates kept.
    pub by_stem: HashMap<String, Vec<String>>,
    texts: RefCell<HashMap<String, Rc<str>>>,
    reals: RefCell<HashMap<String, Rc<str>>>,
}

impl<'s> Tree<'s> {
    /// Indexes `files` (repo-relative paths, as `git ls-files` lists them) read through `source`.
    pub fn new(source: &'s dyn Source, files: &[String]) -> Self {
        let mut tree = Self {
            source,
            files: HashSet::new(),
            dirs: HashSet::new(),
            by_stem: HashMap::new(),
            texts: RefCell::new(HashMap::new()),
            reals: RefCell::new(HashMap::new()),
        };
        for path in files {
            tree.files.insert(path.clone());
            let mut parent = dirname(path);
            while !parent.is_empty() && !tree.dirs.contains(&parent) {
                tree.dirs.insert(parent.clone());
                parent = dirname(&parent);
            }
            let stem = basename(path).split(STEM_END).next().unwrap_or_default();
            tree.by_stem.entry(stem.to_owned()).or_default().push(path.clone());
        }
        tree
    }

    /// The file's bytes (not memoised), for a strict read.
    pub fn bytes(&self, path: &str) -> std::io::Result<Vec<u8>> {
        self.source.bytes(path)
    }

    /// The file's text (memoised).
    pub fn text(&self, path: &str) -> Rc<str> {
        if let Some(text) = self.texts.borrow().get(path) {
            return Rc::clone(text);
        }
        let text: Rc<str> = Rc::from(self.source.text(path));
        self.texts.borrow_mut().insert(path.to_owned(), Rc::clone(&text));
        text
    }

    /// The path through its symlinks (memoised).
    pub fn real(&self, path: &str) -> String {
        if let Some(real) = self.reals.borrow().get(path) {
            return real.to_string();
        }
        let real = self.source.real(path);
        self.reals.borrow_mut().insert(path.to_owned(), Rc::from(real.as_str()));
        real
    }

    /// The files directly in `folder`, or at any depth when `recursive` (`in_folder`).
    pub fn in_folder(&self, folder: &str, recursive: bool) -> Vec<String> {
        let prefix = format!("{folder}/");
        self.files
            .iter()
            .filter(|p| {
                p.strip_prefix(&prefix)
                    .is_some_and(|rest| recursive || !rest.contains('/'))
            })
            .cloned()
            .collect()
    }
}
