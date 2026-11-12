//! Whether code assigns a name: a loop's key variable stands for the walked table's keys only where nothing in the
//! loop's body (its nested blocks and the functions it defines included) assigns it.

use crate::ast::{Expr, ExprKind, FieldKind, FuncBody, Stmt, StmtKind};

/// Whether `stmts` assign `name` anywhere (`name = ...`, `name op= ...`, `function name()`), in nested blocks and
/// function literals too. A `local name` that shadows it counts as well: the answer only errs toward yes.
pub(crate) fn assigns(stmts: &[Stmt], name: &str) -> bool {
    stmts.iter().any(|s| stmt_assigns(s, name))
}

fn is_name(e: &Expr, name: &str) -> bool {
    matches!(&e.kind, ExprKind::Name(n) if n == name)
}

fn stmt_assigns(stmt: &Stmt, name: &str) -> bool {
    match &stmt.kind {
        StmtKind::Local(names, exprs) => names.iter().any(|n| n == name) || exprs_assign(exprs, name),
        StmtKind::LocalFunction(n, body) => n == name || body_assigns(body, name),
        StmtKind::Function(target, body) => is_name(target, name) || body_assigns(body, name),
        StmtKind::Assign(targets, exprs) => {
            targets.iter().any(|t| is_name(t, name)) || exprs_assign(targets, name) || exprs_assign(exprs, name)
        }
        StmtKind::Compound(_, target, value) => {
            is_name(target, name) || expr_assigns(target, name) || expr_assigns(value, name)
        }
        StmtKind::Call(e) => expr_assigns(e, name),
        StmtKind::Do(body) => assigns(body, name),
        StmtKind::While(cond, body) | StmtKind::Repeat(body, cond) => expr_assigns(cond, name) || assigns(body, name),
        StmtKind::If(arms, otherwise) => {
            arms.iter().any(|(c, b)| expr_assigns(c, name) || assigns(b, name)) || assigns(otherwise, name)
        }
        StmtKind::NumericFor(var, range, body) => var == name || exprs_assign(range, name) || assigns(body, name),
        StmtKind::GenericFor(vars, exprs, body) => {
            vars.iter().any(|v| v == name) || exprs_assign(exprs, name) || assigns(body, name)
        }
        StmtKind::Return(exprs) => exprs_assign(exprs, name),
        StmtKind::Jump | StmtKind::TypeDecl => false,
    }
}

fn body_assigns(body: &FuncBody, name: &str) -> bool {
    body.params.iter().any(|p| p == name) || assigns(&body.body, name)
}

fn exprs_assign(exprs: &[Expr], name: &str) -> bool {
    exprs.iter().any(|e| expr_assigns(e, name))
}

/// Whether a function literal in `expr` assigns `name`.
fn expr_assigns(expr: &Expr, name: &str) -> bool {
    match &expr.kind {
        ExprKind::Nil
        | ExprKind::Bool(_)
        | ExprKind::Number(_)
        | ExprKind::Str(_)
        | ExprKind::Interp
        | ExprKind::Vararg
        | ExprKind::Name(_) => false,
        ExprKind::Function(body) => body_assigns(body, name),
        ExprKind::Table(fields) => fields.iter().any(|f| match &f.kind {
            FieldKind::Item(v) | FieldKind::Named(_, v) => expr_assigns(v, name),
            FieldKind::Keyed(k, v) => expr_assigns(k, name) || expr_assigns(v, name),
        }),
        ExprKind::Index(a, b) | ExprKind::Binary(_, a, b) => expr_assigns(a, name) || expr_assigns(b, name),
        ExprKind::Call(callee, args) => expr_assigns(callee, name) || exprs_assign(args, name),
        ExprKind::Method(receiver, _, args) => expr_assigns(receiver, name) || exprs_assign(args, name),
        ExprKind::Unary(_, e) | ExprKind::Paren(e) => expr_assigns(e, name),
        ExprKind::IfElse(arms, otherwise) => {
            arms.iter().any(|(c, v)| expr_assigns(c, name) || expr_assigns(v, name)) || expr_assigns(otherwise, name)
        }
    }
}
