//! Which Kit block names each file's text gives, and why a Kit-taking suite is listed for a Kit change
//! (`KitReaders`, `kit_hit` with its [`KitHit`], `field_hit`, and [`deletion_hit`] for a deletion's readers).

use std::collections::{BTreeSet, HashMap, HashSet};
use std::rc::Rc;

use crate::consts::{LUAU_EXT, PY_EXT, SH_EXT, SHORTEST_KEY, SHOW_KIT_READER, is_not_walked};
use crate::kitmap::sections::reads_kit_whole;
use crate::kitmap::{KitChange, ValuesCheck};
use crate::kitrule::Deletion;
use crate::numerics::show_kit_blocks;
use crate::patterns::Patterns;
use crate::py::re::sub;
use crate::py::text::char_len;
use crate::suites::Suite;
use crate::tree::Tree;

/// SHOW_KIT_READER's reason for a change to a block the show compiler reads.
const SHOW_READS: &str = "the show compiler reads ";
/// SHOW_KIT_READER's reason when the manifest's Kit reads can't be read.
const SHOW_READS_UNKNOWN: &str = "the numerics manifest's Kit reads can't be read";
/// `kit_hit`'s reason for a change that reaches no one block.
const NO_ONE_BLOCK: &str = "a Kit change reaches no one block";
/// `kit_hit`'s reason for a suite reading a whole tree.
const WHOLE_TREE: &str = "reads a whole tree that holds Kit";
/// `kit_hit`'s reason for a suite naming no block.
const NAMES_NO_BLOCK: &str = "takes Kit and names no block";
/// Joins Kit block names in a reason.
const KIT_JOIN: &str = ", Kit.";
/// [`deletion_hit`]'s reason for a suite naming a deleted path's own name.
const NAMES_DELETED: &str = "names the deleted ";
/// `kit_hit`'s reason for a text reader naming a changed key.
const TEXT_NAMES: &str = "reads Kit's text and names ";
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
    show_blocks: Option<Option<BTreeSet<String>>>,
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
            show_blocks: None,
        }
    }

    /// For SHOW_KIT_READER, whether `change` lists it (Some(None): it doesn't); None for any other suite. It is listed
    /// when the change reaches no one block, or reaches a block the show compiler reads.
    fn show_hit(&mut self, suite: &Suite, change: &KitChange) -> Option<Option<KitHit>> {
        if suite.name != SHOW_KIT_READER {
            return None;
        }
        if change.every {
            return Some(Some(KitHit::named(NO_ONE_BLOCK.to_owned())));
        }
        let tree = self.tree;
        let Some(read) = self.show_blocks.get_or_insert_with(|| show_kit_blocks(tree)) else {
            return Some(Some(KitHit::named(SHOW_READS_UNKNOWN.to_owned())));
        };
        let touched: BTreeSet<String> = change.blocks.union(&change.section_blocks()).cloned().collect();
        let hits: Vec<&String> = touched.iter().filter(|b| read.contains(*b)).collect();
        Some((!hits.is_empty()).then(|| KitHit::named(format!("{SHOW_READS}{}", kit_names(&hits)))))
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

fn kit_names(names: &[&String]) -> String {
    let joined: Vec<&str> = names.iter().map(|s| s.as_str()).collect();
    format!("Kit.{}", joined.join(KIT_JOIN))
}

/// Why a Kit-taking suite is listed for a change, and whether that reason is generic: it reads a whole tree, indexes or
/// iterates Kit, or names no block, so it reads fields by no name its text shows (the wide set, docs/BUILDER.md
/// "Heavy runs" item 3a).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct KitHit {
    /// The reason as printed.
    pub reason: String,
    /// Whether the suite is in the wide set for this reason.
    pub generic: bool,
}

impl KitHit {
    fn named(reason: String) -> Self {
        Self { reason, generic: false }
    }

    fn generic(reason: String) -> Self {
        Self { reason, generic: true }
    }
}

/// Which of a suite's files a key must be named in to list it: one that reads Kit's text (a value change), or any (a
/// deleted name).
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
enum KeyNamer {
    Text,
    Any,
}

/// Why this Kit-taking suite is listed for `change`, or None (`kit_hit`).
pub fn kit_hit(
    suite: &Suite,
    readers: &mut KitReaders<'_, '_>,
    change: &KitChange,
    all_blocks: &BTreeSet<String>,
) -> Option<KitHit> {
    if let Some(hit) = readers.show_hit(suite, change) {
        return hit;
    }
    if change.every {
        return Some(KitHit::named(NO_ONE_BLOCK.to_owned()));
    }
    named_hit(
        suite,
        readers,
        (&change.blocks, &change.keys),
        KeyNamer::Text,
        all_blocks,
    )
}

/// Why this Kit-taking suite is listed for a deleting change ([`crate::kitrule::KitRule::Deletes`]), or None: it reads
/// every field, names one of the touched sections' blocks or a deleted path's own name in any file, reads Kit by no
/// name (a whole tree, Kit indexed or iterated, no block named), or reads Kit's text and names a key `change` reaches,
/// as [`kit_hit`] lists it.
pub fn deletion_hit(
    suite: &Suite,
    readers: &mut KitReaders<'_, '_>,
    deletion: &Deletion,
    change: &KitChange,
    all_blocks: &BTreeSet<String>,
) -> Option<KitHit> {
    if let Some(hit) = readers.show_hit(suite, change) {
        return hit;
    }
    let own = (&deletion.blocks, &deletion.names);
    named_hit(suite, readers, own, KeyNamer::Any, all_blocks).or_else(|| {
        named_hit(
            suite,
            readers,
            (&BTreeSet::new(), &change.keys),
            KeyNamer::Text,
            all_blocks,
        )
    })
}

/// `kit_hit` past its whole-change reasons: a generic read, a named block, a key named in a `namer` file, or no
/// block named.
fn named_hit(
    suite: &Suite,
    readers: &mut KitReaders<'_, '_>,
    (blocks, keys): (&BTreeSet<String>, &BTreeSet<String>),
    namer: KeyNamer,
    all_blocks: &BTreeSet<String>,
) -> Option<KitHit> {
    if suite.reach_folders.iter().any(|(_, recursive)| *recursive) {
        return Some(KitHit::generic(WHOLE_TREE.to_owned()));
    }
    let found = readers.of_suite(suite);
    if let Some(whole) = &found.whole_path {
        return Some(KitHit::generic(format!("indexes or iterates Kit ({whole})")));
    }
    let hits: Vec<&String> = blocks.iter().filter(|b| found.names(b)).collect();
    if !hits.is_empty() {
        return Some(KitHit::named(kit_names(&hits)));
    }
    let named = |k: &str| match namer {
        KeyNamer::Text => found.regex_names(k),
        KeyNamer::Any => found.names(k),
    };
    let keys: Vec<&str> = keys
        .iter()
        .filter(|k| named(k) && char_len(k) >= SHORTEST_KEY)
        .map(String::as_str)
        .collect();
    if !keys.is_empty() {
        let lead = match namer {
            KeyNamer::Text => TEXT_NAMES,
            KeyNamer::Any => NAMES_DELETED,
        };
        return Some(KitHit::named(format!("{lead}{}", keys.join(", "))));
    }
    if !found.reads_text && !readers.names_a_block(&found, all_blocks) {
        return Some(KitHit::generic(NAMES_NO_BLOCK.to_owned()));
    }
    None
}

/// The reason this Kit-taking suite is on the run command for a change that narrows, or None (`field_hit`).
pub fn field_hit(suite: &Suite, readers: &mut KitReaders<'_, '_>, change: &KitChange) -> Option<String> {
    if let Some(hit) = readers.show_hit(suite, change) {
        return hit.map(|h| h.reason);
    }
    let found = readers.of_suite(suite);
    // A change Kit's values decided lists a field's reader only where it names a block that differs too: a field's
    // name alone (`take`) is common across Kit's blocks.
    if change.values == ValuesCheck::Compared && !change.blocks.iter().any(|b| found.names(b)) {
        return None;
    }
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
