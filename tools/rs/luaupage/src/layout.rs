//! The value layout, StyLua's for the shapes the plan generators write (the Python `lua()` writers' rule, then StyLua):
//!
//! - a non-empty map is always expanded, one `key = value,` a line one tab deeper;
//! - a list holding any table (rows included) is always expanded, one `value,` a line;
//! - a flat list (no tables) is inline, `{ a, b }`, while its line fits the context's limit ([`crate::text`]), else one
//!   value a line;
//! - an empty table is `{}`; the paging join is `join({ Page1.Key, Page2.Key })` inline under the same limit, else one
//!   slice a line; a rebasing join's call (`rejoin("Key")`, `joinStrings()`, `anchor("id", "Key", 1)`) is always inline.
//!
//! An inline table is written, measured, and taken back if its line is too wide, so a row is formatted once.

use crate::error::{Error, Result};
use crate::number::Number;
use crate::rejoin::{ANCHOR_FN, JOIN_STRINGS_FN, REJOIN_FN};
use crate::text::{self, LIMIT_ITEM, LIMIT_KEYED, push_indent, push_key_measured, push_string, push_string_measured};
use crate::value::{Expr, Map, Row, Slice, Value};

/// The join function's name in a paged module (`seoul_plan_luau.JOIN_FN`).
pub const JOIN_FN: &str = "join";
/// The call that loads a module.
pub const REQUIRE_FN: &str = "require";

/// Where a value sits: the widest line it may stay inline on, the bytes that follow it on its line, and how many more
/// bytes the line's text before it has in the Python's text (a bracketed key's quotes; [`crate::text`]'s doc).
#[derive(Clone, Copy, Debug)]
pub(crate) struct Ctx {
    /// The line limit.
    pub limit: usize,
    /// The bytes after the value on its line (a trailing comma).
    pub suffix: usize,
    /// The Python's extra bytes before the value on its line.
    pub extra: isize,
}

/// A keyed field's value: `k = <value>,`.
pub(crate) const KEYED: Ctx = Ctx {
    limit: LIMIT_KEYED,
    suffix: 1,
    extra: 0,
};
/// A list entry: `<value>,`.
pub(crate) const ITEM: Ctx = Ctx {
    limit: LIMIT_ITEM,
    suffix: 1,
    extra: 0,
};

/// Appends `v` at `depth`, its line's text (after the tabs) starting at `line_start` in `out`.
pub(crate) fn write_value(out: &mut String, v: &Value, depth: usize, line_start: usize, ctx: Ctx) -> Result<()> {
    match v {
        Value::Nil => out.push_str("nil"),
        Value::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
        Value::Number(n) => n.write(out),
        Value::Str(s) => push_string(out, s),
        Value::Expr(e) => write_expr(out, e, depth, line_start, ctx)?,
        _ if v.is_empty_table() => out.push_str("{}"),
        Value::Map(m) => write_map(out, m, depth)?,
        Value::Rows(rows) => write_rows(out, rows, depth)?,
        Value::List(items) => {
            if items.iter().any(Value::is_table) {
                write_expanded_list(out, items, depth)?;
            } else {
                write_flat_list(out, items, depth, line_start, ctx)?;
            }
        }
    }
    Ok(())
}

/// Appends a non-empty map, expanded.
pub(crate) fn write_map(out: &mut String, m: &Map, depth: usize) -> Result<()> {
    write_map_with(out, m, depth, &|_| None)
}

/// Appends a non-empty map, expanded, writing `swap(key)`'s value in place of a key's own where it gives one.
pub(crate) fn write_map_with(
    out: &mut String,
    m: &Map,
    depth: usize,
    swap: &dyn Fn(&str) -> Option<Value>,
) -> Result<()> {
    out.push_str("{\n");
    for (k, v) in m.iter() {
        push_indent(out, depth + 1);
        let start = out.len();
        let ctx = Ctx {
            extra: push_key_measured(out, k),
            ..KEYED
        };
        out.push_str(" = ");
        match swap(k) {
            Some(other) => write_value(out, &other, depth + 1, start, ctx)?,
            None => write_value(out, v, depth + 1, start, ctx)?,
        }
        out.push_str(",\n");
    }
    push_indent(out, depth);
    out.push('}');
    Ok(())
}

/// Appends a list holding tables, expanded.
fn write_expanded_list(out: &mut String, items: &[Value], depth: usize) -> Result<()> {
    out.push_str("{\n");
    for item in items {
        push_indent(out, depth + 1);
        let start = out.len();
        write_value(out, item, depth + 1, start, ITEM)?;
        out.push_str(",\n");
    }
    push_indent(out, depth);
    out.push('}');
    Ok(())
}

/// Appends non-empty rows, expanded, each row a list entry.
pub(crate) fn write_rows(out: &mut String, rows: &[Row], depth: usize) -> Result<()> {
    out.push_str("{\n");
    for row in rows {
        write_row_line(out, row, depth + 1)?;
    }
    push_indent(out, depth);
    out.push('}');
    Ok(())
}

/// Appends one row as a list entry's whole line at `depth`, its tabs and `,\n` included.
pub(crate) fn write_row_line(out: &mut String, row: &[Number], depth: usize) -> Result<()> {
    push_indent(out, depth);
    let start = out.len();
    if row.is_empty() {
        out.push_str("{}");
    } else {
        write_inline_or_column(out, row.len(), depth, start, ITEM, |out, i| {
            if let Some(n) = row.get(i) {
                n.write(out);
            }
            Ok(0)
        })?;
    }
    out.push_str(",\n");
    Ok(())
}

/// Appends a flat list (no tables), inline when it fits, else one value a line.
fn write_flat_list(out: &mut String, items: &[Value], depth: usize, line_start: usize, ctx: Ctx) -> Result<()> {
    write_inline_or_column(out, items.len(), depth, line_start, ctx, |out, i| match items.get(i) {
        Some(Value::Str(s)) => Ok(push_string_measured(out, s)),
        Some(item) => write_value(out, item, depth + 1, out.len(), ITEM).map(|()| 0),
        None => Ok(0),
    })
}

/// Appends `{ e1, e2 }` (each entry by `entry`, which returns the Python's extra bytes for it), or, when that line is
/// wider than `ctx` allows, `{` then one entry a line one tab deeper and `}` at `depth`. Entries are scalars, so they
/// write the same either way.
fn write_inline_or_column(
    out: &mut String,
    count: usize,
    depth: usize,
    line_start: usize,
    ctx: Ctx,
    mut entry: impl FnMut(&mut String, usize) -> Result<isize>,
) -> Result<()> {
    let mark = out.len();
    let mut extra = ctx.extra;
    out.push_str("{ ");
    for i in 0..count {
        if i > 0 {
            out.push_str(", ");
        }
        extra += entry(out, i)?;
    }
    out.push_str(" }");
    if text::fits(depth, out.len() - line_start, extra, ctx.suffix, ctx.limit) {
        return Ok(());
    }
    out.truncate(mark);
    out.push_str("{\n");
    for i in 0..count {
        push_indent(out, depth + 1);
        entry(out, i)?;
        out.push_str(",\n");
    }
    push_indent(out, depth);
    out.push('}');
    Ok(())
}

/// Appends an expression.
fn write_expr(out: &mut String, e: &Expr, depth: usize, line_start: usize, ctx: Ctx) -> Result<()> {
    match e {
        Expr::Local(name) => {
            check_local(name)?;
            out.push_str(name);
        }
        Expr::Require(path) => {
            out.push_str(REQUIRE_FN);
            out.push('(');
            push_string(out, path);
            out.push(')');
        }
        Expr::Join(slices) => write_join(out, slices, depth, line_start, ctx)?,
        Expr::Rejoin(key) => write_call(out, REJOIN_FN, &[Arg::Str(key)], depth, line_start, ctx)?,
        Expr::JoinStrings => write_call(out, JOIN_STRINGS_FN, &[], depth, line_start, ctx)?,
        Expr::Anchor(a) => {
            let index = Number::int(a.index)?;
            let args = [Arg::Str(&a.element), Arg::Str(&a.list), Arg::Number(index)];
            write_call(out, ANCHOR_FN, &args, depth, line_start, ctx)?;
        }
    }
    Ok(())
}

/// One argument of a rebasing join's call.
enum Arg<'a> {
    /// A string.
    Str(&'a str),
    /// A number.
    Number(Number),
}

/// Appends `name(arg, ...)` on one line; a call too wide for its line is an error, since StyLua would break it.
fn write_call(out: &mut String, name: &str, args: &[Arg<'_>], depth: usize, line_start: usize, ctx: Ctx) -> Result<()> {
    out.push_str(name);
    out.push('(');
    for (i, a) in args.iter().enumerate() {
        if i > 0 {
            out.push_str(", ");
        }
        match a {
            Arg::Str(s) => push_string(out, s),
            Arg::Number(n) => n.write(out),
        }
    }
    out.push(')');
    if text::fits(depth, out.len() - line_start, 0, ctx.suffix, text::COLUMN_WIDTH) {
        Ok(())
    } else {
        Err(Error::Unsupported {
            what: "a rebasing join's call too wide for its line",
        })
    }
}

/// Appends the paging join over `slices`: `join({ A.k, B.k })`, or one slice a line when too wide.
fn write_join(out: &mut String, slices: &[Slice], depth: usize, line_start: usize, ctx: Ctx) -> Result<()> {
    for s in slices {
        check_local(&s.local)?;
        if !text::is_bare(&s.key) {
            return Err(Error::Name {
                name: s.key.clone(),
                reason: "can't be a join slice's key (not a bare name)",
            });
        }
    }
    if slices.is_empty() {
        return Err(Error::Unsupported {
            what: "a join over no slices",
        });
    }
    out.push_str(JOIN_FN);
    out.push('(');
    // The closing parenthesis follows the table on its line.
    let inner = Ctx {
        suffix: ctx.suffix + 1,
        ..ctx
    };
    write_inline_or_column(out, slices.len(), depth, line_start, inner, |out, i| {
        if let Some(s) = slices.get(i) {
            out.push_str(&s.local);
            out.push('.');
            out.push_str(&s.key);
        }
        Ok(0)
    })?;
    out.push(')');
    Ok(())
}

/// An error unless `name` can be a local's name.
pub(crate) fn check_local(name: &str) -> Result<()> {
    if text::is_bare(name) {
        Ok(())
    } else {
        Err(Error::Name {
            name: name.to_owned(),
            reason: "isn't a Luau name a local can have",
        })
    }
}
