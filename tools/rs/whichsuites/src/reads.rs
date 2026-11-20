//! Each file's own reads, memoised, and a suite's closure over them (`Reader`): Luau requires, Python
//! imports by stem, repo paths in string literals and `join` calls, and sh scripts' paths and `VAR=` expansions.

use std::collections::{BTreeSet, HashMap};
use std::rc::Rc;

use regex::Captures;

use crate::consts::{
    BUILD_MOCK_MODULE, DEEP_GLOB, GLOB_ANY, KIT_SOURCE_FILE, LS_FILES, LUAU_EXT, LUAU_MODULE_SUFFIXES, PY_EXT,
    READABLE_EXTS, RELATIVE_REQUIRE_SUFFIXES, REPO_TOP, SCANNED_EXTS, SCOPE_ROOT_ALL, SH_EXT, STEM_MATCHES_MAX,
    WHOLE_REPO_VALUE, WHOLE_REPO_VAR, ends_with_any, is_not_walked,
};
use crate::patterns::Patterns;
use crate::py::path::{basename, dirname, join, normpath, splitext};
use crate::py::re::{find_all_not_after, findall1, group, is_word, sub};
use crate::py::text::strip;
use crate::syspath::{call_spans, inside};
use crate::tree::Tree;

/// A folder read: its path and whether its whole subtree counts.
pub type Folder = (String, bool);

/// The characters `SH_PATH`'s lookbehind rejects before a path (`(?<![\w/.-])`).
pub fn sh_path_rejects(c: char) -> bool {
    is_word(c) || matches!(c, '/' | '.' | '-')
}

/// The file-name pattern of a glob over one folder's files (`dir/Name*.luau`): the literal's last component, when
/// GLOB_ANY is the only placeholder in the literal and it isn't all GLOB_ANY. None for any other literal.
fn file_glob<'l>(p: &Patterns, literal: &'l str) -> Option<&'l str> {
    let (_, name) = literal.rsplit_once('/')?;
    let only_any = p.placeholder_chars.find_iter(literal).all(|m| m.as_str() == GLOB_ANY);
    (only_any && name.contains(GLOB_ANY) && !name.replace(GLOB_ANY, "").is_empty()).then_some(name)
}

/// Whether `name` matches `pattern`, where each GLOB_ANY matches any run of characters, empty included.
fn glob_match(pattern: &str, name: &str) -> bool {
    let mut pieces = pattern.split(GLOB_ANY);
    let first = pieces.next().unwrap_or_default();
    let Some(mut rest) = name.strip_prefix(first) else {
        return false;
    };
    let pieces: Vec<&str> = pieces.collect();
    let Some((last, middle)) = pieces.split_last() else {
        return rest.is_empty();
    };
    for piece in middle {
        match rest.find(piece) {
            Some(at) => rest = &rest[at + piece.len()..],
            None => return false,
        }
    }
    rest.len() >= last.len() && rest.ends_with(last)
}

/// A file's reads (`Reads`): paths, folders, and whether it takes Kit by the `kit` token.
#[derive(Debug, Default)]
pub struct Reads {
    /// The files it reads.
    pub files: BTreeSet<String>,
    /// The folders it reads by a name it can't resolve.
    pub folders: BTreeSet<Folder>,
    /// Whether it takes Kit by the `kit` token.
    pub kit: bool,
}

/// The files and folders a scan collects.
#[derive(Default)]
struct Found {
    files: BTreeSet<String>,
    folders: BTreeSet<Folder>,
}

/// Each file's reads, memoised.
pub struct Reader<'a, 's> {
    tree: &'a Tree<'s>,
    p: &'a Patterns,
    memo: HashMap<String, Rc<Reads>>,
}

impl<'a, 's> Reader<'a, 's> {
    /// A reader over `tree`.
    pub fn new(tree: &'a Tree<'s>, p: &'a Patterns) -> Self {
        Self {
            tree,
            p,
            memo: HashMap::new(),
        }
    }

    /// The file's own reads.
    pub fn reads(&mut self, path: &str) -> Rc<Reads> {
        if let Some(found) = self.memo.get(path) {
            return Rc::clone(found);
        }
        let found = Rc::new(self.scan(path));
        self.memo.insert(path.to_owned(), Rc::clone(&found));
        found
    }

    fn scan(&self, path: &str) -> Reads {
        if is_not_walked(path) || !ends_with_any(path, &SCANNED_EXTS) {
            return Reads {
                kit: path == KIT_SOURCE_FILE,
                ..Reads::default()
            };
        }
        let text = self.tree.text(path);
        if path.ends_with(LUAU_EXT) {
            return self.scan_luau(path, &text);
        }
        let mut found = Found::default();
        let kit = self.scan_py(path, &text, &mut found);
        if path.ends_with(SH_EXT) {
            self.scan_sh(path, &text, &mut found);
        }
        Reads {
            files: found.files,
            folders: found.folders,
            kit,
        }
    }

    /// The files a bare name means: beside the reader, else every one in the repo with that stem, unless that's too
    /// many to say anything (`_by_stem`).
    fn by_stem(&self, name: &str, folder: &str, want_ext: Option<&str>) -> Option<Vec<String>> {
        if want_ext.is_none() {
            for suffix in LUAU_MODULE_SUFFIXES {
                let candidate = normpath(&join(folder, &format!("{name}{suffix}")));
                if self.tree.files.contains(&candidate) {
                    return Some(vec![candidate]);
                }
            }
        }
        let found: Vec<String> = self
            .tree
            .by_stem
            .get(name)
            .map(|all| {
                all.iter()
                    .filter(|p| want_ext.map_or_else(|| ends_with_any(p, &READABLE_EXTS), |e| p.ends_with(e)))
                    .cloned()
                    .collect()
            })
            .unwrap_or_default();
        (!found.is_empty() && found.len() <= STEM_MATCHES_MAX).then_some(found)
    }

    fn scan_luau(&self, path: &str, text: &str) -> Reads {
        let folder = dirname(path);
        let mut found = Found::default();
        for m in self.p.require.captures_iter(text) {
            let expr = group(&m, 1);
            if let Some(relative) = self.p.require_relative.captures(expr) {
                found.files.insert(self.relative_require(&folder, group(&relative, 1)));
                continue;
            }
            let last = self.p.word.find_iter(expr).last();
            match last.and_then(|name| self.by_stem(name.as_str(), &folder, None)) {
                Some(paths) => found.files.extend(paths),
                None => {
                    found.folders.insert((folder.clone(), false));
                }
            }
        }
        let files = found.files.iter().map(|p| self.tree.real(p)).collect();
        Reads {
            files,
            folders: found.folders,
            kit: false,
        }
    }

    /// The module a relative require means; its plain path when absent (`_relative_require`).
    fn relative_require(&self, folder: &str, relative: &str) -> String {
        let base = normpath(&join(folder, relative));
        RELATIVE_REQUIRE_SUFFIXES
            .iter()
            .map(|suffix| format!("{base}{suffix}"))
            .find(|candidate| self.tree.files.contains(candidate))
            .unwrap_or_else(|| format!("{base}{LUAU_EXT}"))
    }

    /// Counts a path-like literal: a file, a folder, or the folder before a placeholder. False when it's no path
    /// (`_add_path`). A file-name glob ([`file_glob`]) reads the files of its folder it matches, when it matches any;
    /// any other placeholder, or a glob that matches nothing, reads the folder.
    fn add_path(&self, literal: &str, from_folder: &str, found: &mut Found, recursive: bool) -> bool {
        if let Some(at) = self.p.placeholder_chars.find(literal) {
            let prefix = &literal[..at.start()];
            let Some((folder, _)) = prefix.rsplit_once('/') else {
                return false;
            };
            let folder = normpath(folder);
            let deep = recursive || literal.contains(DEEP_GLOB) || literal[prefix.len()..].contains('/');
            let name = (!deep).then(|| file_glob(self.p, literal)).flatten();
            for root in ["", from_folder] {
                let candidate = normpath(&join(root, &folder));
                if self.tree.dirs.contains(&candidate) {
                    let matched: Vec<String> = name
                        .map(|name| {
                            self.tree
                                .in_folder(&candidate, false)
                                .into_iter()
                                .filter(|path| glob_match(name, basename(path)))
                                .collect()
                        })
                        .unwrap_or_default();
                    if matched.is_empty() {
                        found.folders.insert((candidate, deep));
                    } else {
                        found.files.extend(matched.iter().map(|path| self.tree.real(path)));
                    }
                    return true;
                }
            }
            return false;
        }
        for root in ["", from_folder] {
            let candidate = normpath(&join(root, literal));
            if self.tree.files.contains(&candidate) {
                found.files.insert(self.tree.real(&candidate));
                return true;
            }
            if self.tree.dirs.contains(&candidate) && candidate != SCOPE_ROOT_ALL {
                found.folders.insert((candidate, recursive));
                return true;
            }
        }
        false
    }

    fn scan_py(&self, path: &str, text: &str, found: &mut Found) -> bool {
        let folder = dirname(path);
        let deep = self.p.py_whole_tree.is_match(text);
        let search_paths = call_spans(&self.p.py_sys_path, text);
        let read_at = |at: usize| !inside(&search_paths, at);
        for call in self.p.py_join.captures_iter(text) {
            if !call.get(0).is_some_and(|m| read_at(m.start())) {
                continue;
            }
            let mut parts: Vec<&str> = Vec::new();
            for arg in group(&call, 1).split(',') {
                match self.p.py_literal_full.captures(strip(arg)) {
                    Some(literal) => parts.push(group(&literal, 1)),
                    None if !parts.is_empty() => break,
                    None => {}
                }
            }
            if !parts.is_empty() {
                self.add_path(&parts.join("/"), &folder, found, deep);
            }
        }
        let literals = self.p.py_literal.captures_iter(text).filter_map(|c| c.get(1));
        for literal in literals.filter(|m| read_at(m.start())).map(|m| m.as_str()) {
            if !(literal.contains('/') || ends_with_any(literal, &READABLE_EXTS)) {
                continue;
            }
            if !self.add_path(literal, &folder, found, deep)
                && ends_with_any(literal, &READABLE_EXTS)
                && !literal.contains('/')
            {
                let stem = literal.split('.').next().unwrap_or_default();
                if let Some(paths) = self.by_stem(stem, &folder, Some(splitext(literal).1)) {
                    found.files.extend(paths.iter().map(|p| self.tree.real(p)));
                }
            }
        }
        if self.p.py_same_folder.find_iter(text).any(|m| read_at(m.start())) {
            found.folders.insert((folder.clone(), false));
        }
        if deep && text.contains(LS_FILES) {
            found.folders.insert((SCOPE_ROOT_ALL.to_owned(), true));
        }
        self.py_imports(path, text, found);
        self.p.py_kit_token.is_match(text)
    }

    fn py_imports(&self, path: &str, text: &str, found: &mut Found) {
        let long_string_only = self.p.long_string_only.is_match(text);
        let folder = dirname(path);
        for m in self.p.py_import.captures_iter(text) {
            let mut modules: Vec<String> = Vec::new();
            let names = if let Some(from) = m.get(1) {
                modules.push(from.as_str().to_owned());
                group(&m, 2)
            } else {
                group(&m, 3)
            };
            modules.extend(
                names
                    .split(',')
                    .map(|name| strip(&sub(&self.p.as_name, name, "")).to_owned()),
            );
            for module in modules {
                if module == BUILD_MOCK_MODULE && long_string_only {
                    continue;
                }
                let stem = module.rsplit('.').next().unwrap_or_default();
                if let Some(paths) = self.by_stem(stem, &folder, Some(PY_EXT))
                    && !paths.iter().any(|p| p == path)
                {
                    found.files.extend(paths);
                }
            }
        }
        let sibling = format!("{}{LUAU_EXT}", splitext(path).0);
        if path.ends_with(PY_EXT) && self.tree.files.contains(&sibling) {
            found.files.insert(sibling);
        }
    }

    fn scan_sh(&self, path: &str, text: &str, found: &mut Found) {
        let folder = dirname(path);
        let code = sub(&self.p.sh_comment, text, "");
        let mut values: HashMap<&str, &str> = HashMap::new();
        for m in self.p.sh_assign.captures_iter(&code) {
            values.insert(group(&m, 1), strip(group(&m, 2)));
        }
        if values.get(WHOLE_REPO_VAR) == Some(&WHOLE_REPO_VALUE) {
            found.folders.insert((REPO_TOP.to_owned(), true));
        }
        let expanded = self.p.sh_var.replace_all(&code, |caps: &Captures<'_>| {
            values
                .get(group(caps, 1))
                .map_or_else(|| group(caps, 0).to_owned(), |v| (*v).to_owned())
        });
        let copied: BTreeSet<&str> = findall1(&self.p.sh_copy_tree, &expanded)
            .into_iter()
            .map(|m| m.trim_end_matches('/'))
            .collect();
        let mut named_dirs: BTreeSet<String> = BTreeSet::from([folder]);
        for m in find_all_not_after(&self.p.sh_path, &expanded, sh_path_rejects) {
            let literal = m.as_str().trim_end_matches('.');
            self.add_path(literal, "", found, copied.contains(literal.trim_end_matches('/')));
            let normal = normpath(literal);
            if self.tree.dirs.contains(&normal) {
                named_dirs.insert(normal);
            } else if let Some(at) = self.p.placeholder_chars.find(literal)
                && literal.contains('/')
            {
                let prefix = &literal[..at.start()];
                let head = prefix.rsplit_once('/').map_or(prefix, |(head, _)| head);
                named_dirs.insert(normpath(head));
            }
        }
        let words: BTreeSet<&str> = self.p.word.find_iter(&expanded).map(|m| m.as_str()).collect();
        for word in words {
            for named in &named_dirs {
                let candidate = format!("{named}/{word}{LUAU_EXT}");
                if self.tree.files.contains(&candidate) {
                    found.files.insert(candidate);
                }
            }
        }
    }

    /// (files read, folders) reached from `roots`, the folders' contents not walked (`closure`).
    pub fn closure<I: IntoIterator<Item = String>>(&mut self, roots: I) -> (BTreeSet<String>, BTreeSet<Folder>) {
        let mut seen = BTreeSet::new();
        let mut folders = BTreeSet::new();
        let mut stack: Vec<String> = roots.into_iter().collect();
        while let Some(path) = stack.pop() {
            if seen.contains(&path) {
                continue;
            }
            let reads = self.reads(&path);
            seen.insert(path);
            folders.extend(reads.folders.iter().cloned());
            stack.extend(reads.files.iter().filter(|p| !seen.contains(*p)).cloned());
        }
        (seen, folders)
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn only_a_star_in_the_last_component_is_a_file_glob() {
        let p = Patterns::new().unwrap();
        assert_eq!(file_glob(&p, "studio/c/Plan*.luau"), Some("Plan*.luau"));
        assert_eq!(file_glob(&p, "studio/c/*"), None, "a whole folder");
        assert_eq!(file_glob(&p, "studio/c/{name}.luau"), None, "a name built at run time");
        assert_eq!(
            file_glob(&p, "studio/$D/Plan*.luau"),
            None,
            "a folder built at run time"
        );
        assert_eq!(file_glob(&p, "Plan*.luau"), None, "no folder");
    }

    #[test]
    fn a_star_matches_any_run() {
        assert!(glob_match("Plan*.luau", "Plan.luau"));
        assert!(glob_match("Plan*.luau", "Plan12.luau"));
        assert!(glob_match("P*n*.luau", "Plan.luau"));
        assert!(!glob_match("Plan*.luau", "PlanX.lua"));
        assert!(!glob_match("Plan*.luau", "Other.luau"));
        assert!(!glob_match("a*a", "a"), "the pieces may not overlap");
    }
}
