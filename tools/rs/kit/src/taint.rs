//! The marks a trace leaves, and their record. Each trace keeps its effects (the tables it marked changed
//! throughout, the fields and the locals it marked), and every unknown value it makes names it. A value known only
//! when Kit runs can only be something its trace reached, so a later call or write through that value repeats the
//! trace's marks (a static assignment in between may have made a key known again).

use std::collections::BTreeSet;
use std::sync::Arc;

use crate::env::BindId;
use crate::heap::{FuncId, Sources, SpanKey, TableId, TraceId, Unknown, Val};
use crate::machine::Machine;
use crate::value::Key;

/// What one trace marked.
#[derive(Debug, Default, Clone)]
pub struct Effects {
    /// Tables marked changed throughout.
    tables: Vec<TableId>,
    /// Tables a value it made unknown may be, though it didn't change them.
    may_be: Vec<TableId>,
    /// Fields marked changed.
    keys: Vec<(TableId, Key)>,
    /// Locals marked changed.
    binds: Vec<BindId>,
}

/// One trace's state: its taint, and the functions and traces it has already followed.
pub(crate) struct Trace {
    pub(crate) taint: Unknown,
    pub(crate) visited: BTreeSet<FuncId>,
    replayed: BTreeSet<TraceId>,
    /// Tables this trace marked throughout: nothing is assigned during a trace, so their trees are already marked.
    tainted: BTreeSet<TableId>,
    /// Writes keyed by a loop's key variable, marked on the keys their walked table held (`crate::walk_keys`).
    pub(crate) narrowed: Vec<Narrowed>,
}

/// A write `target[k]` with `k` one of `walked`'s keys, marked on `keys`, the keys `walked` held then.
pub(crate) struct Narrowed {
    pub(crate) target: TableId,
    pub(crate) walked: TableId,
    pub(crate) keys: BTreeSet<Key>,
}

impl Trace {
    fn id(&self) -> Option<TraceId> {
        self.taint.trace
    }
}

impl Machine<'_> {
    /// A new trace at `at` for `reason`.
    pub(crate) fn new_trace(&mut self, at: SpanKey, reason: &str) -> Trace {
        self.effects.push(Effects::default());
        let taint = Unknown {
            at,
            reason: Arc::from(reason),
            trace: Some(self.effects.len() - 1),
        };
        Trace {
            taint,
            visited: BTreeSet::new(),
            replayed: BTreeSet::new(),
            tainted: BTreeSet::new(),
            narrowed: Vec::new(),
        }
    }

    fn record(&mut self, trace: &Trace, add: impl FnOnce(&mut Effects)) {
        if let Some(effects) = trace.id().and_then(|id| self.effects.get_mut(id)) {
            add(effects);
        }
    }

    /// Marks `t` and every table it holds as changed throughout, and traces the functions they hold as called.
    pub(crate) fn taint_deep(&mut self, t: TableId, trace: &mut Trace) {
        if trace.tainted.contains(&t) {
            return;
        }
        self.record(trace, |e| e.tables.push(t));
        let mut stack = vec![t];
        let mut funcs = Vec::new();
        while let Some(t) = stack.pop() {
            if !trace.tainted.insert(t) {
                continue;
            }
            let Some(table) = self.heap.tables.get(t) else { continue };
            for slot in table.entries.values() {
                match slot.val {
                    Val::Table(inner) => stack.push(inner),
                    Val::Func(f) => funcs.push(f),
                    _ => {}
                }
            }
            self.heap.taint_table(t, &trace.taint);
        }
        for f in funcs {
            self.walk_func(f, Vec::new(), trace);
        }
    }

    /// Marks field `key` of `t` as changed. The table it held isn't changed by that, but a value read from the field
    /// may still be it, so a replay marks it.
    pub(crate) fn taint_field(&mut self, t: TableId, key: Key, trace: &mut Trace) {
        let old = match self.heap.get(t, &key) {
            Ok(Some(slot)) => table_of(&slot.val),
            _ => None,
        };
        self.record(trace, |e| {
            e.may_be.extend(old);
            e.keys.push((t, key.clone()));
        });
        self.heap.taint_key(t, key, &trace.taint);
    }

    /// Records that a value this trace made unknown may be any of `tables` (a value stored in a field it marked), so a
    /// call or write through that value marks them throughout. Nothing is marked now.
    pub(crate) fn may_be(&mut self, tables: Vec<TableId>, trace: &Trace) {
        self.record(trace, |e| e.may_be.extend(tables));
    }

    /// Marks local `id` as changed; as for a field, a replay marks the table it held.
    pub(crate) fn taint_bind(&mut self, id: BindId, trace: &mut Trace) {
        let old = self.heap.binds.get(id).and_then(|slot| table_of(&slot.val));
        self.record(trace, |e| {
            e.may_be.extend(old);
            e.binds.push(id);
        });
        if let Some(slot) = self.heap.binds.get_mut(id) {
            slot.sources.add(&Sources::one(trace.taint.at));
            slot.val = Val::Unknown(Box::new(trace.taint.clone()));
        }
    }

    /// A call or write through `u`, a value known only when Kit runs: repeats the marks of the trace that made it.
    pub(crate) fn replay(&mut self, u: &Unknown, trace: &mut Trace) {
        let Some(id) = u.trace else { return };
        if !trace.replayed.insert(id) {
            return;
        }
        let Some(effects) = self.effects.get(id).cloned() else {
            return;
        };
        for t in effects.tables.into_iter().chain(effects.may_be) {
            self.taint_deep(t, trace);
        }
        for (t, key) in effects.keys {
            self.taint_field(t, key, trace);
        }
        for b in effects.binds {
            self.taint_bind(b, trace);
        }
    }

    /// An unknown value that may be any value in `tables` (read by a key kit can't compute, or assigned under one): a
    /// call or write through it marks them throughout. Nothing is marked now.
    pub(crate) fn may_hold(&mut self, tables: Vec<TableId>, at: SpanKey, reason: &str) -> Unknown {
        self.effects.push(Effects {
            may_be: tables,
            ..Effects::default()
        });
        Unknown {
            at,
            reason: Arc::from(reason),
            trace: Some(self.effects.len() - 1),
        }
    }

    /// A call or write the tracer can't follow at all (a callable table, an interpolated string's code): every table
    /// and local becomes unknown.
    pub(crate) fn taint_everything(&mut self, trace: &mut Trace) {
        self.global_taints.push(trace.taint.clone());
        for t in 0..self.heap.tables.len() {
            self.heap.taint_table(t, &trace.taint);
        }
        for slot in &mut self.heap.binds {
            slot.sources.add(&Sources::one(trace.taint.at));
            slot.val = Val::Unknown(Box::new(trace.taint.clone()));
        }
    }
}

/// The table a value is, if it is one.
fn table_of(val: &Val) -> Option<TableId> {
    if let Val::Table(t) = val { Some(*t) } else { None }
}
