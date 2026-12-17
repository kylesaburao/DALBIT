//! Calls: `require(script.Parent.<Name>)`, the builtins Kit's static values use, and Luau functions, whose bodies
//! the evaluator runs as it runs the module's top (a function building a table, `(function() ... end)()`, gives its
//! table). Any other call is traced and its value is unknown.

use crate::ast::{Expr, ExprKind, Stmt, StmtKind};
use crate::builtins::{self, TABLE_CLONE, TABLE_FREEZE};
use crate::env::{Env, bind, lookup};
use crate::error::KitError;
use crate::heap::{FuncId, Slot, Sources, Table, Val};
use crate::machine::{Machine, REASON_CALL};
use crate::values::Values;

/// Luau's `require` and the module global `script`, whose `script.Parent.<Name>` names a sibling module.
const REQUIRE: &str = "require";
const SCRIPT: &str = "script";
const PARENT: &str = "Parent";
/// The deepest the evaluator runs nested Luau calls; a deeper call (recursion) is traced.
pub const MAX_CALL_DEPTH: usize = 64;
/// What a trace of the rest of a function says when a loop or branch in it may return.
pub const REASON_RETURN: &str = "a loop or branch that may return decides it";

impl Machine<'_> {
    /// The values of call `expr` (a call or a method call); `escape` when its values are used.
    pub(crate) fn call(&mut self, expr: &Expr, env: &Env, escape: bool) -> Result<Values, KitError> {
        let (f, args) = match &expr.kind {
            ExprKind::Call(callee, args) => {
                if let Some(path) = self.required_sibling(callee, args, env) {
                    return Ok(Values::one(self.require(path, self.key(expr.span))?));
                }
                (self.eval(callee, env)?, self.eval_exprs(args, env)?)
            }
            ExprKind::Method(receiver, method, args) => {
                let receiver = self.eval(receiver, env)?;
                let name = Slot {
                    val: Val::Str(method.as_str().into()),
                    sources: Sources::default(),
                };
                let f = self.index(receiver.clone(), name, expr.span);
                let mut all = self.eval_exprs(args, env)?;
                all.items.insert(0, receiver);
                (f, all)
            }
            _ => return Ok(Values::one(self.unknown(expr.span, "not a call"))),
        };
        match &f.val {
            Val::Global(path) if args.more.is_none() => {
                let vals: Vec<Val> = args.items.iter().map(|a| a.val.clone()).collect();
                if let Some(val) = self.builtin(path, &vals) {
                    let mut sources = f.sources.clone();
                    for a in &args.items {
                        sources.add(&a.sources);
                    }
                    return Ok(Values::one(Slot { val, sources }));
                }
            }
            Val::Func(id) if self.depth < MAX_CALL_DEPTH => {
                let mut result = self.call_function(*id, &args, &f.sources)?;
                for slot in &mut result.items {
                    slot.sources.add(&f.sources);
                }
                return Ok(result);
            }
            _ => {}
        }
        let trace = self.trace_expr(expr, env, escape, REASON_CALL, expr.span);
        let reason = "a call kit doesn't evaluate is known only when Kit runs";
        Ok(Values::traced(self.traced(expr.span, reason, trace)))
    }

    /// Runs Luau function `f` with `args` bound to its parameters (missing ones `nil`), the rest its varargs, and
    /// returns its values.
    fn call_function(&mut self, f: FuncId, args: &Values, declaration: &Sources) -> Result<Values, KitError> {
        let func = &self.heap.funcs[f];
        let (body, mut env, file) = (func.body.clone(), func.env.clone(), func.file);
        for (i, param) in body.params.iter().enumerate() {
            let mut value = args.get(i);
            value.sources.add(declaration);
            self.heap.binds.push(value);
            env = bind(&env, param, self.heap.binds.len() - 1);
        }
        let varargs = if body.vararg {
            args.from(body.params.len())
        } else {
            Values::default()
        };
        let saved = self.file;
        self.file = file;
        self.depth += 1;
        self.frames.push(varargs);
        let result = self.exec_block(&body.body, &mut env);
        self.frames.pop();
        self.depth -= 1;
        self.file = saved;
        Ok(result?.unwrap_or_default())
    }

    /// Runs `stmts` in `env`; `Some` when they return. A statement that may return (a loop or branch holding a
    /// `return`, or a `do` block holding one) is traced with every statement after it, whether those run depending on
    /// it, and the block's value is unknown.
    pub(crate) fn exec_block(&mut self, stmts: &[Stmt], env: &mut Env) -> Result<Option<Values>, KitError> {
        for (i, stmt) in stmts.iter().enumerate() {
            if maybe_returns(stmt) {
                let trace = self.trace_rest(&stmts[i..], env, REASON_RETURN);
                return Ok(Some(Values::traced(self.traced(stmt.span, REASON_RETURN, trace))));
            }
            if let Some(slot) = self.exec(stmt, env)? {
                return Ok(Some(slot));
            }
        }
        Ok(None)
    }

    /// A builtin call's value: `table.clone` (a shallow copy, its entries shared as Luau's are, not frozen),
    /// `table.freeze` (the table, frozen) or `builtins::call`.
    fn builtin(&mut self, path: &str, args: &[Val]) -> Option<Val> {
        if path == TABLE_FREEZE
            && let [Val::Table(t)] = args
        {
            self.heap.freeze(*t);
        }
        if path != TABLE_CLONE {
            return builtins::call(path, args);
        }
        let [Val::Table(t)] = args else { return None };
        let source = &self.heap.tables[*t];
        let copy = Table {
            entries: source.entries.clone(),
            taint: source.taint.clone(),
            fresh: source.fresh.clone(),
            frozen: false,
        };
        self.heap.tables.push(copy);
        Some(Val::Table(self.heap.tables.len() - 1))
    }

    /// The sibling module of `require(script.Parent.<Name>)`, when the call is that form and `<Name>` is one Kit reads.
    pub(crate) fn required_sibling(&self, callee: &Expr, args: &[Expr], env: &Env) -> Option<&'static str> {
        let is_global = |e: &Expr, n: &str| matches!(&e.kind, ExprKind::Name(m) if m == n) && lookup(env, n).is_none();
        if !is_global(callee, REQUIRE) {
            return None;
        }
        let [arg] = args else { return None };
        let ExprKind::Index(parent, name) = &arg.kind else {
            return None;
        };
        let ExprKind::Index(script, parent_key) = &parent.kind else {
            return None;
        };
        let (ExprKind::Str(parent_key), ExprKind::Str(name)) = (&parent_key.kind, &name.kind) else {
            return None;
        };
        (is_global(script, SCRIPT) && parent_key == PARENT)
            .then(|| self.sibling(name))
            .flatten()
    }
}

/// Whether `stmt` may return without surely returning: a loop or branch holding a `return`, or a `do` block holding
/// such a statement.
fn maybe_returns(stmt: &Stmt) -> bool {
    match &stmt.kind {
        StmtKind::While(..)
        | StmtKind::Repeat(..)
        | StmtKind::If(..)
        | StmtKind::NumericFor(..)
        | StmtKind::GenericFor(..) => returns(std::slice::from_ref(stmt)),
        StmtKind::Do(body) => body.iter().any(maybe_returns),
        _ => false,
    }
}

/// Whether `stmts` hold a `return` outside any function literal in them.
fn returns(stmts: &[Stmt]) -> bool {
    stmts.iter().any(|s| match &s.kind {
        StmtKind::Return(_) => true,
        StmtKind::Do(body) | StmtKind::While(_, body) | StmtKind::Repeat(body, _) => returns(body),
        StmtKind::NumericFor(_, _, body) | StmtKind::GenericFor(_, _, body) => returns(body),
        StmtKind::If(arms, otherwise) => arms.iter().any(|(_, body)| returns(body)) || returns(otherwise),
        _ => false,
    })
}
