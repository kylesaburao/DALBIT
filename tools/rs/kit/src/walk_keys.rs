//! Writes keyed by a generic `for`'s key variable (`for name, v in SIGNATURE do F[name] = v[1] end`): when every key
//! of the walked table is known as the write is traced, the write marks only `F`'s fields of those keys, so `F`'s
//! other entries stay static. A value such a write stores (a name or field read, through `and`, `or`, parentheses or
//! an if-expression, beside literals, comparisons and `not`) doesn't escape: it stays reachable only through the fields marked, so the trace records the
//! tables it may be, and a later call or write through one of those fields marks them ([`Machine::store_narrowed`]).
//! When each pass of the trace ends ([`Machine::settle`]), a walked table that a later write in the trace gave
//! another key, or marked throughout, makes the narrowed write mark its whole target after all.

use std::collections::BTreeSet;

use crate::ast::{BinOp, Expr, ExprKind, UnOp};
use crate::heap::{TableId, Val};
use crate::machine::Machine;
use crate::taint::{Narrowed, Trace};
use crate::value::Key;
use crate::walk_res::{Ctx, Res};

impl Machine<'_> {
    /// The keys of table `t`, when no taint hides any of them.
    fn known_keys(&self, t: TableId) -> Option<BTreeSet<Key>> {
        let table = self.heap.tables.get(t)?;
        table.taint.is_none().then(|| table.entries.keys().cloned().collect())
    }

    /// A traced write `target[k]` with `k` one of `walked`'s keys: marks those fields of `target`, or all of it when
    /// `walked`'s keys aren't all known.
    pub(crate) fn taint_keys_of(&mut self, target: TableId, walked: TableId, trace: &mut Trace) {
        let Some(keys) = self.known_keys(walked) else {
            self.taint_deep(target, trace);
            return;
        };
        for key in &keys {
            self.taint_field(target, key.clone(), trace);
        }
        trace.narrowed.push(Narrowed { target, walked, keys });
    }

    /// Ends a pass of trace `trace`: each narrowed write whose walked table's keys have changed since it was marked
    /// marks its whole target, until no more change (marking one target may change the keys another write walked).
    pub(crate) fn settle(&mut self, trace: &mut Trace) {
        let mut pending = std::mem::take(&mut trace.narrowed);
        loop {
            let (moved, kept): (Vec<Narrowed>, Vec<Narrowed>) = pending
                .into_iter()
                .partition(|n| self.known_keys(n.walked).as_ref() != Some(&n.keys));
            if moved.is_empty() {
                return;
            }
            for n in moved {
                self.taint_deep(n.target, trace);
            }
            pending = kept;
        }
    }

    /// Whether `target` is a narrowed write: `t[k]` with `t` a table and `k` a key variable over a table whose keys
    /// are known.
    fn narrowed_target(&self, target: &Expr, ctx: &Ctx) -> bool {
        let ExprKind::Index(base, key) = &target.kind else {
            return false;
        };
        matches!(self.resolve(base, ctx), Res::Val(Val::Table(_)))
            && self.static_key(key, ctx).is_none()
            && matches!(self.resolve(key, ctx), Res::KeyOf(w) if self.known_keys(w).is_some())
    }

    /// What a stored value expression may be, when it only reads names and fields; `None` for anything else (a call,
    /// a constructor, arithmetic).
    fn stored_values(&self, expr: &Expr, ctx: &Ctx, out: &mut Vec<Res>) -> bool {
        match &expr.kind {
            // a literal, a comparison or `not`: a boolean, number or string, never a table
            ExprKind::Nil
            | ExprKind::Bool(_)
            | ExprKind::Number(_)
            | ExprKind::Str(_)
            | ExprKind::Binary(BinOp::Compare, ..)
            | ExprKind::Unary(UnOp::Not, _) => true,
            ExprKind::Name(_) | ExprKind::Index(..) => {
                out.push(self.resolve(expr, ctx));
                true
            }
            ExprKind::Paren(inner) => self.stored_values(inner, ctx, out),
            ExprKind::Binary(BinOp::And | BinOp::Or, a, b) => {
                self.stored_values(a, ctx, out) && self.stored_values(b, ctx, out)
            }
            ExprKind::IfElse(arms, otherwise) => {
                arms.iter().all(|(_, value)| self.stored_values(value, ctx, out))
                    && self.stored_values(otherwise, ctx, out)
            }
            _ => false,
        }
    }

    /// Traces an assignment's values when every target is a narrowed write and every value only reads names and
    /// fields: they are read, not escaped, and the tables they may be are recorded with the trace (a function among
    /// them is traced as called, and an unknown one repeats its trace). Returns false, tracing nothing, otherwise.
    pub(crate) fn store_narrowed(
        &mut self,
        targets: &[Expr],
        exprs: &[Expr],
        ctx: &mut Ctx,
        trace: &mut Trace,
    ) -> bool {
        let mut values = Vec::new();
        let storable = targets.len() == exprs.len()
            && targets.iter().all(|t| self.narrowed_target(t, ctx))
            && exprs.iter().all(|e| self.stored_values(e, ctx, &mut values));
        if !storable {
            return false;
        }
        for e in exprs {
            self.walk_expr(e, false, ctx, trace);
        }
        let mut tables = Vec::new();
        for res in values {
            match res {
                Res::Val(Val::Table(t)) | Res::Dynamic(t) => tables.push(t),
                other @ Res::Val(Val::Func(_) | Val::Unknown(_)) => self.escape(other, trace),
                Res::Val(_) | Res::KeyOf(_) | Res::Local => {}
            }
        }
        self.may_be(tables, trace);
        true
    }
}
