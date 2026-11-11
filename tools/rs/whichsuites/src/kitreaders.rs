//! Which Kit block names each file's text gives, and why a Kit-taking suite is listed for a Kit change
//! (which_suites.py `KitReaders`, `kit_hit` and `field_hit`).

use std::collections::{BTreeSet, HashMap, HashSet};
use std::rc::Rc;

use crate::consts::{EVERY_KIT_FIELD, LUAU_EXT, PY_EXT, SH_EXT, SHORTEST_KEY, is_not_walked};
use crate::kitmap::KitChange;
use crate::patterns::Patterns;
use crate::py::re::{find_all_not_after, is_word, sub};
use crate::py::text::char_len;
use crate::suites::Suite;
use crate::tree::Tree;

/// `kit_hit`'s reasons.
const READS_EVERY_FIELD: &str = "reads every Kit field";
/// `kit_hit`'s reason for a change that reaches no one block.
const NO_ONE_BLOCK: &str = "a Kit change reaches no one block";
/// `kit_hit`'s reason for a suite reading a whole tree.
const WHOLE_TREE: &str = "reads a whole tree that holds Kit";
/// `kit_hit`'s reason for a suite naming no block.
const NAMES_NO_BLOCK: &str = "takes Kit and names no block";
/// Joins Kit block names in a reason.
const KIT_JOIN: &str = ", Kit.";
/// `field_hit`'s note for a comment-only hunk.
const COMMENT_ONLY: &str = " (a comment-only hunk)";

/// One file's names (`names`): the fields it names, whether it reads Kit whole, whether it reads Kit's text.
#[derive(Debug)]
struct FileNames {
    names: HashSet<String>,
    whole: bool,
    regex_reader: bool,
}

/// A suite's names over its closure (`of_suite`), kept per file and asked by name, so no union is built.
#[derive(Debug)]
pub struct SuiteNames {
    files: Vec<(String, Rc<FileNames>)>,
    /// Whether any of its files reads Kit's text.
    pub reads_text: bool,
    /// The first file (in path order) that indexes or iterates Kit.
    pub whole_path: Option<String>,
}

impl SuiteNames {
    /// Whether its closure's text gives `name`.
    pub fn names(&self, name: &str) -> bool {
        self.files.iter().any(|(_, f)| f.names.contains(name))
    }

    /// Whether a file of it that reads Kit's text gives `name`.
    pub fn regex_names(&self, name: &str) -> bool {
        self.files.iter().any(|(_, f)| f.regex_reader && f.names.contains(name))
    }
}

/// Memoised names, per file and per suite name.
pub struct KitReaders<'a, 's> {
    tree: &'a Tree<'s>,
    p: &'a Patterns,
    memo: HashMap<String, Rc<FileNames>>,
    suite_memo: HashMap<String, Rc<SuiteNames>>,
    block_namers: HashMap<String, bool>,
}

impl<'a, 's> KitReaders<'a, 's> {
    /// Readers over `tree`.
    pub fn new(tree: &'a Tree<'s>, p: &'a Patterns) -> Self {
        Self {
            tree,
            p,
            memo: HashMap::new(),
            suite_memo: HashMap::new(),
            block_namers: HashMap::new(),
        }
    }

    /// The names over a suite's closure, memoised by the suite's name (`of_suite`).
    pub fn of_suite(&mut self, suite: &Suite) -> Rc<SuiteNames> {
        if let Some(found) = self.suite_memo.get(&suite.name) {
            return Rc::clone(found);
        }
        let mut paths: BTreeSet<String> = suite.files.clone();
        for (folder, _) in &suite.reach_folders {
            paths.extend(self.tree.in_folder(folder, false));
        }
        let mut out = SuiteNames {
            files: Vec::new(),
            reads_text: false,
            whole_path: None,
        };
        // The loader and the stubs' host name Kit's fields for every suite.
        for path in paths.into_iter().filter(|p| !is_not_walked(p)) {
            let file = self.names(&path);
            out.reads_text = out.reads_text || file.regex_reader;
            if file.whole && out.whole_path.is_none() {
                out.whole_path = Some(path.clone());
            }
            out.files.push((path, file));
        }
        let out = Rc::new(out);
        self.suite_memo.insert(suite.name.clone(), Rc::clone(&out));
        out
    }

    /// Whether any file of the suite names one of `all_blocks` (`names & all_blocks`), memoised per file: one
    /// KitReaders serves one Kit text.
    fn names_a_block(&mut self, found: &SuiteNames, all_blocks: &BTreeSet<String>) -> bool {
        for (path, file) in &found.files {
            let hit = *self
                .block_namers
                .entry(path.clone())
                .or_insert_with(|| all_blocks.iter().any(|b| file.names.contains(b.as_str())));
            if hit {
                return true;
            }
        }
        false
    }

    /// (names, whole, regex reader) of one file (`names`).
    fn names(&mut self, path: &str) -> Rc<FileNames> {
        if let Some(found) = self.memo.get(path) {
            return Rc::clone(found);
        }
        let text = self.tree.text(path);
        let p = self.p;
        let found = if path.ends_with(LUAU_EXT) {
            let code = sub(&p.luau_comment, &text, "");
            let names = p
                .luau_field
                .captures_iter(&text)
                .map(|c| c.get(1).or_else(|| c.get(2)).map_or("", |m| m.as_str()).to_owned())
                .collect();
            FileNames {
                names,
                whole: reads_kit_whole(p, &code),
                regex_reader: false,
            }
        } else if path.ends_with(PY_EXT) || path.ends_with(SH_EXT) {
            let names = p.word.find_iter(&text).map(|m| m.as_str().to_owned()).collect();
            FileNames {
                names,
                whole: false,
                regex_reader: p.py_reads_kit.is_match(&text),
            }
        } else {
            FileNames {
                names: HashSet::new(),
                whole: false,
                regex_reader: false,
            }
        };
        let found = Rc::new(found);
        self.memo.insert(path.to_owned(), Rc::clone(&found));
        found
    }
}

/// `LUAU_WHOLE_KIT.search(code)`: Kit indexed by a variable, or iterated.
fn reads_kit_whole(p: &Patterns, code: &str) -> bool {
    let rejects = |c: char| is_word(c) || c == '.';
    !find_all_not_after(&p.luau_whole_kit_index, code, rejects).is_empty() || p.luau_whole_kit_iterate.is_match(code)
}

fn is_every_kit_field(suite: &Suite) -> bool {
    EVERY_KIT_FIELD.contains(&suite.name.as_str())
}

fn kit_names(names: &[&String]) -> String {
    let joined: Vec<&str> = names.iter().map(|s| s.as_str()).collect();
    format!("Kit.{}", joined.join(KIT_JOIN))
}

/// The reason this Kit-taking suite is listed for `change`, or None (`kit_hit`).
pub fn kit_hit(
    suite: &Suite,
    readers: &mut KitReaders<'_, '_>,
    change: &KitChange,
    all_blocks: &BTreeSet<String>,
) -> Option<String> {
    if is_every_kit_field(suite) {
        return Some(READS_EVERY_FIELD.to_owned());
    }
    if change.every {
        return Some(NO_ONE_BLOCK.to_owned());
    }
    if suite.reach_folders.iter().any(|(_, recursive)| *recursive) {
        return Some(WHOLE_TREE.to_owned());
    }
    let found = readers.of_suite(suite);
    if let Some(whole) = &found.whole_path {
        return Some(format!("indexes or iterates Kit ({whole})"));
    }
    let hits: Vec<&String> = change.blocks.iter().filter(|b| found.names(b)).collect();
    if !hits.is_empty() {
        return Some(kit_names(&hits));
    }
    let keys: Vec<&str> = change
        .keys
        .iter()
        .filter(|k| found.regex_names(k) && char_len(k) >= SHORTEST_KEY)
        .map(String::as_str)
        .collect();
    if !keys.is_empty() {
        return Some(format!("reads Kit's text and names {}", keys.join(", ")));
    }
    if !found.reads_text && !readers.names_a_block(&found, all_blocks) {
        return Some(NAMES_NO_BLOCK.to_owned());
    }
    None
}

/// The reason this Kit-taking suite is on the run command for a change that narrows, or None (`field_hit`).
pub fn field_hit(suite: &Suite, readers: &mut KitReaders<'_, '_>, change: &KitChange) -> Option<String> {
    if is_every_kit_field(suite) {
        return Some(READS_EVERY_FIELD.to_owned());
    }
    let found = readers.of_suite(suite);
    let fields: Vec<&str> = change
        .fields
        .iter()
        .filter(|f| found.names(f))
        .map(String::as_str)
        .collect();
    if !fields.is_empty() {
        return Some(format!("names {}", fields.join(", ")));
    }
    let blocks: Vec<&String> = change.comment_blocks.iter().filter(|b| found.names(b)).collect();
    (!blocks.is_empty()).then(|| format!("{}{COMMENT_ONLY}", kit_names(&blocks)))
}
