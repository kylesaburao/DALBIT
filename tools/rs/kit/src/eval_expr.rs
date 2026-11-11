//! The static evaluator's expressions: literals, tables, names, indexes, arithmetic, `and`/`or`/`not`, `#`, string
//! `..`, if-expressions, the pure builtins (`builtins::call`) and `require(script.Parent.<Name>)`. Anything else is
//! unknown, and a call the evaluator doesn't compute is traced for what it may change.

use std::sync::Arc;

use crate::ast::{BinOp, Expr, ExprKind, Field, FieldKind, FuncBody, Span, UnOp};
use crate::builtins::GLOBALS;
use crate::env::{Env, lookup};
use crate::error::KitError;
use crate::heap::{Func, Slot, Sources, TraceId, Unknown, Val};
use crate::machine::{Machine, REASON_CALL, to_key};
use crate::value::Key;
use crate::values::spreads;

/// A slot with no sources.
pub(crate) fn bare(val: Val) -> Slot {
    Slot {
        val,
        sources: Sources::default(),
    }
}

impl Machine<'_> {
    /// A new function value closing over `env`.
    pub(crate) fn function(&mut self, body: &Arc<FuncBody>, env: &Env) -> Val {
        self.heap.funcs.push(Func {
            body: body.clone(),
            env: env.clone(),
            file: self.file,
        });
        Val::Func(self.heap.funcs.len() - 1)
    }

    /// An unknown value made at `span` for `reason`, by no trace (it can hold no Kit table or function).
    pub(crate) fn unknown(&self, span: Span, reason: &str) -> Slot {
        self.traced(span, reason, None)
    }

    /// An unknown value made at `span`, by `trace` when one traced it.
    pub(crate) fn traced(&self, span: Span, reason: &str, trace: Option<TraceId>) -> Slot {
        let at = self.key(span);
        Slot {
            val: Val::Unknown(Box::new(Unknown {
                at,
                reason: Arc::from(reason),
                trace,
            })),
            sources: Sources::one(at),
        }
    }

    /// The value of `expr` (its first value, for a call).
    pub(crate) fn eval(&mut self, expr: &Expr, env: &Env) -> Result<Slot, KitError> {
        let slot = match &expr.kind {
            ExprKind::Nil => bare(Val::Nil),
            ExprKind::Bool(b) => bare(Val::Bool(*b)),
            ExprKind::Number(n) => bare(Val::Num(*n)),
            ExprKind::Str(s) => bare(Val::Str(Arc::from(s.as_str()))),
            ExprKind::Interp => {
                let trace = self.trace_expr(expr, env, true, REASON_CALL, expr.span);
                self.traced(expr.span, "an interpolated string is known only when Kit runs", trace)
            }
            ExprKind::Vararg => self.varargs().first(),
            ExprKind::Function(body) => bare(self.function(body, env)),
            ExprKind::Table(fields) => self.table(fields, env)?,
            ExprKind::Name(name) => self.name(name, expr.span, env),
            ExprKind::Index(base, key) => {
                let base = self.eval(base, env)?;
                let key = self.eval(key, env)?;
                self.index(base, key, expr.span)
            }
            ExprKind::Call(..) | ExprKind::Method(..) => self.call(expr, env, true)?.first(),
            ExprKind::Binary(BinOp::And | BinOp::Or, ..) | ExprKind::IfElse(..) => self.choice(expr, env)?,
            ExprKind::Binary(op, a, b) => {
                let a = self.eval(a, env)?;
                let b = self.eval(b, env)?;
                self.binary(*op, a, b, expr.span)
            }
            ExprKind::Unary(op, operand) => {
                let v = self.eval(operand, env)?;
                self.unary(*op, v, expr.span)
            }
            ExprKind::Paren(inner) => self.eval(inner, env)?,
        };
        Ok(slot)
    }

    fn name(&mut self, name: &str, span: Span, env: &Env) -> Slot {
        match lookup(env, name) {
            Some(id) => self.heap.binds[id].clone(),
            None if GLOBALS.contains(&name) => bare(Val::Global(Arc::from(name))),
            None => self.unknown(span, &format!("the global `{name}` is known only when Kit runs")),
        }
    }

    fn table(&mut self, fields: &[Field], env: &Env) -> Result<Slot, KitError> {
        let t = self.heap.new_table();
        let mut next = 1;
        for (i, field) in fields.iter().enumerate() {
            let here = Sources::one(self.key(field.span));
            let (key, value) = match &field.kind {
                FieldKind::Item(e) if i + 1 == fields.len() && spreads(e) => {
                    self.list_tail(t, next, e, field.span, env)?;
                    continue;
                }
                FieldKind::Item(e) => {
                    next += 1;
                    (Some(Key::Index(next - 1)), self.eval(e, env)?)
                }
                FieldKind::Named(name, e) => (Some(Key::Name(name.clone())), self.eval(e, env)?),
                FieldKind::Keyed(k, e) => {
                    let k = self.eval(k, env)?;
                    (to_key(&k.val), self.eval(e, env)?)
                }
            };
            match key {
                Some(key) => self.heap.set(
                    t,
                    key,
                    Slot {
                        val: value.val,
                        sources: here.with(&value.sources),
                    },
                ),
                None => self.unknown_key(t, &value.val, field.span),
            }
        }
        Ok(bare(Val::Table(t)))
    }

    /// A constructor's last item when it is a call or `...`: every value it gives, from index `next`; when more follow
    /// that only Kit's run knows, the table's keys are unknown, as that call's.
    fn list_tail(&mut self, t: usize, next: i64, e: &Expr, span: Span, env: &Env) -> Result<(), KitError> {
        let values = self.eval_multi(e, env)?;
        let here = Sources::one(self.key(span));
        for (index, value) in (next..).zip(values.items) {
            let slot = Slot {
                val: value.val,
                sources: here.clone().with(&value.sources),
            };
            self.heap.set(t, Key::Index(index), slot);
        }
        if let Some(u) = values.more {
            let reason = Arc::from("its list ends in a call's values, known only when Kit runs");
            self.heap.taint_table(
                t,
                &Unknown {
                    at: self.key(span),
                    reason,
                    ..u
                },
            );
        }
        Ok(())
    }

    /// `a and b`, `a or b` and if-expressions: the branch the static truth values pick, else unknown (the branches
    /// may escape, so they are traced).
    fn choice(&mut self, expr: &Expr, env: &Env) -> Result<Slot, KitError> {
        let picked = match &expr.kind {
            ExprKind::Binary(op, a, b) => {
                let left = self.eval(a, env)?;
                match (left.val.truthy(), op) {
                    (Some(true), BinOp::Or) | (Some(false), BinOp::And) => Some(left),
                    (Some(_), _) => Some(self.eval(b, env)?.with_sources(&left.sources)),
                    (None, _) => None,
                }
            }
            ExprKind::IfElse(arms, otherwise) => self.if_else(arms, otherwise, env)?,
            _ => None,
        };
        if let Some(slot) = picked {
            return Ok(slot);
        }
        let trace = self.trace_expr(expr, env, true, REASON_CALL, expr.span);
        Ok(self.traced(expr.span, "a choice whose condition is known only when Kit runs", trace))
    }

    fn if_else(&mut self, arms: &[(Expr, Expr)], otherwise: &Expr, env: &Env) -> Result<Option<Slot>, KitError> {
        let mut sources = Sources::default();
        for (cond, value) in arms {
            let c = self.eval(cond, env)?;
            sources.add(&c.sources);
            match c.val.truthy() {
                Some(true) => return Ok(Some(self.eval(value, env)?.with_sources(&sources))),
                Some(false) => {}
                None => return Ok(None),
            }
        }
        Ok(Some(self.eval(otherwise, env)?.with_sources(&sources)))
    }

    /// `a op b` for arithmetic on numbers and `..` on strings; any other operands are unknown.
    pub(crate) fn binary(&mut self, op: BinOp, a: Slot, b: Slot, span: Span) -> Slot {
        let sources = a.sources.clone().with(&b.sources);
        let val = match (&a.val, &b.val) {
            (Val::Num(x), Val::Num(y)) => arith(op, *x, *y).map(Val::Num),
            (Val::Str(x), Val::Str(y)) if op == BinOp::Concat => Some(Val::Str(Arc::from(format!("{x}{y}")))),
            (Val::Unknown(u), _) | (_, Val::Unknown(u)) => Some(Val::Unknown(u.clone())),
            _ => None,
        };
        match val {
            Some(val) => Slot { val, sources },
            None => self.unknown(
                span,
                "an operation outside the static subset (arithmetic on numbers, `..` on strings)",
            ),
        }
    }

    fn unary(&mut self, op: UnOp, v: Slot, span: Span) -> Slot {
        let val = match (op, &v.val) {
            (_, Val::Unknown(u)) => Some(Val::Unknown(u.clone())),
            (UnOp::Neg, Val::Num(n)) => Some(Val::Num(-n)),
            (UnOp::Not, other) => other.truthy().map(|t| Val::Bool(!t)),
            (UnOp::Len, Val::Str(s)) => Some(Val::Num(s.len() as f64)),
            (UnOp::Len, Val::Table(t)) => return self.length(*t, v.sources, span),
            _ => None,
        };
        match val {
            Some(val) => Slot {
                val,
                sources: v.sources,
            },
            None => self.unknown(span, "a unary operation outside the static subset"),
        }
    }

    /// `#t` for a table whose integer keys are exactly 1 to n; it depends on every entry.
    fn length(&mut self, t: usize, mut sources: Sources, span: Span) -> Slot {
        let table = &self.heap.tables[t];
        if let Some(taint) = &table.taint {
            return Slot {
                val: Val::Unknown(Box::new(taint.clone())),
                sources: sources.with(&Sources::one(taint.at)),
            };
        }
        let border = (1..)
            .take_while(|i| table.entries.contains_key(&Key::Index(*i)))
            .count();
        let indexes = table.entries.keys().filter(|k| matches!(k, Key::Index(_))).count();
        if indexes != border {
            return self.unknown(span, "the length of a list with holes");
        }
        for slot in table.entries.values() {
            sources.add(&slot.sources);
        }
        Slot {
            val: Val::Num(border as f64),
            sources,
        }
    }
}

/// The exponents Luau's `^` computes without `pow` (its VM's `luai_numpow`): `x * x`, `sqrt(x)` and `x * x * x`,
/// which can differ from `pow` in the last bit (checked against the `luau` CLI).
const POW_SQUARE: f64 = 2.0;
const POW_ROOT: f64 = 0.5;
const POW_CUBE: f64 = 3.0;

/// `x ^ y` as Luau computes it.
fn luau_pow(x: f64, y: f64) -> f64 {
    if y == POW_SQUARE {
        x * x
    } else if y == POW_ROOT {
        x.sqrt()
    } else if y == POW_CUBE {
        x * x * x
    } else {
        x.powf(y)
    }
}

/// Luau's arithmetic on numbers: IEEE operations, `//` as floor of the quotient, `%` as `a - floor(a / b) * b`.
fn arith(op: BinOp, x: f64, y: f64) -> Option<f64> {
    let v = match op {
        BinOp::Add => x + y,
        BinOp::Sub => x - y,
        BinOp::Mul => x * y,
        BinOp::Div => x / y,
        BinOp::FloorDiv => (x / y).floor(),
        BinOp::Mod => x - (x / y).floor() * y,
        BinOp::Pow => luau_pow(x, y),
        _ => return None,
    };
    Some(v)
}

impl Slot {
    /// This slot with `other`'s sources added.
    fn with_sources(mut self, other: &Sources) -> Self {
        self.sources.add(other);
        self
    }
}
