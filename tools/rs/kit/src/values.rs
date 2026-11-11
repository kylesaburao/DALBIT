//! Multiple values, as Luau passes them: a function's returns, an expression list whose last expression is a call or
//! `...`, and a function's varargs. [`Values`] holds the known ones and, when more may follow that only Kit's run
//! knows (a traced call's), the unknown standing for each of them.

use crate::ast::{Expr, ExprKind};
use crate::env::Env;
use crate::error::KitError;
use crate::eval_expr::bare;
use crate::heap::{Slot, Sources, Unknown, Val};
use crate::machine::Machine;

/// Values in order, then what follows them.
#[derive(Debug, Clone, Default)]
pub(crate) struct Values {
    /// The values known.
    pub(crate) items: Vec<Slot>,
    /// When set, every value after `items` is this unknown (a traced call's further values).
    pub(crate) more: Option<Unknown>,
}

impl Values {
    /// One known value.
    pub(crate) fn one(slot: Slot) -> Self {
        Self {
            items: vec![slot],
            more: None,
        }
    }

    /// A call's values when the call is traced: the unknown first value, and every later value the same unknown.
    pub(crate) fn traced(slot: Slot) -> Self {
        let more = if let Val::Unknown(u) = &slot.val {
            Some((**u).clone())
        } else {
            None
        };
        Self {
            items: vec![slot],
            more,
        }
    }

    /// The value at `index`: a known one, else the unknown standing for the rest, else `nil`.
    pub(crate) fn get(&self, index: usize) -> Slot {
        if let Some(slot) = self.items.get(index) {
            return slot.clone();
        }
        match &self.more {
            Some(u) => Slot {
                val: Val::Unknown(Box::new(u.clone())),
                sources: Sources::one(u.at),
            },
            None => bare(Val::Nil),
        }
    }

    /// The first value.
    pub(crate) fn first(&self) -> Slot {
        self.get(0)
    }

    /// The values from `index` on.
    pub(crate) fn from(&self, index: usize) -> Self {
        Self {
            items: self.items.iter().skip(index).cloned().collect(),
            more: self.more.clone(),
        }
    }
}

/// Whether `expr` may give more than one value where it is last in a list (a call or `...`).
pub(crate) fn spreads(expr: &Expr) -> bool {
    matches!(expr.kind, ExprKind::Call(..) | ExprKind::Method(..) | ExprKind::Vararg)
}

impl Machine<'_> {
    /// Every value of `expr`: all of a call's or `...`'s, one of anything else.
    pub(crate) fn eval_multi(&mut self, expr: &Expr, env: &Env) -> Result<Values, KitError> {
        match expr.kind {
            ExprKind::Call(..) | ExprKind::Method(..) => self.call(expr, env, true),
            ExprKind::Vararg => Ok(self.varargs()),
            _ => Ok(Values::one(self.eval(expr, env)?)),
        }
    }

    /// The values of an expression list: one of each expression, then all of the last's.
    pub(crate) fn eval_exprs(&mut self, exprs: &[Expr], env: &Env) -> Result<Values, KitError> {
        let mut values = Values::default();
        for (i, expr) in exprs.iter().enumerate() {
            if i + 1 == exprs.len() && spreads(expr) {
                let last = self.eval_multi(expr, env)?;
                values.items.extend(last.items);
                values.more = last.more;
            } else {
                values.items.push(self.eval(expr, env)?);
            }
        }
        Ok(values)
    }

    /// The running function's varargs (none at a module's top: `require` passes none).
    pub(crate) fn varargs(&self) -> Values {
        self.frames.last().cloned().unwrap_or_default()
    }

    /// `count` values of `exprs`, as an assignment or `local` takes them: extra values are dropped and missing ones
    /// are `nil`, or unknown where a traced call stands for them.
    pub(crate) fn eval_list(&mut self, exprs: &[Expr], count: usize, env: &Env) -> Result<Vec<Slot>, KitError> {
        let values = self.eval_exprs(exprs, env)?;
        Ok((0..count).map(|i| values.get(i)).collect())
    }
}
