//! The marks a trace leaves, and their record. Each trace keeps its effects (the tables it marked changed
//! throughout, the tables whose keys it marked, the fields and the locals it marked, and the values a value it made
//! unknown may be), and every unknown
//! value it makes names it. A value known only when Kit runs can only be something its trace reached, so a later call
//! or write through that value repeats the trace's marks (a static assignment in between may have made a key known
//! again). Marks only grow, so a trace re-walked until its [`Marks`] stop growing ends.

use std::collections::BTreeSet;
use std::sync::Arc;

use crate::env::BindId;
use crate::heap::{FuncId, Sources, SpanKey, TableId, TraceId, Unknown, Val};
use crate::machine::Machine;
use crate::value::Key;

/// A value a value known only when Kit runs may be: a call or write through it reaches this.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub(crate) enum Held {
    /// A table, marked throughout by a write through the value.
    Table(TableId),
    /// A Luau function, traced as called by a call through the value.
    Func(FuncId),
    /// A value a trace made unknown, whose marks a call or write through the value repeats.
    Trace(TraceId),
}

/// What one trace marked.
#[derive(Debug, Default, Clone)]
pub struct Effects {
    /// Tables marked changed throughout.
    tables: BTreeSet<TableId>,
    /// Values a value it made unknown may be, though it didn't change them: what a field or local it marked held, and
    /// what a narrowed write stored (`crate::walk_keys`).
    may_be: BTreeSet<Held>,
    /// Fields marked changed.
    keys: BTreeSet<(TableId, Key)>,
    /// Tables whose every key was marked changed, the tables they hold left alone.
    keyed: BTreeSet<TableId>,
    /// Locals marked changed.
    binds: BTreeSet<BindId>,
}

/// How much one trace has marked, counted on the tables that existed when it began (each pass makes new stand-in
/// tables for the constructors a loop walks, `crate::walk_res`, holding only values the pass reaches anyway): equal
/// counts after a pass mean the pass marked nothing new.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub(crate) struct Marks {
    tables: usize,
    may_be: usize,
    keys: usize,
    keyed: usize,
    binds: usize,
}

/// One trace's state: its taint, everything it has marked, and per pass the functions (each as read where the trace
/// is, or as code that may run later) and traces it has already followed.
pub(crate) struct Trace {
    pub(crate) taint: Unknown,
    pub(crate) visited: BTreeSet<(FuncId, bool)>,
    /// Whether the code being read may run later than the statement traced: a function literal's body, or a function
    /// reached through a value rather than called by the traced code ([`Machine::reach_entries`]).
    pub(crate) deferred: bool,
    replayed: BTreeSet<TraceId>,
    /// Tables this pass marked throughout: nothing is assigned during a trace, so their trees are already marked.
    tainted: BTreeSet<TableId>,
    /// Tables any pass marked throughout, with the tables each of them holds.
    marked: BTreeSet<TableId>,
    /// The heap's table count when the trace began: tables from here on are a pass's stand-ins.
    start: TableId,
    /// Whether it made everything unknown ([`Machine::taint_everything`]).
    everything: bool,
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

    /// Starts a pass: each function and trace may be followed again and each table marked again, so the pass reads
    /// what earlier passes recorded (a later statement's stores, a function's parameters on a second reading).
    pub(crate) fn begin_pass(&mut self) {
        self.visited.clear();
        self.replayed.clear();
        self.tainted.clear();
    }

    /// Whether `t` existed when the trace began.
    fn before(&self, t: TableId) -> bool {
        t < self.start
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
            deferred: false,
            replayed: BTreeSet::new(),
            tainted: BTreeSet::new(),
            marked: BTreeSet::new(),
            start: self.heap.tables.len(),
            everything: false,
            narrowed: Vec::new(),
        }
    }

    fn record(&mut self, trace: &Trace, add: impl FnOnce(&mut Effects)) {
        if let Some(effects) = trace.id().and_then(|id| self.effects.get_mut(id)) {
            add(effects);
        }
    }

    /// How much `trace` has marked so far.
    pub(crate) fn marks(&self, trace: &Trace) -> Marks {
        let none = Effects::default();
        let effects = trace.id().and_then(|id| self.effects.get(id)).unwrap_or(&none);
        Marks {
            tables: trace.marked.iter().filter(|t| trace.before(**t)).count(),
            may_be: effects
                .may_be
                .iter()
                .filter(|h| !matches!(h, Held::Table(t) if !trace.before(*t)))
                .count(),
            keys: effects.keys.iter().filter(|(t, _)| trace.before(*t)).count(),
            keyed: effects.keyed.iter().filter(|t| trace.before(**t)).count(),
            binds: effects.binds.len(),
        }
    }

    /// Marks `t` and every table it holds as changed throughout, traces the functions they hold as called, and
    /// repeats the traces of the unknown values they hold and of their own taints: a write through an entry may reach
    /// any of them.
    pub(crate) fn taint_deep(&mut self, t: TableId, trace: &mut Trace) {
        if trace.tainted.contains(&t) {
            return;
        }
        self.record(trace, |e| {
            e.tables.insert(t);
        });
        let mut stack = vec![t];
        let mut held = Vec::new();
        while let Some(t) = stack.pop() {
            if !trace.tainted.insert(t) {
                continue;
            }
            trace.marked.insert(t);
            let Some(table) = self.heap.tables.get(t) else { continue };
            held.extend(table.taint.as_ref().and_then(|u| u.trace).map(Held::Trace));
            for slot in table.entries.values() {
                match held_of(&slot.val) {
                    Some(Held::Table(inner)) => stack.push(inner),
                    other => held.extend(other),
                }
            }
            self.heap.taint_table(t, &trace.taint);
        }
        for h in held {
            self.reach(h, trace);
        }
    }

    /// A call or write through held value `h`: marks a table throughout, traces a function as called, repeats a trace.
    fn reach(&mut self, h: Held, trace: &mut Trace) {
        match h {
            Held::Table(t) => self.taint_deep(t, trace),
            Held::Func(f) => {
                self.walk_func(f, Vec::new(), true, trace);
            }
            Held::Trace(id) => self.replay_trace(id, trace),
        }
    }

    /// Records that a value `trace` made unknown may be `val`, which a field or local it marked held (its own unknown
    /// values need no record: a replay of it repeats it whole).
    fn remember(&mut self, val: &Val, trace: &Trace) {
        if let Some(h) = held_of(val) {
            self.remember_held(h, trace);
        }
    }

    fn remember_held(&mut self, h: Held, trace: &Trace) {
        if !matches!(h, Held::Trace(id) if Some(id) == trace.id()) {
            self.record(trace, |e| {
                e.may_be.insert(h);
            });
        }
    }

    /// What table `t` holds now: its entries' tables, functions and unknown values' traces, and its own taint's trace.
    pub(crate) fn held_by(&self, t: TableId) -> Vec<Held> {
        let Some(table) = self.heap.tables.get(t) else {
            return Vec::new();
        };
        let taint = table.taint.as_ref().and_then(|u| u.trace).map(Held::Trace);
        taint
            .into_iter()
            .chain(table.entries.values().filter_map(|slot| held_of(&slot.val)))
            .collect()
    }

    /// A call, write or escape through some entry of `t` (`crate::walk_res::Res::Dynamic`). Where the code runs at the
    /// statement traced, the entry is one `t` holds now: each is reached (a table marked throughout, a function traced
    /// as called, an unknown value's trace repeated) and recorded, so a replay reaches the same values, and `t`'s own
    /// keys are left alone. In code that may run later ([`Trace::deferred`]) the entry may be one stored after the
    /// statement, so `t` is marked throughout and a replay reaches what it holds then.
    pub(crate) fn reach_entries(&mut self, t: TableId, trace: &mut Trace) {
        if trace.deferred {
            self.taint_deep(t, trace);
            return;
        }
        for h in self.held_by(t) {
            self.remember_held(h, trace);
            self.reach(h, trace);
        }
    }

    /// Marks field `key` of `t` as changed. The value it held (or, read through the table's taint, may hold) isn't
    /// changed by that, but a value read from the field may still be it, so a replay reaches it.
    pub(crate) fn taint_field(&mut self, t: TableId, key: Key, trace: &mut Trace) {
        let old = match self.heap.get(t, &key) {
            Ok(Some(slot)) => Some(slot.val.clone()),
            Ok(None) => None,
            Err(u) => Some(Val::Unknown(Box::new(u))),
        };
        if let Some(old) = old {
            self.remember(&old, trace);
        }
        self.record(trace, |e| {
            e.keys.insert((t, key.clone()));
        });
        self.heap.taint_key(t, key, &trace.taint);
    }

    /// Marks every key of `t` as changed (a write by a key the trace can't tell). The tables it holds aren't changed
    /// by that, but a value read from it may still be one of the values it held, so a replay reaches them.
    pub(crate) fn taint_keys(&mut self, t: TableId, trace: &mut Trace) {
        for h in self.held_by(t) {
            self.remember_held(h, trace);
        }
        self.record(trace, |e| {
            e.keyed.insert(t);
        });
        self.heap.taint_table(t, &trace.taint);
    }

    /// Records that a value this trace made unknown may be any of `held` (a value stored in a field it marked), so a
    /// call or write through that value reaches them. Nothing is marked now.
    pub(crate) fn may_be(&mut self, held: Vec<Held>, trace: &Trace) {
        for h in held {
            self.remember_held(h, trace);
        }
    }

    /// Marks local `id` as changed; as for a field, a replay reaches the value it held.
    pub(crate) fn taint_bind(&mut self, id: BindId, trace: &mut Trace) {
        if let Some(old) = self.heap.binds.get(id).map(|slot| slot.val.clone()) {
            self.remember(&old, trace);
        }
        self.record(trace, |e| {
            e.binds.insert(id);
        });
        if let Some(slot) = self.heap.binds.get_mut(id) {
            slot.sources.add(&Sources::one(trace.taint.at));
            slot.val = Val::Unknown(Box::new(trace.taint.clone()));
        }
    }

    /// A call or write through `u`, a value known only when Kit runs: repeats the marks of the trace that made it.
    pub(crate) fn replay(&mut self, u: &Unknown, trace: &mut Trace) {
        if let Some(id) = u.trace {
            self.replay_trace(id, trace);
        }
    }

    /// Repeats the marks of trace `id`, once per pass.
    fn replay_trace(&mut self, id: TraceId, trace: &mut Trace) {
        if !trace.replayed.insert(id) {
            return;
        }
        // Only this trace's own effects change while it runs, so another trace's are lent out and put back unchanged.
        let own = trace.id() == Some(id);
        let Some(slot) = self.effects.get_mut(id) else {
            return;
        };
        let effects = if own { slot.clone() } else { std::mem::take(slot) };
        for t in &effects.tables {
            self.taint_deep(*t, trace);
        }
        for h in &effects.may_be {
            self.reach(*h, trace);
        }
        for (t, key) in &effects.keys {
            self.taint_field(*t, key.clone(), trace);
        }
        for t in &effects.keyed {
            self.taint_keys(*t, trace);
        }
        for b in &effects.binds {
            self.taint_bind(*b, trace);
        }
        if !own {
            self.effects[id] = effects;
        }
    }

    /// An unknown value that may be any value in `tables` (read by a key kit can't compute, or assigned under one): a
    /// call or write through it marks them throughout. Nothing is marked now.
    pub(crate) fn may_hold(&mut self, tables: Vec<TableId>, at: SpanKey, reason: &str) -> Unknown {
        self.effects.push(Effects {
            may_be: tables.into_iter().map(Held::Table).collect(),
            ..Effects::default()
        });
        Unknown {
            at,
            reason: Arc::from(reason),
            trace: Some(self.effects.len() - 1),
        }
    }

    /// A call or write the tracer can't follow at all (a callable table, an interpolated string's code): every table
    /// and local becomes unknown. The trace is listed once, however many passes reach it.
    pub(crate) fn taint_everything(&mut self, trace: &mut Trace) {
        if !trace.everything {
            trace.everything = true;
            self.global_taints.push(trace.taint.clone());
        }
        for t in 0..self.heap.tables.len() {
            self.heap.taint_table(t, &trace.taint);
        }
        for slot in &mut self.heap.binds {
            slot.sources.add(&Sources::one(trace.taint.at));
            slot.val = Val::Unknown(Box::new(trace.taint.clone()));
        }
    }
}

/// What a call or write through `val` may reach, if anything: a table, a function or a trace's unknown value.
fn held_of(val: &Val) -> Option<Held> {
    match val {
        Val::Table(t) => Some(Held::Table(*t)),
        Val::Func(f) => Some(Held::Func(*f)),
        Val::Unknown(u) => u.trace.map(Held::Trace),
        _ => None,
    }
}
