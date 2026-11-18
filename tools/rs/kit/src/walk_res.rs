//! What the tracer can tell an expression names without running it ([`Res`]), and the names local to traced code
//! ([`Ctx`]): a traced local bound to a known table (`local d = Kit.Detail`) stands for it, so reading through it
//! marks nothing and writing through it marks that table; a loop variable over a table (`for _, f in
//! Kit.Lifts.Floors`) stands for one of its entries, so writing through it marks what the table holds. A
//! generic `for`'s first variable over a table whose keys are all known stands for one of those keys, so a write
//! keyed by it (`for name, v in SIGNATURE do F[name] = v end`) marks only those fields.

use std::sync::Arc;

use crate::ast::{Expr, ExprKind, Field, FieldKind};
use crate::env::{Env, lookup};
use crate::heap::{Slot, Sources, TableId, Val};
use crate::machine::{Machine, to_key};
use crate::taint::Trace;
use crate::value::Key;
use crate::values::{Values, spreads};

/// The Luau iterators whose one argument is the table a generic `for` walks.
const ITERATORS: [&str; 2] = ["pairs", "ipairs"];
/// The Luau iterator a generic `for` names first, before the table (`for k, v in next, t`).
const NEXT: &str = "next";

/// What an expression names, as far as the tracer can tell without running it.
#[derive(Debug, Clone)]
pub(crate) enum Res {
    /// A value outside the traced code (or a traced local bound to one).
    Val(Val),
    /// Some entry of this table, or an entry of one, by a key only known when Kit runs (a loop variable over it):
    /// never the table itself.
    Dynamic(TableId),
    /// Some key of this table, whose keys were all known when the loop walking it began (its first loop variable): a
    /// string or an integral number, so nothing is reachable through it.
    KeyOf(TableId),
    /// A value made by the traced code itself (a constructor, a call's result): only reachable through what the trace
    /// already marked.
    Local,
}

/// What a generic `for`'s loop variables stand for ([`Machine::iterated`]).
#[derive(Debug, Clone)]
pub(crate) struct Walked {
    /// The second and later variables: an entry.
    pub(crate) entry: Res,
    /// The first variable: a key.
    pub(crate) key: Res,
}

/// Where the trace is reading: the scope outside, the names local to the traced code with what each stands for, and
/// the varargs `...` names there when the evaluator is running the function the traced code is in.
pub(crate) struct Ctx {
    pub(crate) env: Env,
    pub(crate) locals: Vec<(String, Res)>,
    pub(crate) varargs: Option<Values>,
}

impl Ctx {
    /// A context reading `env` with these traced locals, in a function whose varargs are unknown to the trace (they
    /// escaped where it was called).
    pub(crate) fn new(env: Env, locals: Vec<(String, Res)>) -> Self {
        Self {
            env,
            locals,
            varargs: None,
        }
    }

    /// The innermost traced local named `name`.
    pub(crate) fn local(&self, name: &str) -> Option<&Res> {
        self.locals.iter().rev().find(|(n, _)| n == name).map(|(_, r)| r)
    }

    /// Whether `name` is a traced local.
    pub(crate) fn is_local(&self, name: &str) -> bool {
        self.local(name).is_some()
    }

    /// Binds traced locals `names`, each made by the traced code.
    pub(crate) fn bind_made(&mut self, names: &[String]) {
        self.locals.extend(names.iter().map(|n| (n.clone(), Res::Local)));
    }
}

impl Machine<'_> {
    /// What `expr` names without running anything.
    pub(crate) fn resolve(&self, expr: &Expr, ctx: &Ctx) -> Res {
        match &expr.kind {
            ExprKind::Name(name) => match ctx.local(name) {
                Some(res) => res.clone(),
                None => match lookup(&ctx.env, name) {
                    Some(id) => Res::Val(self.heap.binds[id].val.clone()),
                    None => Res::Val(Val::Global(Arc::from(name.as_str()))),
                },
            },
            ExprKind::Index(base, key) => match self.resolve(base, ctx) {
                Res::Val(Val::Table(t)) => match self.static_key(key, ctx).map(|k| self.heap.get(t, &k)) {
                    Some(Ok(Some(slot))) => Res::Val(slot.val.clone()),
                    Some(Ok(None)) => Res::Val(Val::Nil),
                    Some(Err(u)) => Res::Val(Val::Unknown(Box::new(u))),
                    None => Res::Dynamic(t),
                },
                Res::Val(Val::Global(path)) => match self.static_key(key, ctx) {
                    Some(Key::Name(n)) => Res::Val(Val::Global(Arc::from(format!("{path}.{n}")))),
                    _ => Res::Local,
                },
                Res::Dynamic(t) => Res::Dynamic(t),
                Res::Val(Val::Unknown(u)) => Res::Val(Val::Unknown(u)),
                Res::Val(_) | Res::KeyOf(_) | Res::Local => Res::Local,
            },
            ExprKind::Paren(inner) => self.resolve(inner, ctx),
            ExprKind::Vararg => match &ctx.varargs {
                Some(values) => Res::Val(values.first().val),
                None => Res::Local,
            },
            _ => Res::Local,
        }
    }

    /// A key the tracer knows: a literal, or a name or field resolving to a string or integral number.
    pub(crate) fn static_key(&self, key: &Expr, ctx: &Ctx) -> Option<Key> {
        match &key.kind {
            ExprKind::Str(s) => Some(Key::Name(s.clone())),
            ExprKind::Number(n) => to_key(&Val::Num(*n)),
            _ => match self.resolve(key, ctx) {
                Res::Val(v) => to_key(&v),
                _ => None,
            },
        }
    }

    /// What a traced local assigned `expr` stands for, when the tracer can follow it (a table, an entry of one, a
    /// function or an unknown value); `None` when the value is made by the traced code from parts that must escape,
    /// and for a loop's key variable, which stands for the walked table's keys only under its own name (a local or
    /// parameter given it may be assigned elsewhere, or bound again by a second call the trace doesn't follow).
    pub(crate) fn alias(&self, expr: &Expr, ctx: &Ctx) -> Option<Res> {
        match self.resolve(expr, ctx) {
            Res::Local | Res::KeyOf(_) => None,
            res => Some(res),
        }
    }

    /// The table a generic `for`'s expressions walk (`t`, `pairs(t)`, `ipairs(t)`, `next, t`), as its loop variables
    /// stand for: any entry of it, and for the first variable one of its keys when they are all known now.
    pub(crate) fn iterated(&mut self, exprs: &[Expr], ctx: &Ctx) -> Option<Walked> {
        let target = match exprs {
            [single] => match &single.kind {
                ExprKind::Call(callee, args) if args.len() == 1 && self.is_global_fn(callee, ctx, &ITERATORS) => {
                    &args[0]
                }
                _ => single,
            },
            [first, table] if self.is_global_fn(first, ctx, &[NEXT]) => table,
            _ => return None,
        };
        if let ExprKind::Table(fields) = &target.kind {
            return self.listed(fields, ctx).map(|t| self.walked(t));
        }
        match self.resolve(target, ctx) {
            Res::Val(Val::Table(t)) => Some(self.walked(t)),
            Res::Dynamic(t) => Some(Walked {
                entry: Res::Dynamic(t),
                key: Res::Dynamic(t),
            }),
            Res::Val(Val::Unknown(u)) => {
                let entry = Res::Val(Val::Unknown(u));
                Some(Walked {
                    key: entry.clone(),
                    entry,
                })
            }
            _ => None,
        }
    }

    /// The loop variables over table `t`: any entry, and one of its keys when no taint has hidden any of them.
    fn walked(&self, t: TableId) -> Walked {
        let keys_known = self.heap.tables.get(t).is_some_and(|table| table.taint.is_none());
        Walked {
            entry: Res::Dynamic(t),
            key: if keys_known { Res::KeyOf(t) } else { Res::Dynamic(t) },
        }
    }

    /// A constructor a `for` walks (`for _, h in { Kit.Moon.Upper, Kit.Moon.Lower }`) whose items all resolve to
    /// values: a table of them, so its loop variables stand for any of them.
    fn listed(&mut self, fields: &[Field], ctx: &Ctx) -> Option<TableId> {
        let mut items = Vec::with_capacity(fields.len());
        for field in fields {
            let FieldKind::Item(e) = &field.kind else { return None };
            if spreads(e) {
                return None;
            }
            match self.resolve(e, ctx) {
                Res::Val(v) => items.push(v),
                Res::Dynamic(_) | Res::KeyOf(_) | Res::Local => return None,
            }
        }
        let t = self.heap.new_table();
        for (i, val) in (1..).zip(items) {
            self.heap.set(
                t,
                Key::Index(i),
                Slot {
                    val,
                    sources: Sources::default(),
                },
            );
        }
        Some(t)
    }

    fn is_global_fn(&self, expr: &Expr, ctx: &Ctx, names: &[&str]) -> bool {
        matches!(self.resolve(expr, ctx), Res::Val(Val::Global(path)) if names.contains(&&*path))
    }

    /// A value escaping into code the evaluator doesn't follow: a table is marked throughout, an entry reaches what
    /// its table holds (`Machine::reach_entries`), a function is traced as called later.
    pub(crate) fn escape(&mut self, res: Res, trace: &mut Trace) {
        match res {
            Res::Val(Val::Table(t)) => self.taint_deep(t, trace),
            Res::Dynamic(t) => self.reach_entries(t, trace),
            Res::Val(Val::Func(f)) => {
                self.walk_func(f, Vec::new(), true, trace);
            }
            Res::Val(Val::Unknown(u)) => self.replay(&u, trace),
            Res::Val(_) | Res::KeyOf(_) | Res::Local => {}
        }
    }
}
