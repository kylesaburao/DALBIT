//! Statements: `local`, `local function`, `function`, assignments, compound assignments, calls, `do` blocks and
//! `return` (with all its values) run in order; a loop or branch is traced ([`crate::walk`]).

use crate::ast::{Expr, ExprKind, Span, Stmt, StmtKind};
use crate::env::{Env, bind, lookup};
use crate::error::KitError;
use crate::heap::{Slot, Sources, TableId, Val};
use crate::machine::{Machine, REASON_BRANCH, REASON_KEY, REASON_LOOP, REASON_WRITE, to_key};
use crate::values::Values;

impl Machine<'_> {
    /// Runs one statement; `Some` when it returns.
    pub(crate) fn exec(&mut self, stmt: &Stmt, env: &mut Env) -> Result<Option<Values>, KitError> {
        let here = Sources::one(self.key(stmt.span));
        match &stmt.kind {
            StmtKind::Local(names, exprs) => {
                let values = self.eval_list(exprs, names.len(), env)?;
                for (name, value) in names.iter().zip(values) {
                    self.heap.binds.push(Slot {
                        val: value.val,
                        sources: here.clone().with(&value.sources),
                    });
                    *env = bind(env, name, self.heap.binds.len() - 1);
                }
            }
            StmtKind::LocalFunction(name, body) => {
                self.heap.binds.push(Slot {
                    val: Val::Nil,
                    sources: here.clone(),
                });
                let id = self.heap.binds.len() - 1;
                *env = bind(env, name, id);
                self.heap.binds[id].val = self.function(body, env);
            }
            StmtKind::Function(target, body) => {
                let val = self.function(body, env);
                self.assign(stmt, target, Slot { val, sources: here }, env)?;
            }
            StmtKind::Assign(targets, exprs) => {
                let values = self.eval_list(exprs, targets.len(), env)?;
                for (target, value) in targets.iter().zip(values) {
                    let sources = here.clone().with(&value.sources);
                    self.assign(
                        stmt,
                        target,
                        Slot {
                            val: value.val,
                            sources,
                        },
                        env,
                    )?;
                }
            }
            StmtKind::Compound(op, target, value) => {
                let current = self.eval(target, env)?;
                let rhs = self.eval(value, env)?;
                let result = self.binary(*op, current, rhs, stmt.span);
                let sources = here.with(&result.sources);
                self.assign(
                    stmt,
                    target,
                    Slot {
                        val: result.val,
                        sources,
                    },
                    env,
                )?;
            }
            StmtKind::Call(call) => {
                self.call(call, env, false)?;
            }
            StmtKind::Do(body) => return self.exec_block(body, &mut env.clone()),
            StmtKind::While(..) | StmtKind::Repeat(..) | StmtKind::NumericFor(..) | StmtKind::GenericFor(..) => {
                self.trace_stmt(stmt, env, REASON_LOOP);
            }
            StmtKind::If(..) => {
                self.trace_stmt(stmt, env, REASON_BRANCH);
            }
            StmtKind::Return(exprs) => {
                let mut values = self.eval_exprs(exprs, env)?;
                for slot in &mut values.items {
                    slot.sources.add(&here);
                }
                return Ok(Some(values));
            }
            StmtKind::Jump => return Err(self.eval_error(stmt.span, "`break` or `continue` outside a loop".to_owned())),
            StmtKind::TypeDecl => {}
        }
        Ok(None)
    }

    /// Assigns `slot` to `target` as statement `stmt` does.
    fn assign(&mut self, stmt: &Stmt, target: &Expr, slot: Slot, env: &Env) -> Result<(), KitError> {
        match &target.kind {
            ExprKind::Name(name) => match lookup(env, name) {
                Some(id) => self.heap.binds[id] = slot,
                None => return Err(self.eval_error(target.span, format!("assigns the global `{name}`"))),
            },
            ExprKind::Index(base, key) => {
                let base = self.eval(base, env)?;
                let key = self.eval(key, env)?;
                match (base.val, to_key(&key.val)) {
                    (Val::Table(t), Some(k)) => self.heap.set(t, k, slot),
                    (Val::Table(t), None) => self.unknown_key(t, &slot.val, stmt.span),
                    (Val::Unknown(_) | Val::Global(_), _) => {
                        self.trace_stmt(stmt, env, REASON_WRITE);
                    }
                    (other, _) => {
                        let reason = format!("indexes a {} to assign", other.type_name());
                        return Err(self.eval_error(target.span, reason));
                    }
                }
            }
            _ => return Err(self.eval_error(target.span, "assigns to an expression that isn't a variable".to_owned())),
        }
        Ok(())
    }

    /// Table `t` assigned `value` under a key known only when Kit runs: every key of `t` is unknown, and may be
    /// `value` or any value `t` held.
    pub(crate) fn unknown_key(&mut self, t: TableId, value: &Val, span: Span) {
        let mut tables = vec![t];
        if let Val::Table(v) = value {
            tables.push(*v);
        }
        let taint = self.may_hold(tables, self.key(span), REASON_KEY);
        self.heap.taint_table(t, &taint);
    }
}
