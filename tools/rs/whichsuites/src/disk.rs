//! The disk as a [`Source`]: file texts under the repo's root (`Tree.text`) and real paths through symlinks
//! (`Tree.real`), plus the strict reads the Python makes with `open(..., encoding="utf-8")`.

use std::cell::RefCell;
use std::collections::HashMap;
use std::fs;
use std::io;

use crate::consts::{KIT_MODULES, MAX_SCAN_BYTES};
use crate::py::path::{Links, PARDIR, dirname, join, normpath, realpath, relpath};
use crate::py::text::{decode, universal_newlines};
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

/// A file read as `open(path, encoding="utf-8").read()`: Ok(None) for a byte sequence that isn't UTF-8.
pub fn read_strict(path: &str) -> io::Result<Option<String>> {
    let bytes = fs::read(path)?;
    Ok(String::from_utf8(bytes).ok().map(|text| universal_newlines(&text)))
}

/// Python's errno classes for the OS errors these reads meet.
const ERRNO_CLASSES: [(i32, &str); 4] = [
    (2, "FileNotFoundError"),
    (13, "PermissionError"),
    (20, "NotADirectoryError"),
    (21, "IsADirectoryError"),
];
/// The class of any other OS error.
const OS_ERROR: &str = "OSError";
/// What Rust appends to an OS error's text.
const OS_ERROR_SUFFIX: &str = " (os error ";

/// The `repr` Python gives an OSError, e.g. `FileNotFoundError(2, 'No such file or directory')`.
pub fn os_error_repr(error: &io::Error) -> String {
    let Some(code) = error.raw_os_error() else {
        return format!("{OS_ERROR}({})", py_str_repr(&error.to_string()));
    };
    let class = ERRNO_CLASSES
        .iter()
        .find(|(n, _)| *n == code)
        .map_or(OS_ERROR, |(_, c)| c);
    let text = io::Error::from_raw_os_error(code).to_string();
    let message = text.split(OS_ERROR_SUFFIX).next().unwrap_or_default();
    format!("{class}({code}, {})", py_str_repr(message))
}

/// Python's `repr` of a str: single quotes unless it holds one and no double quote.
pub fn py_str_repr(text: &str) -> String {
    let quote = if text.contains('\'') && !text.contains('"') {
        '"'
    } else {
        '\''
    };
    let mut out = String::with_capacity(text.len() + 2);
    out.push(quote);
    for c in text.chars() {
        match c {
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c == quote => {
                out.push('\\');
                out.push(c);
            }
            c => out.push(c),
        }
    }
    out.push(quote);
    out
}
