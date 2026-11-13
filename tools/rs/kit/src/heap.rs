//! The evaluator's store: internal values ([`Val`]), tables shared by reference as Luau's are, the source spans
//! that decide each slot ([`Sources`]), and the taint a loop, branch or traced call leaves on what it may change. A
//! table the evaluator froze (`table.freeze`, run statically) takes no new taint: Luau refuses every write to it, so its
//! entries can't change. Freezing is shallow, as Luau's is: the tables it holds take taint as any other.

use std::collections::{BTreeMap, BTreeSet};
use std::sync::Arc;

use crate::ast::Span;
use crate::source::FileId;
use crate::value::{Color3, EnumItem, Key, Vector3};

/// A table's index in the heap.
pub type TableId = usize;
/// A function's index in the heap.
pub type FuncId = usize;

/// A span in one file: the unit of source text a fingerprint hashes.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub struct SpanKey {
    /// The file.
    pub file: FileId,
    /// The span.
    pub span: Span,
}

/// The spans that decide a value, sorted and without repeats.
#[derive(Debug, Clone, Default, PartialEq, Eq)]
pub struct Sources(Vec<SpanKey>);

impl Sources {
    /// The sources of one span.
    pub fn one(key: SpanKey) -> Self {
        Self(vec![key])
    }

    /// Adds `other`'s spans.
    pub fn add(&mut self, other: &Sources) {
        if other.0.is_empty() {
            return;
        }
        let mut merged: Vec<SpanKey> = self.0.iter().chain(other.0.iter()).copied().collect();
        merged.sort_unstable();
        merged.dedup();
        self.0 = merged;
    }

    /// These sources and `other`'s.
    #[must_use]
    pub fn with(mut self, other: &Sources) -> Self {
        self.add(other);
        self
    }

    /// The spans, in file and offset order.
    pub fn spans(&self) -> &[SpanKey] {
        &self.0
    }
}

/// Why a value is only known when Kit runs, and the statement or expression that decides it.
#[derive(Debug, Clone, PartialEq)]
pub struct Unknown {
    /// The statement or expression.
    pub at: SpanKey,
    /// The reason, in words.
    pub reason: Arc<str>,
    /// The trace that made it (`crate::taint`): what the value may be is among what that trace marked, so a call or
    /// write through it repeats the trace's marks. `None` for a value that can't hold a Kit table or function (a
    /// comparison's result, an engine value's field).
    pub trace: Option<TraceId>,
}

/// A trace's index in the machine's effects.
pub type TraceId = usize;

/// An internal value.
#[derive(Debug, Clone, PartialEq)]
pub enum Val {
    /// `nil`.
    Nil,
    /// A boolean.
    Bool(bool),
    /// A number.
    Num(f64),
    /// A string.
    Str(Arc<str>),
    /// A `Color3`.
    Color3(Color3),
    /// A `Vector3`.
    Vector3(Vector3),
    /// An `Enum.<Type>.<Item>`.
    Enum(EnumItem),
    /// An `Enum.<Type>`.
    EnumType(Arc<str>),
    /// A table.
    Table(TableId),
    /// A Luau function.
    Func(FuncId),
    /// A global of the engine or Luau's libraries, by its dotted path (`math.max`, `game`, `Color3.fromRGB`).
    Global(Arc<str>),
    /// A value only known when Kit runs.
    Unknown(Box<Unknown>),
}

impl Val {
    /// The value's type in words, for errors.
    pub fn type_name(&self) -> &'static str {
        match self {
            Self::Nil => "nil",
            Self::Bool(_) => "boolean",
            Self::Num(_) => "number",
            Self::Str(_) => "string",
            Self::Color3(_) => "Color3",
            Self::Vector3(_) => "Vector3",
            Self::Enum(_) => "EnumItem",
            Self::EnumType(_) => "Enum",
            Self::Table(_) => "table",
            Self::Func(_) => "function",
            Self::Global(_) => "engine value",
            Self::Unknown(_) => "value known only when Kit runs",
        }
    }

    /// Whether Luau counts it true (everything but `nil` and `false`); `None` when unknown.
    pub fn truthy(&self) -> Option<bool> {
        match self {
            Self::Nil | Self::Bool(false) => Some(false),
            Self::Unknown(_) => None,
            _ => Some(true),
        }
    }
}

/// A value and the spans that decide it.
#[derive(Debug, Clone)]
pub struct Slot {
    /// The value.
    pub val: Val,
    /// Its sources.
    pub sources: Sources,
}

/// A table: its entries, and the taint left by a loop, branch or call that may have changed any of its keys.
#[derive(Debug, Default)]
pub struct Table {
    /// The entries by key.
    pub entries: BTreeMap<Key, Slot>,
    /// Set when any key may have changed; reads of keys not in `fresh` are unknown.
    pub taint: Option<Unknown>,
    /// Keys assigned statically since the taint.
    pub fresh: BTreeSet<Key>,
    /// Frozen by a `table.freeze` the evaluator ran: no later write changes its entries (a taint it took before stays).
    pub frozen: bool,
}

/// A function: its body, the scope it closes over and its file.
#[derive(Debug)]
pub struct Func {
    /// The parameters and body.
    pub body: Arc<crate::ast::FuncBody>,
    /// The scope at its definition.
    pub env: crate::env::Env,
    /// The file it is in.
    pub file: FileId,
}

/// Every table, function and local binding the evaluator made.
#[derive(Debug, Default)]
pub struct Heap {
    /// Tables by id.
    pub tables: Vec<Table>,
    /// Functions by id.
    pub funcs: Vec<Func>,
    /// Local bindings' slots by id.
    pub binds: Vec<Slot>,
}

impl Heap {
    /// A new empty table.
    pub fn new_table(&mut self) -> TableId {
        self.tables.push(Table::default());
        self.tables.len() - 1
    }

    /// Reads `table[key]`: the slot, `None` when absent, or the taint when the key may have changed.
    pub fn get(&self, table: TableId, key: &Key) -> Result<Option<&Slot>, Unknown> {
        let Some(t) = self.tables.get(table) else {
            return Ok(None);
        };
        match &t.taint {
            Some(taint) if !t.fresh.contains(key) => Err(taint.clone()),
            _ => Ok(t.entries.get(key)),
        }
    }

    /// Sets `table[key]` (a `nil` value removes it), as a static assignment does.
    pub fn set(&mut self, table: TableId, key: Key, slot: Slot) {
        if let Some(t) = self.tables.get_mut(table) {
            if t.taint.is_some() {
                t.fresh.insert(key.clone());
            }
            if slot.val == Val::Nil {
                t.entries.remove(&key);
            } else {
                t.entries.insert(key, slot);
            }
        }
    }

    /// Freezes `table`, as `table.freeze` does.
    pub fn freeze(&mut self, table: TableId) {
        if let Some(t) = self.tables.get_mut(table) {
            t.frozen = true;
        }
    }

    /// The table `table`, unless it is frozen.
    fn writable(&mut self, table: TableId) -> Option<&mut Table> {
        self.tables.get_mut(table).filter(|t| !t.frozen)
    }

    /// Marks one key of `table` as changed by `taint`, keeping its spans and adding the taint's; nothing when it is
    /// frozen.
    pub fn taint_key(&mut self, table: TableId, key: Key, taint: &Unknown) {
        if let Some(t) = self.writable(table) {
            t.fresh.remove(&key);
            let mut sources = t.entries.get(&key).map(|s| s.sources.clone()).unwrap_or_default();
            sources.add(&Sources::one(taint.at));
            let val = Val::Unknown(Box::new(taint.clone()));
            t.entries.insert(key.clone(), Slot { val, sources });
            if t.taint.is_some() {
                t.fresh.insert(key);
            }
        }
    }

    /// Marks every key of `table` as changed by `taint`; nothing when it is frozen.
    pub fn taint_table(&mut self, table: TableId, taint: &Unknown) {
        if let Some(t) = self.writable(table) {
            t.taint = Some(taint.clone());
            t.fresh.clear();
        }
    }
}
