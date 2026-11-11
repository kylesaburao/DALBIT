//! The static evaluator's core: the machine's state and modules (loaded once, on `require(script.Parent.<Name>)`).
//! Top-level statements and `do` blocks run in order as Luau runs them ([`crate::exec`]); a loop or branch isn't run
//! but traced ([`crate::walk`]), and what it may change becomes unknown. Expressions are in [`crate::eval_expr`],
//! calls in [`crate::call`].

use std::collections::BTreeMap;
use std::path::Path;

use crate::ast::Span;
use crate::env::Env;
use crate::error::KitError;
use crate::heap::{Heap, Slot, SpanKey, Unknown, Val};
use crate::lex::tokenize;
use crate::parse::parse_module;
use crate::source::{FileId, Sources as Files, module_name, siblings};
use crate::taint::Effects;
use crate::value::Key;
use crate::values::Values;

/// What a loop or branch statement's trace says changed values.
pub const REASON_LOOP: &str = "a loop may change it";
/// What a branch's trace says.
pub const REASON_BRANCH: &str = "an if statement may change it";
/// What a traced call's trace says.
pub const REASON_CALL: &str = "a call kit doesn't evaluate may change it";
/// What an assignment into a value known only when Kit runs says.
pub const REASON_WRITE: &str = "an assignment through a value known only when Kit runs may change it";
/// A key known only when Kit runs.
pub const REASON_KEY: &str = "an assignment with a key known only when Kit runs may change it";

/// A module's state.
enum Module {
    /// Being evaluated (a second require is a loop).
    Loading,
    /// Evaluated: the value it returned.
    Done(Slot),
}

/// The evaluator: the files read, the heap and the modules loaded.
pub struct Machine<'r> {
    repo: &'r Path,
    /// The source files read.
    pub files: Files,
    /// Every table, function and binding.
    pub heap: Heap,
    modules: BTreeMap<&'static str, Module>,
    siblings: Vec<&'static str>,
    /// The file being evaluated.
    pub(crate) file: FileId,
    /// Each trace that made every table and local unknown (none in today's Kit).
    pub global_taints: Vec<Unknown>,
    /// What each trace marked, by its id.
    pub(crate) effects: Vec<Effects>,
    /// Luau calls being run, nested.
    pub(crate) depth: usize,
    /// The varargs of each Luau call being run, innermost last.
    pub(crate) frames: Vec<Values>,
}

impl<'r> Machine<'r> {
    /// A machine reading modules under `repo`.
    pub fn new(repo: &'r Path) -> Self {
        Self {
            repo,
            files: Files::default(),
            heap: Heap::default(),
            modules: BTreeMap::new(),
            siblings: Vec::new(),
            file: 0,
            global_taints: Vec::new(),
            effects: Vec::new(),
            depth: 0,
            frames: Vec::new(),
        }
    }

    /// Evaluates the entry module `path` and returns the value it returns.
    pub fn load_entry(&mut self, path: &'static str) -> Result<Slot, KitError> {
        let file = self.files.read(self.repo, path)?;
        self.siblings = siblings(&self.files.files[file].text);
        self.evaluate(path, file)
    }

    /// The sibling module a `require(script.Parent.<name>)` names, if Kit reads it.
    pub(crate) fn sibling(&self, name: &str) -> Option<&'static str> {
        self.siblings.iter().copied().find(|path| module_name(path) == name)
    }

    /// The value module `path` returned, if it has been evaluated.
    pub(crate) fn loaded(&self, path: &str) -> Option<Val> {
        match self.modules.get(path) {
            Some(Module::Done(slot)) => Some(slot.val.clone()),
            _ => None,
        }
    }

    /// The value module `path` returns, evaluating it on its first require.
    pub(crate) fn require(&mut self, path: &'static str, at: SpanKey) -> Result<Slot, KitError> {
        match self.modules.get(path) {
            Some(Module::Done(slot)) => Ok(slot.clone()),
            Some(Module::Loading) => Err(KitError::Require {
                place: self.place(at),
                reason: format!("{path} requires itself in a loop"),
            }),
            None => {
                let file = self.files.read(self.repo, path)?;
                self.evaluate(path, file)
            }
        }
    }

    fn evaluate(&mut self, path: &'static str, file: FileId) -> Result<Slot, KitError> {
        self.modules.insert(path, Module::Loading);
        let text = &self.files.files[file].text;
        let place = |files: &Files, at: usize| files.place(file, at);
        let tokens = tokenize(text).map_err(|(at, reason)| KitError::Lex {
            place: place(&self.files, at),
            reason,
        })?;
        let stmts = parse_module(tokens).map_err(|(at, reason)| KitError::Parse {
            place: place(&self.files, at),
            reason,
        })?;
        let saved = self.file;
        self.file = file;
        let mut env: Env = None;
        let result = self.exec_block(&stmts, &mut env);
        self.file = saved;
        let result = result?;
        let end = SpanKey {
            file,
            span: Span { start: 0, end: 0 },
        };
        let slot = result.map(|values| values.first()).ok_or_else(|| KitError::Eval {
            place: self.place(end),
            reason: "returns no value".to_owned(),
        })?;
        self.modules.insert(path, Module::Done(slot.clone()));
        Ok(slot)
    }

    /// The span key of `span` in the file being evaluated.
    pub(crate) fn key(&self, span: Span) -> SpanKey {
        SpanKey { file: self.file, span }
    }

    /// The file and line of `at`.
    pub(crate) fn place(&self, at: SpanKey) -> crate::error::Place {
        self.files.place(at.file, at.span.start)
    }

    /// A [`KitError::Eval`] at `span` in the file being evaluated.
    pub(crate) fn eval_error(&self, span: Span, reason: String) -> KitError {
        KitError::Eval {
            place: self.place(self.key(span)),
            reason,
        }
    }
}

/// The table key a value is, if it is a string or an integral number.
pub fn to_key(val: &Val) -> Option<Key> {
    match val {
        Val::Str(s) => Some(Key::Name(s.to_string())),
        // An integral number in i64's range is an index key; the cast is exact there.
        Val::Num(n) if n.fract() == 0.0 && n.abs() < I64_EXACT => Some(Key::Index(*n as i64)),
        _ => None,
    }
}

/// Integral doubles below this magnitude convert to i64 exactly (2^53).
const I64_EXACT: f64 = 9_007_199_254_740_992.0;
