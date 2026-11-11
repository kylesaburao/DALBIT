//! Luau types for typed tables (`export type K = ...` before `local k: K = ...`), their StyLua layout, and the type a
//! value derives (the port of `seoul_plan_luau.luau_type`).
//!
//! Layout: a field table `{ k: T, ... }` is inline while its line fits ([`crate::text`]'s type limits), else one
//! `k: T,` a line; an array `{ T }` is inline while it fits, else `{`, its element alone on the next line one tab
//! deeper (a field table there always expanded, as StyLua writes it), and `}`.
//!
//! Every layout here is StyLua-stable (`stylua --check` leaves it). It is also StyLua's own layout of the Python's
//! one-line type, as the limit sweeps and the committed pages show, except in these cases, where StyLua's choice
//! depends on more than the line's width:
//! - an `export type` (a field table or an array) that doesn't fit its line: StyLua may hang it on the next line
//!   (`export type K =`, then the type one tab in), and the writer expands it instead (as it does a typed local's
//!   value, [`crate::page`]);
//! - an array of a field table as a field's type: StyLua keeps some such lines inline a column or so past
//!   [`crate::text::LIMIT_TYPE_FIELD`], depending on the fields around it; the writer expands past the limit.
//!
//! The generators write none of these. A union has no layout here (StyLua hangs a long union's `|` lines): writing
//! one is an error; no committed page has one.

use std::collections::BTreeMap;

use crate::error::{Error, Result};
use crate::text::{self, COLUMN_WIDTH, LIMIT_TYPE_FIELD, push_indent, push_key_measured};
use crate::value::Value;

/// The type of a number.
pub const NUMBER_TYPE: &str = "number";
/// The type of a string.
pub const STRING_TYPE: &str = "string";
/// The type of a boolean.
pub const BOOLEAN_TYPE: &str = "boolean";
/// The type of `nil`.
pub const NIL_TYPE: &str = "nil";

/// A Luau type.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum TypeExpr {
    /// A named type: `number`, `string`, `boolean`, `nil` or a type name.
    Name(String),
    /// `T?`.
    Optional(Box<TypeExpr>),
    /// `{ T }`.
    Array(Box<TypeExpr>),
    /// `{ k: T, ... }` (`{}` when empty).
    Table(Vec<TypeField>),
    /// `A | B`: read, never written.
    Union(Vec<TypeExpr>),
}

/// One field of a table type.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct TypeField {
    /// Its key.
    pub key: TypeKey,
    /// Its type.
    pub ty: TypeExpr,
}

/// A table type's key.
#[derive(Clone, Debug, PartialEq, Eq)]
pub enum TypeKey {
    /// A named field, `k: T` (`["k"]: T` when `k` isn't a bare name).
    Name(String),
    /// An indexer, `[K]: T`.
    Indexer(TypeExpr),
}

impl TypeExpr {
    /// A named type.
    pub fn name(n: impl Into<String>) -> Self {
        Self::Name(n.into())
    }

    /// `{ T }`.
    #[must_use]
    pub fn array(t: Self) -> Self {
        Self::Array(Box::new(t))
    }

    /// `T?`.
    #[must_use]
    pub fn optional(t: Self) -> Self {
        Self::Optional(Box::new(t))
    }

    /// The type a value derives, as `luau_type` writes it: a number, string or boolean as itself, a map as a table of
    /// its fields (an empty map `{}`), an empty list or rows as `{ number }` (the flat numeric row a generator writes),
    /// rows as `{ { number } }`, a list as `{ T }` over its entries' distinct types in first-seen order, where a list
    /// of non-empty maps whose types differ is one table type ([`merged_rows`]) when its keys allow, else a union. An
    /// expression has no type.
    pub fn of(v: &Value) -> Result<Self> {
        Ok(match v {
            Value::Nil => Self::name(NIL_TYPE),
            Value::Bool(_) => Self::name(BOOLEAN_TYPE),
            Value::Number(_) => Self::name(NUMBER_TYPE),
            Value::Str(_) => Self::name(STRING_TYPE),
            Value::Expr(_) => {
                return Err(Error::Unsupported {
                    what: "the type of an expression",
                });
            }
            Value::Map(m) if !m.is_empty() => {
                let fields = m.iter().map(|(k, x)| {
                    Ok(TypeField {
                        key: TypeKey::Name(k.to_owned()),
                        ty: Self::of(x)?,
                    })
                });
                Self::Table(fields.collect::<Result<_>>()?)
            }
            Value::Map(_) => Self::Table(Vec::new()),
            _ if v.is_empty_table() => Self::array(Self::name(NUMBER_TYPE)),
            Value::Rows(_) => Self::array(Self::array(Self::name(NUMBER_TYPE))),
            Value::List(items) => list_type(items)?,
        })
    }
}

/// A non-empty list's type (TypeExpr::of).
fn list_type(items: &[Value]) -> Result<TypeExpr> {
    let mut distinct: Vec<TypeExpr> = Vec::new();
    for item in items {
        let t = TypeExpr::of(item)?;
        if !distinct.contains(&t) {
            distinct.push(t);
        }
    }
    let all_maps = items.iter().all(|x| matches!(x, Value::Map(m) if !m.is_empty()));
    if distinct.len() > 1
        && all_maps
        && let Some(merged) = merged_rows(items)?
    {
        return Ok(TypeExpr::array(merged));
    }
    Ok(TypeExpr::array(if distinct.len() == 1 {
        distinct.remove(0)
    } else {
        TypeExpr::Union(distinct)
    }))
}

/// One table type for a list of maps (`seoul_plan_luau._rows_type`): every key in the order it first appears, typed as
/// its maps type it, optional when some maps lack it; `None` when a key's maps type it two ways.
fn merged_rows(items: &[Value]) -> Result<Option<TypeExpr>> {
    let mut order: Vec<String> = Vec::new();
    let mut types: BTreeMap<String, (TypeExpr, usize)> = BTreeMap::new();
    for item in items {
        let Value::Map(m) = item else { continue };
        for (k, x) in m.iter() {
            let t = TypeExpr::of(x)?;
            match types.get_mut(k) {
                Some((seen, _)) if *seen != t => return Ok(None),
                Some((_, count)) => *count += 1,
                None => {
                    order.push(k.to_owned());
                    types.insert(k.to_owned(), (t, 1));
                }
            }
        }
    }
    let mut fields = Vec::with_capacity(order.len());
    for k in order {
        if let Some((t, count)) = types.remove(&k) {
            let ty = if count == items.len() { t } else { TypeExpr::optional(t) };
            fields.push(TypeField {
                key: TypeKey::Name(k),
                ty,
            });
        }
    }
    Ok(Some(TypeExpr::Table(fields)))
}

/// Where a type sits: the widest line it may stay inline on, the bytes after it on its line, the Python's extra bytes
/// before it on its line (a bracketed key's quotes), and whether a field table there is always expanded (an expanded
/// array's element).
#[derive(Clone, Copy, Debug)]
pub(crate) struct TypeCtx {
    /// The line limit.
    pub limit: usize,
    /// The bytes after the type on its line.
    pub suffix: usize,
    /// The Python's extra bytes before the type on its line.
    pub extra: isize,
    /// Whether a field table here is always expanded.
    pub expand: bool,
}

/// A table type's field: `k: <type>,`.
const FIELD: TypeCtx = TypeCtx {
    limit: LIMIT_TYPE_FIELD,
    suffix: 1,
    extra: 0,
    expand: false,
};
/// An expanded array's element, alone on its line.
const ELEMENT: TypeCtx = TypeCtx {
    limit: COLUMN_WIDTH,
    suffix: 0,
    extra: 0,
    expand: true,
};

/// Appends `t` at `depth`, its line's text starting at `line_start` in `out`.
pub(crate) fn write_type(out: &mut String, t: &TypeExpr, depth: usize, line_start: usize, ctx: TypeCtx) -> Result<()> {
    match t {
        TypeExpr::Name(_) | TypeExpr::Union(_) => write_inline(out, t).map(|_| ()),
        TypeExpr::Optional(inner) => {
            write_type(
                out,
                inner,
                depth,
                line_start,
                TypeCtx {
                    suffix: ctx.suffix + 1,
                    ..ctx
                },
            )?;
            out.push('?');
            Ok(())
        }
        TypeExpr::Table(fields) if fields.is_empty() => {
            out.push_str("{}");
            Ok(())
        }
        TypeExpr::Table(fields) => {
            if !ctx.expand && fits_inline(out, t, depth, line_start, ctx)? {
                return Ok(());
            }
            out.push_str("{\n");
            for f in fields {
                push_indent(out, depth + 1);
                let start = out.len();
                let extra = write_key(out, &f.key)?;
                out.push_str(": ");
                write_type(out, &f.ty, depth + 1, start, TypeCtx { extra, ..FIELD })?;
                out.push_str(",\n");
            }
            push_indent(out, depth);
            out.push('}');
            Ok(())
        }
        TypeExpr::Array(elem) => {
            if fits_inline(out, t, depth, line_start, ctx)? {
                return Ok(());
            }
            out.push_str("{\n");
            push_indent(out, depth + 1);
            let start = out.len();
            write_type(out, elem, depth + 1, start, ELEMENT)?;
            out.push('\n');
            push_indent(out, depth);
            out.push('}');
            Ok(())
        }
    }
}

/// Appends `t` on one line and keeps it when the line fits `ctx`; else takes it back and says so.
fn fits_inline(out: &mut String, t: &TypeExpr, depth: usize, line_start: usize, ctx: TypeCtx) -> Result<bool> {
    let mark = out.len();
    let extra = ctx.extra + write_inline(out, t)?;
    if text::fits(depth, out.len() - line_start, extra, ctx.suffix, ctx.limit) {
        return Ok(true);
    }
    out.truncate(mark);
    Ok(false)
}

/// Appends `t` on one line; returns the Python's extra bytes in it.
fn write_inline(out: &mut String, t: &TypeExpr) -> Result<isize> {
    let mut extra = 0;
    match t {
        TypeExpr::Name(n) => {
            if !text::is_name(n) {
                return Err(Error::Name {
                    name: n.clone(),
                    reason: "isn't a type name",
                });
            }
            out.push_str(n);
        }
        TypeExpr::Optional(inner) => {
            extra += write_inline(out, inner)?;
            out.push('?');
        }
        TypeExpr::Array(elem) => {
            out.push_str("{ ");
            extra += write_inline(out, elem)?;
            out.push_str(" }");
        }
        TypeExpr::Table(fields) if fields.is_empty() => out.push_str("{}"),
        TypeExpr::Table(fields) => {
            out.push_str("{ ");
            for (i, f) in fields.iter().enumerate() {
                if i > 0 {
                    out.push_str(", ");
                }
                extra += write_key(out, &f.key)?;
                out.push_str(": ");
                extra += write_inline(out, &f.ty)?;
            }
            out.push_str(" }");
        }
        TypeExpr::Union(_) => return Err(Error::Unsupported { what: "a union type" }),
    }
    Ok(extra)
}

/// Appends a table type's key; returns the Python's extra bytes in it.
fn write_key(out: &mut String, key: &TypeKey) -> Result<isize> {
    match key {
        TypeKey::Name(k) => Ok(push_key_measured(out, k)),
        TypeKey::Indexer(t) => {
            out.push('[');
            let extra = write_inline(out, t)?;
            out.push(']');
            Ok(extra)
        }
    }
}
