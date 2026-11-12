//! Kit paths in Kit's own text, for [`super::sections`]: the paths a line defines ([`Paths::defined`]) and the paths it
//! reads ([`Paths::reads`]), aliases resolved within a statement.
//!
//! A path is a value's keys from Kit down (`["Atmosphere", "Keys", "Golden", "Atmosphere", "Haze"]`). A line's base is
//! the nearest write at or above it: its statement's `Kit.A.B =` head, a compound's `Kit.A.B =` write, or a write
//! through an alias (`K.Dawn =`, `local K = Kit.Atmosphere.Keys`). Below the base come the keys of the tables still open
//! at the end of each enclosing line (outer first), then one path per key the line itself names, each under the tables
//! open before it on the line (`Glare = 0.6, Haze = 1.0 },` changes `...Glare` and `...Haze`); a line naming no key
//! defines the path of what holds it.
//!
//! An alias is a name a statement's `local` line binds to a chain from Kit or an earlier alias (`local a, b = Kit.X,
//! a.Y`; in `local n, D = V.Note, Kit.Display` only D); a one-line top-level one is seen by every statement, as is a
//! top-level local stored whole into Kit (`local Joint = {}` with `Kit.Joint = Joint`). A function's head (`function
//! Joint.audit(`) writes the path its name resolves to, and a call statement of a Kit function writes what that
//! function writes ([`calls`]). A line reads every chain from Kit or an alias on it (its write target aside), up to
//! the first name the text can't follow (`[`, `:`, a call), so a read the text can't resolve reads the whole of what
//! it names, with one exception: a chain indexed by the value of an enclosing `for _, v in L do` (or `ipairs(L)`)
//! over a list of strings only, L a Kit list (one `L = { "a", "b" }` statement, no other write into it, no call
//! passing it) or an inline `{ "a", "b" }`, reads the chain at each of those strings (`Kit.displaySpacing`'s
//! `Kit.Display[name]` over Kit.DisplaySpacing), and an assignment to such an index writes there. Kit itself indexed
//! by a variable, or iterated, reads all of Kit (`reads_kit_whole`); an alias's own value on its defining line isn't a
//! read.

mod calls;

use std::cell::RefCell;
use std::collections::{BTreeMap, BTreeSet};
use std::rc::Rc;

use regex::Regex;

use super::lines::{after_write, assignment, line_keys_open, split_list};
use super::parse::{Kind, Parsed, Statement};
use crate::patterns::Patterns;
use crate::py::re::{compile, find_all_not_after, group, is_word};

/// A value's keys from Kit down.
pub type Path = Vec<String>;

/// Kit's own name, the head of a chain from Kit.
pub const KIT_NAME: &str = "Kit";
/// What separates a chain's names.
const DOT: char = '.';
/// A method's separator in a function's name (`function a.b:c`), read as a field.
const METHOD: &str = ":";
/// Where an indexed target's index starts.
const INDEX_OPEN: char = '[';
/// A `for _, v in L do` (or `ipairs(L)`) loop's head: the value's name (group 1) and the list's chain (group 2), or
/// an inline list's opening brace (group 3).
const LIST_LOOP: &str = r"^\s*for\s+[A-Za-z_]\w*\s*,\s*([A-Za-z_]\w*)\s+in\s+(?:ipairs\s*\(\s*)?(?:([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*)\s*\)?\s*do\b|(\{))";
/// A chain's index by a name (group 1), at the text right after the chain.
const NAME_INDEX: &str = r"^\[\s*([A-Za-z_]\w*)\s*\]";
/// What a list of strings' code holds besides its strings (`Parsed::code` empties each string to `""`): separators,
/// its braces and space.
const LIST_CODE: &str = r#"^[\s,{}]*(?:""[\s,{}]*)*$"#;
/// Starts a Luau comment.
const COMMENT: &str = "--";
/// A string as `Parsed::code` leaves it.
const BARE_STRING: &str = "\"\"";

/// The names of a dotted chain's text.
fn names(chain: &str) -> impl Iterator<Item = String> + '_ {
    chain.split(DOT).filter(|n| !n.is_empty()).map(str::to_owned)
}

/// An alias a `local` line binds: its name, its path and its value's text.
type LineAlias = (String, Path, String);

/// Kit's text with each statement's aliases, for paths.
pub struct Paths<'a, 't> {
    p: &'a Patterns,
    parsed: &'a Parsed<'t>,
    /// statement -> alias -> path, and the lines that define one.
    aliases: Vec<(BTreeMap<String, Path>, Vec<usize>)>,
    /// The top-level aliases (`local LH = Kit.LiftHall`), seen by every statement.
    global: BTreeMap<String, Path>,
    /// Lines that bind aliases among other values: each alias's name and value text, which the line doesn't read.
    partial: BTreeMap<usize, BTreeSet<String>>,
    /// LIST_LOOP, NAME_INDEX and LIST_CODE, compiled (None: lists aren't followed, so such an index reads its chain).
    lists: Option<(Regex, Regex, Regex)>,
    /// Each Kit list of strings asked for, with its strings (None: not one, or still being read).
    list_strings: RefCell<BTreeMap<Path, Option<Vec<String>>>>,
    /// The patterns call statements are read with (None: calls write nothing of their own).
    calls: Option<calls::CallPatterns>,
    /// Each Kit function's path and statement, once read.
    functions: RefCell<Option<BTreeMap<Path, usize>>>,
    /// Each Kit function asked for, with what it writes.
    fn_writes: RefCell<BTreeMap<Path, Rc<calls::FnWrites>>>,
    /// Each line asked for, with what its call statement writes.
    call_lines: RefCell<BTreeMap<usize, Option<Vec<Path>>>>,
    /// Each line's code (`Parsed::code`), read once.
    codes: Vec<String>,
    /// Each list loop's head line: its value's name, and its list's chain or its inline list's `{` byte.
    loops: BTreeMap<usize, (String, LoopList)>,
}

/// What a list loop walks.
#[derive(Debug, Clone)]
enum LoopList {
    /// A chain naming a list (`for _, v in Kit.L do`).
    Chain(String),
    /// An inline list, its `{` at this byte of the head line's code.
    Inline(usize),
}

impl<'a, 't> Paths<'a, 't> {
    /// Finds every statement's aliases: a top-level `local` statement of one line whose values are chains is a
    /// top-level alias; another statement's own `local` lines are its aliases.
    pub fn new(p: &'a Patterns, parsed: &'a Parsed<'t>) -> Self {
        let codes: Vec<String> = (0..parsed.lines.len()).map(|i| parsed.code(p, i)).collect();
        let mut global: BTreeMap<String, Path> = BTreeMap::new();
        let mut aliases = Vec::with_capacity(parsed.statements.len());
        let mut partial: BTreeMap<usize, BTreeSet<String>> = BTreeMap::new();
        for s in &parsed.statements {
            let mut found: BTreeMap<String, Path> = BTreeMap::new();
            let mut lines = Vec::new();
            for (j, code) in codes.iter().enumerate().take(s.end + 1).skip(s.start) {
                let known = |name: &str| found.get(name).or_else(|| global.get(name)).cloned();
                if let Some((defined, every)) = Self::alias_line(p, code, known) {
                    if every {
                        lines.push(j);
                    } else {
                        let own = defined
                            .iter()
                            .flat_map(|(name, _, value)| [name.clone(), value.clone()]);
                        partial.insert(j, own.collect());
                    }
                    found.extend(defined.into_iter().map(|(name, path, _)| (name, path)));
                }
            }
            if s.kind == Kind::Local {
                global.extend(std::mem::take(&mut found));
            }
            aliases.push((found, lines));
        }
        let top_locals = parsed.top_locals();
        for (n, s) in parsed.statements.iter().enumerate() {
            if let Some((name, path)) = Self::stored_local(p, &codes[s.start], &top_locals) {
                global.insert(name, path);
                aliases[n].1.push(s.start);
            }
        }
        let lists = match (compile(LIST_LOOP), compile(NAME_INDEX), compile(LIST_CODE)) {
            (Ok(head), Ok(index), Ok(code)) => Some((head, index, code)),
            _ => None,
        };
        let mut loops = BTreeMap::new();
        if let Some((head, _, _)) = &lists {
            for (i, code) in codes.iter().enumerate() {
                if let Some(found) = head.captures(code) {
                    let list = match found.get(3) {
                        Some(open) => LoopList::Inline(open.start()),
                        None => LoopList::Chain(group(&found, 2).to_owned()),
                    };
                    loops.insert(i, (group(&found, 1).to_owned(), list));
                }
            }
        }
        Self {
            p,
            parsed,
            aliases,
            global,
            partial,
            lists,
            list_strings: RefCell::new(BTreeMap::new()),
            calls: calls::CallPatterns::new(),
            functions: RefCell::new(None),
            fn_writes: RefCell::new(BTreeMap::new()),
            call_lines: RefCell::new(BTreeMap::new()),
            codes,
            loops,
        }
    }

    /// A top-level local stored whole into Kit (`Kit.Joint = Joint`): the local and the path it becomes.
    fn stored_local(p: &Patterns, code: &str, top_locals: &BTreeSet<String>) -> Option<(String, Path)> {
        let (targets, value) = assignment(code)?;
        let [target] = targets.as_slice() else {
            return None;
        };
        let chain = p.whole_chain.captures(target)?;
        let name = code[value..].trim();
        (group(&chain, 1) == KIT_NAME && top_locals.contains(name))
            .then(|| (name.to_owned(), names(group(&chain, 2)).collect()))
    }

    /// Line `i`'s code.
    fn code(&self, i: usize) -> &str {
        self.codes.get(i).map_or("", String::as_str)
    }

    /// The top-level aliases' names.
    pub fn global_names(&self) -> impl Iterator<Item = &String> {
        self.global.keys()
    }

    /// The path alias `name` stands for in statement `n`.
    fn alias(&self, n: usize, name: &str) -> Option<&Path> {
        self.aliases[n].0.get(name).or_else(|| self.global.get(name))
    }

    /// A `local` line's aliases: (alias, path, its value's text) per name bound to a chain from Kit or a known alias,
    /// and whether every value is one; None when none is.
    fn alias_line(p: &Patterns, code: &str, known: impl Fn(&str) -> Option<Path>) -> Option<(Vec<LineAlias>, bool)> {
        let list = p.local_list.captures(code)?;
        let names_part: Vec<&str> = split_list(group(&list, 1));
        let values = split_list(group(&list, 2));
        if names_part.len() != values.len() {
            return None;
        }
        let mut out = Vec::new();
        for (name, value) in names_part.into_iter().zip(values) {
            let Some(chain) = p.whole_chain.captures(value) else {
                continue;
            };
            let head = group(&chain, 1);
            let Some(mut path) = (if head == KIT_NAME {
                Some(Path::new())
            } else {
                known(head)
            }) else {
                continue;
            };
            path.extend(names(group(&chain, 2)));
            out.push((name.to_owned(), path, value.to_owned()));
        }
        let every = out.len() == split_list(group(&list, 2)).len();
        (!out.is_empty()).then_some((out, every))
    }

    /// The strings of the Kit list at `path`: one block statement `path = { "a", "b", ... }` holding only strings,
    /// and no other line writing into it; None otherwise. Memoised.
    fn list_strings(&self, path: &Path) -> Option<Vec<String>> {
        if let Some(found) = self.list_strings.borrow().get(path) {
            return found.clone();
        }
        self.list_strings.borrow_mut().insert(path.clone(), None);
        let found = self.find_list_strings(path);
        self.list_strings.borrow_mut().insert(path.clone(), found.clone());
        found
    }

    fn find_list_strings(&self, path: &Path) -> Option<Vec<String>> {
        let (_, _, list_code) = self.lists.as_ref()?;
        let parsed = self.parsed;
        let mut owner = None;
        for (n, s) in parsed.statements.iter().enumerate() {
            for j in s.start..=s.end {
                let mut writes = self.write_bases(n, s, j);
                writes.extend(self.call_arguments(n, j));
                if !writes.iter().any(|w| w.starts_with(path) || path.starts_with(w)) {
                    continue;
                }
                let is_head = j == s.start && s.kind == Kind::Block && writes == [path.clone()];
                if !is_head || owner.replace(n).is_some() {
                    return None;
                }
            }
        }
        let s = &parsed.statements[owner?];
        let code = self.code(s.start);
        let open = after_write(code)
            .find('{')
            .map(|at| code.len() - after_write(code).len() + at)?;
        self.strings_from(s.start, open, list_code)
    }

    /// The strings of a list of strings whose `{` is at byte `open` of line `first`'s code, to its closing `}` (on
    /// that line or a later one); None when it holds anything else or doesn't close.
    fn strings_from(&self, first: usize, open: usize, list_code: &Regex) -> Option<Vec<String>> {
        let (p, parsed) = (self.p, self.parsed);
        let mut code = String::new();
        let mut last = first;
        let end = loop {
            let line_code = self.code(last);
            code.push_str(if last == first {
                line_code.get(open..)?
            } else {
                line_code
            });
            code.push('\n');
            if let Some(end) = calls::closing(&code, 0) {
                break end;
            }
            last += 1;
            if last >= parsed.lines.len() {
                return None;
            }
        };
        if !list_code.is_match(&code[..end]) {
            return None;
        }
        let mut strings = Vec::new();
        for k in first..=last {
            let line = parsed.lines[k];
            let mut from = 0;
            for m in p.string.find_iter(line) {
                if line[from..m.start()].contains(COMMENT) {
                    break;
                }
                strings.push(m.as_str()[1..m.as_str().len() - 1].to_owned());
                from = m.end();
            }
        }
        (code[..end].matches(BARE_STRING).count() == strings.len()).then_some(strings)
    }

    /// The keys a chain followed by `after` is indexed at on line `i` of statement `n`: the strings of the list an
    /// enclosing loop's value walks, when it indexes by that value; None for any other index (or none).
    fn loop_keys(&self, n: usize, i: usize, after: &str) -> Option<Vec<String>> {
        let (_, index, list_code) = self.lists.as_ref()?;
        let name = group(&index.captures(after)?, 1);
        let s = &self.parsed.statements[n];
        let (j, (_, list)) = self
            .loops
            .range(s.start..=i)
            .rev()
            .find(|(_, (value, _))| value == name)?;
        let chain = match list {
            LoopList::Inline(open) => return self.strings_from(*j, *open, list_code),
            LoopList::Chain(chain) => chain,
        };
        let mut list_names = names(chain);
        let first = list_names.next()?;
        let mut list = if first == KIT_NAME {
            Path::new()
        } else {
            self.alias(n, &first)?.clone()
        };
        list.extend(list_names);
        if list.is_empty() {
            return None;
        }
        self.list_strings(&list)
    }

    fn statement(&self, i: usize) -> Option<(usize, &'a Statement)> {
        let parsed: &'a Parsed<'t> = self.parsed;
        parsed
            .owner
            .get(i)
            .copied()
            .flatten()
            .map(|n| (n, &parsed.statements[n]))
    }

    /// The paths a write on line `i` of statement `n` names: a block statement's head, or each target of an
    /// assignment that is a chain from Kit or an alias (`Kit.A.B =`, `K.Dawn, K.Dusk =`); empty when it writes none.
    fn write_bases(&self, n: usize, s: &Statement, i: usize) -> Vec<Path> {
        let code = self.code(i);
        if i == s.start && s.kind == Kind::Block {
            return self
                .p
                .kit_head
                .captures(code)
                .map(|head| {
                    std::iter::once(group(&head, 1).to_owned())
                        .chain(names(group(&head, 2)))
                        .collect()
                })
                .into_iter()
                .collect();
        }
        let function = self
            .p
            .function_head
            .captures(code)
            .map(|m| group(&m, 1).replace(METHOD, "."));
        let targets: Vec<&str> = match (&function, assignment(code)) {
            (Some(name), _) => vec![name.as_str()],
            (None, Some((targets, _))) => targets,
            (None, None) => self
                .p
                .mutating_call
                .captures_iter(code)
                .filter_map(|m| m.get(1).map(|t| t.as_str()))
                .collect(),
        };
        targets
            .into_iter()
            .flat_map(|target| {
                let chain_text = target.split(INDEX_OPEN).next().unwrap_or_default();
                let Some(chain) = self.p.whole_chain.captures(chain_text.trim()) else {
                    return Vec::new();
                };
                if group(&chain, 2).is_empty() {
                    return Vec::new(); // a key, or a local reassigned: no write into Kit
                }
                let head = group(&chain, 1);
                let mut base = if head == KIT_NAME {
                    Path::new()
                } else {
                    match self.alias(n, head) {
                        Some(path) => path.clone(),
                        None => return Vec::new(),
                    }
                };
                base.extend(names(group(&chain, 2)));
                if base.is_empty() {
                    return Vec::new();
                }
                let index = target[chain_text.len()..].trim();
                let whole_index = self.lists.as_ref().and_then(|(_, by_name, _)| by_name.find(index));
                match whole_index
                    .filter(|m| m.end() == index.len())
                    .and_then(|_| self.loop_keys(n, i, index))
                {
                    Some(keys) => keys
                        .into_iter()
                        .map(|key| base.iter().cloned().chain(std::iter::once(key)).collect())
                        .collect(),
                    None => vec![base],
                }
            })
            .collect()
    }

    /// Whether line `i` writes a Kit path (its statement's head, an assignment to Kit or an alias, or a call of a Kit
    /// function that writes one).
    pub fn writes_at(&self, i: usize) -> bool {
        self.statement(i).is_some_and(|(n, s)| {
            !self.write_bases(n, s, i).is_empty() || self.call_writes(n, i).is_some_and(|w| !w.is_empty())
        })
    }

    /// The paths line `i` defines: each base at or above it, the tables open around it, and each key it names; empty
    /// when no write is at or above it in its statement.
    pub fn defined(&self, i: usize) -> Vec<Path> {
        let Some((n, s)) = self.statement(i) else {
            return Vec::new();
        };
        if let Some(writes) = self.call_writes(n, i) {
            return writes;
        }
        let mut between: Vec<Path> = Vec::new();
        let mut bases = self.write_bases(n, s, i);
        if bases.is_empty() {
            for j in self.parsed.enclosing_lines(s, i) {
                let code = self.code(j);
                bases = self.write_bases(n, s, j);
                between.push(line_keys_open(self.p, after_write(code)).1);
                if !bases.is_empty() {
                    break;
                }
            }
        }
        let below: Path = between.into_iter().rev().flatten().collect();
        let code = self.code(i);
        let (keys, _) = line_keys_open(self.p, after_write(code));
        let mut out = Vec::new();
        for base in bases {
            let path: Path = base.into_iter().chain(below.iter().cloned()).collect();
            if keys.is_empty() {
                out.push(path);
            } else {
                out.extend(
                    keys.iter()
                        .map(|key| path.iter().cloned().chain(key.iter().cloned()).collect()),
                );
            }
        }
        out
    }

    /// The paths line `i` reads (its write target aside); an empty path reads all of Kit.
    pub fn reads(&self, i: usize) -> Vec<Path> {
        let Some((n, _)) = self.statement(i) else {
            return Vec::new();
        };
        if self.aliases[n].1.contains(&i) {
            return Vec::new();
        }
        let alias_values = self.partial.get(&i);
        let full = self.code(i);
        let code = after_write(full);
        let mut found = Vec::new();
        if super::sections::reads_kit_whole(self.p, code) {
            found.push(Path::new());
        }
        let rejects = |c: char| is_word(c) || c == DOT;
        for m in find_all_not_after(&self.p.dotted_chain, code, rejects) {
            if alias_values.is_some_and(|values| values.contains(m.as_str())) {
                continue;
            }
            let mut parts = names(m.as_str());
            let Some(head) = parts.next() else {
                continue;
            };
            let base = if head == KIT_NAME {
                Some(Path::new())
            } else {
                self.alias(n, &head).cloned()
            };
            if let Some(mut path) = base {
                path.extend(parts);
                if path.is_empty() && head == KIT_NAME {
                    continue;
                }
                match (!path.is_empty())
                    .then(|| self.loop_keys(n, i, &code[m.end()..]))
                    .flatten()
                {
                    Some(keys) => found.extend(keys.into_iter().map(|key| {
                        let mut keyed = path.clone();
                        keyed.push(key);
                        keyed
                    })),
                    None => found.push(path),
                }
            }
        }
        found
    }
}
