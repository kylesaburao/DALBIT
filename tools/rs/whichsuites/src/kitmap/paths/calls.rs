//! A call statement of a Kit function as a write, for [`super::Paths::defined`]: `Kit.f(a, b)` on a line of its own,
//! where `function Kit.f(t, u)` is in Kit's text, writes what f writes ([`FnWrites`]):
//! - each argument that is a chain from Kit or an alias, at the keys f writes into the matching parameter (`t.key =`,
//!   `t[v] =` over a list of strings, so its strings), or whole when f writes it any other way or passes it on;
//! - every Kit path f's body writes itself, and what the Kit functions it calls write.
//!
//! A parameter f only reads (`t.key`, `t[k]`, `pairs(t)`, `return t`) isn't written. A call f makes whose arguments
//! can't be read on its line leaves f unknown, and so does a call of f inside its own writes (recursion): a call of an
//! unknown function is no call write, so its line defines what it did without one.

use std::collections::BTreeSet;
use std::rc::Rc;

use regex::Regex;

use super::super::lines::{assignment, split_list};
use super::{KIT_NAME, METHOD, Path, Paths, group, names};
use crate::py::re::compile;

/// A call statement: the callee's chain (group 1) and the text inside its parentheses (group 2), to the line's end.
const CALL_STATEMENT: &str = r"^\s*([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)+)\s*\((.*)\)\s*;?\s*$";
/// A call inside a line: the callee's chain (group 1, after no name character, dot or colon) up to its `(`.
const CALL_IN_LINE: &str = r"(?:^|[^\w.:])([A-Za-z_]\w*(?:\.[A-Za-z_]\w*)+)\s*\(";
/// A function head's parameter list (group 1).
const PARAMS: &str = r"\(([^)]*)\)";
/// A field after a parameter (group 1), then any further fields or indexes.
const FIELD: &str = r"^\s*\.\s*([A-Za-z_]\w*)";
/// Further fields or indexes after a parameter's first.
const MORE: &str = r"^(?:\s*\.\s*[A-Za-z_]\w*|\s*\[[^\]]*\])*";
/// An assignment's operator next (a compound one included), not a comparison.
const ASSIGNS: &str = r"^\s*(?:[-+*/%^]|\.\.|//)?=(?:[^=]|$)";
/// A call or a method call next.
const CALLED: &str = r"^\s*[:(]";
/// What reads a table whole without writing it: `return t`, `in t`, `pairs(t)`, `ipairs(t)`, `next(t`.
const READS_WHOLE_BEFORE: &str = r"(?:\breturn|\bin|\b(?:i?pairs|next)\s*\()\s*$";
/// A variadic parameter.
const VARARGS: &str = "...";
/// A parameter's type annotation.
const ANNOTATION: char = ':';

/// How a function writes one of its parameters.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ParamWrite {
    /// At these keys.
    Keys(BTreeSet<String>),
    /// At keys the text can't name.
    Whole,
}

impl ParamWrite {
    fn join(self, other: Self) -> Self {
        match (self, other) {
            (Self::Keys(mut a), Self::Keys(b)) => {
                a.extend(b);
                Self::Keys(a)
            }
            _ => Self::Whole,
        }
    }
}

/// What a Kit function writes: per parameter (None: only read), and the Kit paths its body writes.
#[derive(Debug, Clone, Default)]
pub struct FnWrites {
    params: Vec<Option<ParamWrite>>,
    direct: Vec<Path>,
    /// A call it makes can't be read, or it is still being read (recursion): its writes aren't known.
    unknown: bool,
}

/// The patterns calls are read with.
pub struct CallPatterns {
    statement: Regex,
    in_line: Regex,
    params: Regex,
    field: Regex,
    more: Regex,
    assigns: Regex,
    called: Regex,
    reads_whole_before: Regex,
}

impl CallPatterns {
    /// Compiled; None when one doesn't compile (calls then write nothing).
    pub fn new() -> Option<Self> {
        Some(Self {
            statement: compile(CALL_STATEMENT).ok()?,
            in_line: compile(CALL_IN_LINE).ok()?,
            params: compile(PARAMS).ok()?,
            field: compile(FIELD).ok()?,
            more: compile(MORE).ok()?,
            assigns: compile(ASSIGNS).ok()?,
            called: compile(CALLED).ok()?,
            reads_whole_before: compile(READS_WHOLE_BEFORE).ok()?,
        })
    }
}

/// The byte just past the bracket that closes the one opening at `open` in `text` (None: it doesn't close).
pub(super) fn closing(text: &str, open: usize) -> Option<usize> {
    let mut depth = 0usize;
    for (at, c) in text[open..].char_indices() {
        match c {
            '(' | '[' | '{' => depth += 1,
            ')' | ']' | '}' => {
                depth = depth.checked_sub(1)?;
                if depth == 0 {
                    return Some(open + at + c.len_utf8());
                }
            }
            _ => {}
        }
    }
    None
}

impl Paths<'_, '_> {
    /// The Kit path a chain names in statement `n` (from Kit, or an alias), when it names one.
    fn chain_path(&self, n: usize, chain: &str) -> Option<Path> {
        let mut parts = names(chain);
        let head = parts.next()?;
        let mut path = if head == KIT_NAME {
            Path::new()
        } else {
            self.alias(n, &head)?.clone()
        };
        path.extend(parts);
        (!path.is_empty()).then_some(path)
    }

    /// The statement of the Kit function at `path` (`function Kit.f(` or through an alias), memoised.
    fn function_at(&self, path: &Path) -> Option<usize> {
        let mut found = self.functions.borrow_mut();
        let map = found.get_or_insert_with(|| {
            let (p, parsed) = (self.p, self.parsed);
            let mut map = std::collections::BTreeMap::new();
            for (n, s) in parsed.statements.iter().enumerate() {
                if let Some(head) = p.function_head.captures(self.code(s.start))
                    && let Some(at) = self.chain_path(n, &group(&head, 1).replace(METHOD, "."))
                {
                    map.entry(at).or_insert(n);
                }
            }
            map
        });
        map.get(path).copied()
    }

    /// What the Kit function at `path` writes, memoised; unknown while it is being read.
    fn function_writes(&self, path: &Path) -> Rc<FnWrites> {
        if let Some(found) = self.fn_writes.borrow().get(path) {
            return Rc::clone(found);
        }
        let reading = Rc::new(FnWrites {
            unknown: true,
            ..FnWrites::default()
        });
        self.fn_writes.borrow_mut().insert(path.clone(), reading);
        let found = Rc::new(self.read_function(path));
        self.fn_writes.borrow_mut().insert(path.clone(), Rc::clone(&found));
        found
    }

    fn read_function(&self, path: &Path) -> FnWrites {
        let unknown = FnWrites {
            unknown: true,
            ..FnWrites::default()
        };
        let (Some(cp), Some(n)) = (self.calls.as_ref(), self.function_at(path)) else {
            return unknown;
        };
        let s = &self.parsed.statements[n];
        let head = self.code(s.start);
        let Some(list) = cp.params.captures(head) else {
            return unknown;
        };
        let params: Vec<String> = split_list(group(&list, 1))
            .into_iter()
            .map(|p| p.split(ANNOTATION).next().unwrap_or_default().trim().to_owned())
            .collect();
        let mut out = FnWrites {
            params: vec![None; params.len()],
            ..FnWrites::default()
        };
        let mut words = Vec::with_capacity(params.len());
        for param in &params {
            if param.is_empty() || param == VARARGS {
                words.push(None);
                continue;
            }
            match compile(&format!(r"(?:^|[^\w.:])({})\b", regex::escape(param))) {
                Ok(word) => words.push(Some(word)),
                Err(_) => return unknown,
            }
        }
        for j in s.start + 1..=s.end {
            let code = self.code(j);
            out.direct.extend(self.write_bases(n, s, j));
            if !self.nested_calls(n, code, &params, &mut out) {
                return unknown;
            }
            for (k, word) in words.iter().enumerate() {
                let Some(word) = word else {
                    continue;
                };
                if let Some(write) = self.param_write(cp, n, j, code, word) {
                    let joined = match out.params[k].take() {
                        Some(before) => before.join(write),
                        None => write,
                    };
                    out.params[k] = Some(joined);
                }
            }
        }
        out
    }

    /// Adds what the Kit functions called on a line of statement `n` (inside a function with `params`) write; false
    /// when one is unknown or its arguments can't be read on the line.
    fn nested_calls(&self, n: usize, code: &str, params: &[String], out: &mut FnWrites) -> bool {
        let Some(cp) = self.calls.as_ref() else {
            return false;
        };
        for call in cp.in_line.captures_iter(code) {
            let Some(callee) = self.chain_path(n, group(&call, 1)) else {
                continue;
            };
            if self.function_at(&callee).is_none() {
                continue;
            }
            let Some(open) = call.get(0).map(|m| m.end() - 1) else {
                return false;
            };
            let Some(close) = closing(code, open) else {
                return false;
            };
            let writes = self.function_writes(&callee);
            if writes.unknown {
                return false;
            }
            out.direct.extend(writes.direct.iter().cloned());
            let args = split_list(&code[open + 1..close - 1]);
            for (k, write) in writes.params.iter().enumerate() {
                let (Some(write), Some(arg)) = (write, args.get(k)) else {
                    continue;
                };
                if let Some(at) = params.iter().position(|p| p == arg) {
                    let joined = match out.params[at].take() {
                        Some(before) => before.join(write.clone()),
                        None => write.clone(),
                    };
                    out.params[at] = Some(joined);
                } else if let Some(base) = self.chain_path(n, arg) {
                    out.direct.extend(keyed(base, write));
                }
            }
        }
        true
    }

    /// How line `j` (statement `n`, its `code`) writes the parameter `word` finds (group 1); None when it only reads
    /// it.
    fn param_write(&self, cp: &CallPatterns, n: usize, j: usize, code: &str, word: &Regex) -> Option<ParamWrite> {
        let value_at = assignment(code).map_or(0, |(_, at)| at);
        let mut write: Option<ParamWrite> = None;
        let mut add = |w: ParamWrite| {
            write = Some(match write.take() {
                Some(before) => before.join(w),
                None => w,
            });
        };
        for m in word.captures_iter(code).filter_map(|c| c.get(1)) {
            let (before, after) = (&code[..m.start()], &code[m.end()..]);
            let target = m.start() < value_at;
            if let Some(field) = cp.field.captures(after) {
                let rest = &after[field.get(0).map_or(0, |f| f.end())..];
                let rest = &rest[cp.more.find(rest).map_or(0, |m| m.end())..];
                if target || cp.assigns.is_match(rest) || cp.called.is_match(rest) {
                    add(ParamWrite::Keys(BTreeSet::from([group(&field, 1).to_owned()])));
                }
            } else if after.trim_start().starts_with('[') {
                let open = after.len() - after.trim_start().len();
                let close = closing(after, open)?;
                let rest = &after[close..];
                let more = cp.more.find(rest).map_or(0, |m| m.end());
                if target || cp.assigns.is_match(&rest[more..]) || cp.called.is_match(&rest[more..]) {
                    let keys = (more == 0).then(|| self.loop_keys(n, j, &after[open..close])).flatten();
                    add(keys.map_or(ParamWrite::Whole, |k| ParamWrite::Keys(k.into_iter().collect())));
                }
            } else if !cp.reads_whole_before.is_match(before) || target {
                add(ParamWrite::Whole);
            }
        }
        write
    }

    /// What a call statement on line `i` of statement `n` writes, when it calls a known Kit function (None: it isn't
    /// one, the function's writes aren't known, or it writes an argument that names no Kit path, a table the
    /// statement may store into Kit later).
    pub(super) fn call_writes(&self, n: usize, i: usize) -> Option<Vec<Path>> {
        if let Some(found) = self.call_lines.borrow().get(&i) {
            return found.clone();
        }
        let found = self.read_call_writes(n, i);
        self.call_lines.borrow_mut().insert(i, found.clone());
        found
    }

    fn read_call_writes(&self, n: usize, i: usize) -> Option<Vec<Path>> {
        let (callee, args) = self.call_statement(n, i)?;
        let writes = self.function_writes(&callee);
        if writes.unknown {
            return None;
        }
        let mut out = writes.direct.clone();
        for (k, write) in writes.params.iter().enumerate() {
            if let Some(write) = write {
                out.extend(keyed(self.chain_path(n, args.get(k)?.as_str())?, write));
            }
        }
        Some(out)
    }
}

impl Paths<'_, '_> {
    /// A call statement of a known Kit function on line `i` of statement `n`: the function's path and the argument
    /// texts.
    pub(super) fn call_statement(&self, n: usize, i: usize) -> Option<(Path, Vec<String>)> {
        let cp = self.calls.as_ref()?;
        let code = self.code(i);
        let call = cp.statement.captures(code)?;
        let open = call.get(2).map(|m| m.start() - 1)?;
        if closing(code, open)? != call.get(2).map(|m| m.end() + 1)? {
            return None;
        }
        let callee = self.chain_path(n, group(&call, 1))?;
        self.function_at(&callee)?;
        let args = split_list(group(&call, 2)).into_iter().map(str::to_owned).collect();
        Some((callee, args))
    }

    /// The Kit paths a call statement of a known Kit function on line `i` passes as arguments.
    pub(super) fn call_arguments(&self, n: usize, i: usize) -> Vec<Path> {
        self.call_statement(n, i)
            .map(|(_, args)| args.iter().filter_map(|a| self.chain_path(n, a)).collect())
            .unwrap_or_default()
    }
}

/// `base` at the keys of `write`, or whole.
fn keyed(base: Path, write: &ParamWrite) -> Vec<Path> {
    match write {
        ParamWrite::Whole => vec![base],
        ParamWrite::Keys(keys) => keys
            .iter()
            .map(|key| base.iter().cloned().chain(std::iter::once(key.clone())).collect())
            .collect(),
    }
}
