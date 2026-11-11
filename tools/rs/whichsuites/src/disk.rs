//! The disk as a [`Source`]: file texts under the repo's root (`Tree.text`) and real paths through symlinks
//! (`Tree.real`), and the raw bytes behind the strict reads the Python makes with `open(..., encoding="utf-8")`.

use std::cell::RefCell;
use std::collections::HashMap;
use std::fs;
use std::io;

use crate::consts::{KIT_MODULES, MAX_SCAN_BYTES};
use crate::py::path::{Links, PARDIR, dirname, join, normpath, realpath, relpath};
use crate::py::text::decode;
use crate::tree::Source;

/// The repo's files on disk.
pub struct Disk {
    root: String,
    links: LinkCache,
}

/// Symlink answers, memoised: a path's parents are asked about again for every file under them.
struct LinkCache {
    known: RefCell<HashMap<String, bool>>,
}

impl Links for LinkCache {
    fn is_link(&self, path: &str) -> bool {
        if let Some(&known) = self.known.borrow().get(path) {
            return known;
        }
        let link = fs::symlink_metadata(path).is_ok_and(|m| m.file_type().is_symlink());
        self.known.borrow_mut().insert(path.to_owned(), link);
        link
    }

    fn read_link(&self, path: &str) -> Option<String> {
        fs::read_link(path)
            .ok()
            .map(|target| target.to_string_lossy().into_owned())
    }
}

impl Disk {
    /// The files under `root`, an absolute path.
    pub fn new(root: &str) -> Self {
        Self {
            root: root.to_owned(),
            links: LinkCache {
                known: RefCell::new(HashMap::new()),
            },
        }
    }

    /// The parents of `full` longer than the root (`_parents`).
    fn parents(&self, full: &str) -> Vec<String> {
        let mut found = Vec::new();
        let mut parent = dirname(full);
        while parent.len() > self.root.len() {
            let next = dirname(&parent);
            found.push(parent);
            parent = next;
        }
        found
    }
}

impl Source for Disk {
    fn text(&self, path: &str) -> String {
        let full = join(&self.root, path);
        let readable = KIT_MODULES.contains(&path) || fs::metadata(&full).is_ok_and(|m| m.len() <= MAX_SCAN_BYTES);
        if !readable {
            return String::new();
        }
        fs::read(&full).map(|bytes| decode(&bytes)).unwrap_or_default()
    }

    fn bytes(&self, path: &str) -> io::Result<Vec<u8>> {
        fs::read(join(&self.root, path))
    }

    fn real(&self, path: &str) -> String {
        let full = join(&self.root, path);
        if !self.links.is_link(&full) && !self.parents(&full).iter().any(|p| self.links.is_link(p)) {
            return normpath(path);
        }
        let resolved = relpath(&realpath(&full, &self.links), &realpath(&self.root, &self.links));
        if resolved.starts_with(PARDIR) {
            normpath(path)
        } else {
            resolved
        }
    }
}
