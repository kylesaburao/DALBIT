//! The tracer: what a statement or call the evaluator doesn't run may change, so no value it may change is
//! reported as static. A trace never runs code; it reads it and marks (`crate::taint`):
//! - a table that escapes (passed to a function that may keep or change it, put in a table that is kept, assigned,
//!   returned) as changed throughout, with every table it holds, and the functions it holds as called;
//! - a field assigned (`t.k = v`) as changed, or every key of the table when the key isn't static (the tables it
//!   holds unchanged); a value stored in a table's field as kept there, reached by a later call or write through the
//!   field (`crate::walk_keys`); a local assigned as changed; a write keyed by a loop's key variable over a table whose
//!   keys are known as changing those fields (`crate::walk_keys`);
//! - a call, write or escape through some entry of a table (a loop variable over it, `t[k]` with `k` unknown) as
//!   reaching what the table holds, its own keys unchanged; in a function literal or a function reached through a
//!   value, which may run after later entries are stored, as marking the table throughout (`Machine::reach_entries`);
//! - a called Luau function's body as traced too, each parameter standing for its argument where the tracer can follow
//!   it, and the other arguments escaping (every argument, on a second call in the same pass, past the named
//!   parameters or after a spreading one); a function literal as if called.
//!
//! A trace walks its code in passes until a pass marks nothing new (`Machine::walk_to_fixpoint`), so code that may
//! run more than once reads what its later statements stored.
//!
//! A call or write through a value known only when Kit runs repeats the marks of the trace that made it. A frozen
//! table takes no mark (`crate::heap`), though the tables it holds do.

use std::sync::Arc;

use crate::assigns::assigns;
use crate::ast::{BinOp, Expr, ExprKind, FieldKind, FuncBody, Span, Stmt, StmtKind};
use crate::builtins::{ArgUse, arg_use};
use crate::env::{Env, lookup};
use crate::heap::{FuncId, TraceId, Val};
use crate::machine::Machine;
use crate::taint::Trace;
use crate::value::Key;
use crate::values::spreads;
use crate::walk_res::{Ctx, Res};

impl Machine<'_> {
    /// Traces statement `stmt`, run in `env`, for `reason`; returns the trace.
    pub(crate) fn trace_stmt(&mut self, stmt: &Stmt, env: &Env, reason: &str) -> Option<TraceId> {
        self.trace_rest(std::slice::from_ref(stmt), env, reason)
    }

    /// Traces `stmts`, run in `env`, as one trace for `reason` at the first one; returns the trace.
    pub(crate) fn trace_rest(&mut self, stmts: &[Stmt], env: &Env, reason: &str) -> Option<TraceId> {
        let span = stmts.first().map_or(Span { start: 0, end: 0 }, |s| s.span);
        let mut trace = self.new_trace(self.key(span), reason);
        self.walk_to_fixpoint(&mut trace, |m, trace| m.walk_block(stmts, &mut m.running(env), trace));
        trace.taint.trace
    }

    /// Traces expression `expr` at `span`, run in `env`; `escape` when its value escapes. Returns the trace.
    pub(crate) fn trace_expr(
        &mut self,
        expr: &Expr,
        env: &Env,
        escape: bool,
        reason: &str,
        span: Span,
    ) -> Option<TraceId> {
        let mut trace = self.new_trace(self.key(span), reason);
        self.walk_to_fixpoint(&mut trace, |m, trace| {
            m.walk_expr(expr, escape, &mut m.running(env), trace)
        });
        trace.taint.trace
    }

    /// Walks the traced code (`pass`) and settles its narrowed writes, again and again until a pass marks nothing new:
    /// code that may run more than once (a loop's body, a function called twice) writes through what a later statement
    /// stored, and a value a statement read may be one a later statement made unknown. Each count in the measure only
    /// grows and is bounded (it counts tables, functions, traces and locals that existed when the trace began, and keys
    /// those tables and the code name), so the passes end.
    fn walk_to_fixpoint(&mut self, trace: &mut Trace, mut pass: impl FnMut(&mut Self, &mut Trace)) {
        loop {
            let before = self.marks(trace);
            trace.begin_pass();
            pass(self, trace);
            self.settle(trace);
            if self.marks(trace) == before {
                return;
            }
        }
    }

    /// The context of code the evaluator is running in `env`: `...` names the running function's varargs.
    fn running(&self, env: &Env) -> Ctx {
        Ctx {
            varargs: Some(self.varargs()),
            ..Ctx::new(env.clone(), Vec::new())
        }
    }

    fn walk_block(&mut self, body: &[Stmt], ctx: &mut Ctx, trace: &mut Trace) {
        let mark = ctx.locals.len();
        for stmt in body {
            self.walk_stmt(stmt, ctx, trace);
        }
        ctx.locals.truncate(mark);
    }

    fn walk_stmt(&mut self, stmt: &Stmt, ctx: &mut Ctx, trace: &mut Trace) {
        match &stmt.kind {
            StmtKind::Local(names, exprs) => {
                let mut bound = Vec::with_capacity(names.len());
                for (i, name) in names.iter().enumerate() {
                    let alias = (names.len() == exprs.len())
                        .then(|| self.alias(&exprs[i], ctx))
                        .flatten();
                    bound.push((name.clone(), alias.unwrap_or(Res::Local)));
                }
                for (i, e) in exprs.iter().enumerate() {
                    let followed = bound.get(i).is_some_and(|(_, r)| !matches!(r, Res::Local));
                    self.walk_expr(e, !followed, ctx, trace);
                }
                ctx.locals.extend(bound);
            }
            StmtKind::LocalFunction(name, body) => {
                ctx.bind_made(std::slice::from_ref(name));
                self.walk_literal(body, ctx, trace);
            }
            StmtKind::Function(target, body) => {
                self.write(target, ctx, trace);
                self.walk_literal(body, ctx, trace);
            }
            StmtKind::Assign(targets, exprs) => {
                if !self.store_fields(targets, exprs, ctx, trace) {
                    self.walk_all(exprs, true, ctx, trace);
                }
                for target in targets {
                    self.write(target, ctx, trace);
                }
            }
            StmtKind::Compound(_, target, value) => {
                self.walk_expr(value, false, ctx, trace);
                self.write(target, ctx, trace);
            }
            StmtKind::Call(call) => self.walk_expr(call, false, ctx, trace),
            StmtKind::Do(body) => self.walk_block(body, ctx, trace),
            StmtKind::While(cond, body) | StmtKind::Repeat(body, cond) => {
                let mark = ctx.locals.len();
                self.walk_expr(cond, false, ctx, trace);
                self.walk_block(body, ctx, trace);
                ctx.locals.truncate(mark);
            }
            StmtKind::If(arms, otherwise) => {
                for (cond, body) in arms {
                    self.walk_expr(cond, false, ctx, trace);
                    self.walk_block(body, ctx, trace);
                }
                self.walk_block(otherwise, ctx, trace);
            }
            StmtKind::NumericFor(var, range, body) => {
                self.walk_all(range, false, ctx, trace);
                let vars = vec![(var.clone(), Res::Local)];
                self.walk_scoped(vars, body, ctx, trace);
            }
            StmtKind::GenericFor(vars, exprs, body) => {
                // A walked table's expressions are read, not kept (a listed constructor's items only name values).
                let walked = self.iterated(exprs, ctx);
                self.walk_all(exprs, walked.is_none(), ctx, trace);
                let (mut key, entry) = walked.map_or((Res::Local, Res::Local), |w| (w.key, w.entry));
                // A key variable the body assigns stands for any entry, as the other variables do.
                if matches!(key, Res::KeyOf(_)) && vars.first().is_some_and(|v| assigns(body, v)) {
                    key = entry.clone();
                }
                let vars = vars
                    .iter()
                    .enumerate()
                    .map(|(i, v)| (v.clone(), if i == 0 { key.clone() } else { entry.clone() }))
                    .collect();
                self.walk_scoped(vars, body, ctx, trace);
            }
            StmtKind::Return(exprs) => self.walk_all(exprs, true, ctx, trace),
            StmtKind::Jump | StmtKind::TypeDecl => {}
        }
    }

    fn walk_scoped(&mut self, vars: Vec<(String, Res)>, body: &[Stmt], ctx: &mut Ctx, trace: &mut Trace) {
        let mark = ctx.locals.len();
        ctx.locals.extend(vars);
        self.walk_block(body, ctx, trace);
        ctx.locals.truncate(mark);
    }

    fn walk_all(&mut self, exprs: &[Expr], escape: bool, ctx: &mut Ctx, trace: &mut Trace) {
        for e in exprs {
            self.walk_expr(e, escape, ctx, trace);
        }
    }

    /// A function literal in traced code, read as if called (its parameters made by unknown callers), as code that
    /// may run later.
    fn walk_literal(&mut self, body: &Arc<FuncBody>, ctx: &mut Ctx, trace: &mut Trace) {
        let mark = ctx.locals.len();
        let outer = ctx.varargs.take();
        let deferred = std::mem::replace(&mut trace.deferred, true);
        ctx.bind_made(&body.params);
        self.walk_block(&body.body, ctx, trace);
        trace.deferred = deferred;
        ctx.locals.truncate(mark);
        ctx.varargs = outer;
    }

    /// A Luau function called by traced code, its parameters standing for `params` (missing ones made by its
    /// callers); `later` when it is reached through a value rather than called where the code being read runs, so it
    /// may run later. Read once per pass each way, in its own scope. Returns whether it was read now.
    pub(crate) fn walk_func(&mut self, f: FuncId, params: Vec<Res>, later: bool, trace: &mut Trace) -> bool {
        let deferred = trace.deferred || later;
        if !trace.visited.insert((f, deferred)) {
            return false;
        }
        let Some(func) = self.heap.funcs.get(f) else {
            return true;
        };
        let body = func.body.clone();
        let mut params = params.into_iter();
        let locals = body
            .params
            .iter()
            .map(|p| (p.clone(), params.next().unwrap_or(Res::Local)))
            .collect();
        let outer = std::mem::replace(&mut trace.deferred, deferred);
        self.walk_block(&body.body, &mut Ctx::new(func.env.clone(), locals), trace);
        trace.deferred = outer;
        true
    }

    pub(crate) fn walk_expr(&mut self, expr: &Expr, escape: bool, ctx: &mut Ctx, trace: &mut Trace) {
        match &expr.kind {
            ExprKind::Nil | ExprKind::Bool(_) | ExprKind::Number(_) | ExprKind::Str(_) => {}
            ExprKind::Vararg => {
                if let (true, Some(values)) = (escape, ctx.varargs.clone()) {
                    for slot in values.items {
                        self.escape(Res::Val(slot.val), trace);
                    }
                    if let Some(u) = values.more {
                        self.replay(&u, trace);
                    }
                }
            }
            ExprKind::Interp => self.taint_everything(trace),
            ExprKind::Function(body) => self.walk_literal(body, ctx, trace),
            ExprKind::Table(fields) => {
                for field in fields {
                    match &field.kind {
                        FieldKind::Item(v) | FieldKind::Named(_, v) => self.walk_expr(v, escape, ctx, trace),
                        FieldKind::Keyed(k, v) => {
                            self.walk_expr(k, escape, ctx, trace);
                            self.walk_expr(v, escape, ctx, trace);
                        }
                    }
                }
            }
            ExprKind::Name(_) | ExprKind::Index(..) => {
                if let ExprKind::Index(base, key) = &expr.kind {
                    self.walk_expr(key, false, ctx, trace);
                    self.walk_expr(base, false, ctx, trace);
                }
                if escape {
                    let res = self.resolve(expr, ctx);
                    self.escape(res, trace);
                }
            }
            ExprKind::Call(callee, args) => self.walk_call(callee, args, escape, ctx, trace),
            ExprKind::Method(receiver, method, args) => {
                self.walk_expr(receiver, true, ctx, trace);
                self.walk_all(args, true, ctx, trace);
                match self.resolve(receiver, ctx) {
                    Res::Val(Val::Table(t)) => {
                        if let Ok(Some(slot)) = self.heap.get(t, &Key::Name(method.clone())) {
                            let val = slot.val.clone();
                            self.escape(Res::Val(val), trace);
                        }
                    }
                    Res::Val(Val::Unknown(u)) => self.replay(&u, trace),
                    _ => {}
                }
            }
            ExprKind::Binary(op, a, b) => {
                let operands_escape = escape && matches!(op, BinOp::And | BinOp::Or);
                self.walk_expr(a, operands_escape, ctx, trace);
                self.walk_expr(b, operands_escape, ctx, trace);
            }
            ExprKind::Unary(_, operand) => self.walk_expr(operand, false, ctx, trace),
            ExprKind::Paren(inner) => self.walk_expr(inner, escape, ctx, trace),
            ExprKind::IfElse(arms, otherwise) => {
                for (cond, value) in arms {
                    self.walk_expr(cond, false, ctx, trace);
                    self.walk_expr(value, escape, ctx, trace);
                }
                self.walk_expr(otherwise, escape, ctx, trace);
            }
        }
    }

    fn walk_call(&mut self, callee: &Expr, args: &[Expr], escape: bool, ctx: &mut Ctx, trace: &mut Trace) {
        if let Some(path) = self.required_sibling(callee, args, &ctx.env) {
            if escape {
                let module = self.loaded(path);
                self.escape(module.map_or(Res::Local, Res::Val), trace);
            }
            return;
        }
        self.walk_expr(callee, false, ctx, trace);
        let args_escape = match self.resolve(callee, ctx) {
            Res::Val(Val::Func(f)) => {
                // Arguments past the named parameters (or a last one giving several values) reach `...`, which the
                // body's trace can't follow, so they escape.
                let named = self.heap.funcs.get(f).map_or(0, |func| func.body.params.len());
                let spread = args.last().is_some_and(spreads);
                let params: Vec<Option<Res>> = args.iter().map(|a| self.alias(a, ctx)).collect();
                let followed: Vec<bool> = params.iter().map(Option::is_some).collect();
                let params = params.into_iter().map(|p| p.unwrap_or(Res::Local)).collect();
                let read = self.walk_func(f, params, false, trace);
                // The body just read stood for each argument it can follow, marking what it does through it; an
                // argument it can't follow (a value its parameter only names as made by traced code) escapes.
                if read && args.len() <= named && !spread {
                    for (arg, followed) in args.iter().zip(followed) {
                        self.walk_expr(arg, !followed, ctx, trace);
                    }
                    return;
                }
                true
            }
            Res::Val(Val::Global(path)) => match arg_use(&path) {
                ArgUse::Contained => false,
                ArgUse::PassThrough => escape,
                ArgUse::Escapes => true,
            },
            Res::Dynamic(t) => {
                self.reach_entries(t, trace);
                true
            }
            Res::Val(Val::Unknown(u)) => {
                self.replay(&u, trace);
                true
            }
            Res::Val(Val::Table(_)) => {
                self.taint_everything(trace);
                true
            }
            Res::Val(_) | Res::KeyOf(_) | Res::Local => true,
        };
        self.walk_all(args, args_escape, ctx, trace);
    }

    /// A write to `target` by traced code.
    fn write(&mut self, target: &Expr, ctx: &mut Ctx, trace: &mut Trace) {
        match &target.kind {
            ExprKind::Name(name) if !ctx.is_local(name) => {
                if let Some(id) = lookup(&ctx.env, name) {
                    self.taint_bind(id, trace);
                }
            }
            ExprKind::Index(base, key) => {
                self.walk_expr(base, false, ctx, trace);
                self.walk_expr(key, false, ctx, trace);
                match self.resolve(base, ctx) {
                    Res::Val(Val::Table(t)) => match (self.static_key(key, ctx), self.resolve(key, ctx)) {
                        (Some(k), _) => self.taint_field(t, k, trace),
                        (None, Res::KeyOf(keys)) => self.taint_keys_of(t, keys, trace),
                        (None, _) => self.taint_keys(t, trace),
                    },
                    Res::Dynamic(t) => self.reach_entries(t, trace),
                    Res::Val(Val::Unknown(u)) => self.replay(&u, trace),
                    Res::Val(_) | Res::KeyOf(_) | Res::Local => {}
                }
            }
            _ => {}
        }
    }
}
