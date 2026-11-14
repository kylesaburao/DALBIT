//! Helpers the integration tests share: the repo's paths, a seeded generator, StyLua, and a writer of the Python
//! layout before StyLua (`seoul_plan_luau.lua` and `luau_type`: maps and lists of tables expanded, everything else on
//! one line), which StyLua formats for the differential test.
#![allow(dead_code, clippy::unwrap_used, clippy::expect_used)]

use std::path::{Path, PathBuf};
use std::process::Command;

use luaupage::page::{JOIN_COMMENT, JOIN_SOURCE};
use luaupage::text::is_bare;
use luaupage::{Expr, Number, Page, TypeExpr, TypeKey, Value};

/// Below this code point the Python escapes a character as `\\ddd`.
const CONTROL: u32 = 0x20;

/// The StyLua binary, found on PATH.
pub const STYLUA: &str = "stylua";

/// The repo's root (this crate is `tools/rs/luaupage`).
pub fn repo_root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR"))
        .join("../../..")
        .canonicalize()
        .unwrap()
}

/// The repo's `stylua.toml`.
pub fn stylua_config() -> PathBuf {
    repo_root().join("stylua.toml")
}

/// A fresh, empty folder under the test target's temp dir.
pub fn fresh_dir(name: &str) -> PathBuf {
    let dir = Path::new(env!("CARGO_TARGET_TMPDIR")).join(name);
    if dir.exists() {
        std::fs::remove_dir_all(&dir).unwrap();
    }
    std::fs::create_dir_all(&dir).unwrap();
    dir
}

/// Runs StyLua with the repo's config on `files`, with `extra` arguments first (`--check`); its exit status and output.
pub fn stylua(extra: &[&str], files: &[PathBuf]) -> (bool, String) {
    let out = Command::new(STYLUA)
        .arg("--config-path")
        .arg(stylua_config())
        .args(extra)
        .args(files)
        .output()
        .unwrap_or_else(|e| panic!("{STYLUA} isn't runnable ({e}); the stylua test needs it on PATH"));
    let text = format!(
        "{}{}",
        String::from_utf8_lossy(&out.stdout),
        String::from_utf8_lossy(&out.stderr)
    );
    (out.status.success(), text)
}

/// A small seeded generator (an LCG; the tests only need a fixed spread of cases).
pub struct Lcg(pub u64);

/// The LCG's multiplier and increment (Knuth's MMIX).
const LCG_MUL: u64 = 6_364_136_223_846_793_005;
const LCG_ADD: u64 = 1_442_695_040_888_963_407;
/// The bits dropped from a step's state.
const LCG_SHIFT: u32 = 33;

impl Lcg {
    /// The next value below `n`.
    pub fn below(&mut self, n: usize) -> usize {
        self.0 = self.0.wrapping_mul(LCG_MUL).wrapping_add(LCG_ADD);
        usize::try_from(self.0 >> LCG_SHIFT).unwrap() % n.max(1)
    }

    /// One of `items`.
    pub fn pick<'a, T>(&mut self, items: &'a [T]) -> &'a T {
        &items[self.below(items.len())]
    }
}

/// Appends a string as the Python writes it (`lua_string`): double quotes, escapes, control characters as `\<code>`
/// (three digits before a digit, where the Python's own text would read as another character).
fn raw_string(out: &mut String, s: &str) {
    out.push('"');
    let mut chars = s.chars().peekable();
    while let Some(c) = chars.next() {
        match c {
            '\\' => out.push_str("\\\\"),
            '"' => out.push_str("\\\""),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if (c as u32) < CONTROL && chars.peek().is_some_and(char::is_ascii_digit) => {
                out.push_str(&format!("\\{:03}", c as u32));
            }
            c if (c as u32) < CONTROL => out.push_str(&format!("\\{}", c as u32)),
            c => out.push(c),
        }
    }
    out.push('"');
}

/// Appends a key as the Python writes it.
fn raw_key(out: &mut String, k: &str) {
    if is_bare(k) {
        out.push_str(k);
    } else {
        out.push('[');
        raw_string(out, k);
        out.push(']');
    }
}

/// Appends `v` in the Python's layout at indent `ind`.
pub fn raw_value(out: &mut String, v: &Value, ind: usize) {
    let pad = "\t".repeat(ind + 1);
    match v {
        Value::Nil => out.push_str("nil"),
        Value::Bool(b) => out.push_str(if *b { "true" } else { "false" }),
        Value::Number(n) => n.write(out),
        Value::Str(s) => raw_string(out, s),
        Value::Expr(Expr::Local(n)) => out.push_str(n),
        Value::Expr(Expr::Require(p)) => {
            out.push_str("require(");
            raw_string(out, p);
            out.push(')');
        }
        Value::Expr(Expr::Join(slices)) => {
            let parts: Vec<String> = slices.iter().map(|s| format!("{}.{}", s.local, s.key)).collect();
            out.push_str(&format!("join({{{}}})", parts.join(", ")));
        }
        Value::Expr(Expr::Rejoin(key)) => out.push_str(&format!("rejoin(\"{key}\")")),
        Value::Expr(Expr::JoinStrings) => out.push_str("joinStrings()"),
        Value::Expr(Expr::Anchor(a)) => {
            out.push_str(&format!("anchor(\"{}\", \"{}\", {})", a.element, a.list, a.index))
        }
        Value::Map(m) if !m.is_empty() => {
            out.push_str("{\n");
            for (k, x) in m.iter() {
                out.push_str(&pad);
                raw_key(out, k);
                out.push_str(" = ");
                raw_value(out, x, ind + 1);
                out.push_str(",\n");
            }
            out.push_str(&"\t".repeat(ind));
            out.push('}');
        }
        Value::Rows(rows) if !rows.is_empty() => {
            let items: Vec<Value> = rows
                .iter()
                .map(|r| Value::List(r.iter().map(|n| Value::Number(*n)).collect()))
                .collect();
            raw_value(out, &Value::List(items), ind);
        }
        Value::List(items) if items.iter().any(Value::is_table) => {
            out.push_str("{\n");
            for x in items {
                out.push_str(&pad);
                raw_value(out, x, ind + 1);
                out.push_str(",\n");
            }
            out.push_str(&"\t".repeat(ind));
            out.push('}');
        }
        Value::List(items) => {
            out.push('{');
            for (i, x) in items.iter().enumerate() {
                if i > 0 {
                    out.push_str(", ");
                }
                raw_value(out, x, ind);
            }
            out.push('}');
        }
        _ => out.push_str("{}"),
    }
}

/// Appends a type on one line, as `luau_type` writes it.
pub fn raw_type(out: &mut String, t: &TypeExpr) {
    match t {
        TypeExpr::Name(n) => out.push_str(n),
        TypeExpr::Optional(inner) => {
            raw_type(out, inner);
            out.push('?');
        }
        TypeExpr::Array(e) => {
            out.push_str("{ ");
            raw_type(out, e);
            out.push_str(" }");
        }
        TypeExpr::Table(fields) if fields.is_empty() => out.push_str("{}"),
        TypeExpr::Table(fields) => {
            out.push_str("{ ");
            for (i, f) in fields.iter().enumerate() {
                if i > 0 {
                    out.push_str(", ");
                }
                match &f.key {
                    TypeKey::Name(k) => raw_key(out, k),
                    TypeKey::Indexer(k) => {
                        out.push('[');
                        raw_type(out, k);
                        out.push(']');
                    }
                }
                out.push_str(": ");
                raw_type(out, &f.ty);
            }
            out.push_str(" }");
        }
        TypeExpr::Union(members) => {
            for (i, m) in members.iter().enumerate() {
                if i > 0 {
                    out.push_str(" | ");
                }
                raw_type(out, m);
            }
        }
    }
}

/// A page in the Python's layout before StyLua (the module text `seoul_plan_luau` hands StyLua), but for the one
/// documented difference: where `mine` (the writer's text) expands a typed local's type or value at the top of its
/// statement, so does this text, since the writer expands such a statement where StyLua would hang it on the next
/// line (`luaupage::page`'s and `luaupage::types`' docs). StyLua keeps an expanded table expanded, so the comparison still checks every
/// nested layout. With `types_from_mine`, each exported type is copied from `mine` as it is (the random test checks
/// types for stability only: StyLua's layout of a long array-of-table type depends on the fields around it).
pub fn raw_page(page: &Page, mine: &str, types_from_mine: bool) -> String {
    let expanded = |start: &str| mine.lines().any(|l| l.starts_with(start) && l.ends_with('{'));
    let mut out = String::new();
    page.header.write(&mut out);
    if !page.requires.is_empty() {
        for r in &page.requires {
            out.push_str(&format!("local {} = require(", r.local));
            raw_string(&mut out, &r.path);
            out.push_str(")\n");
        }
        out.push('\n');
    }
    if page.join {
        out.push_str(JOIN_COMMENT);
        out.push_str(JOIN_SOURCE);
        out.push('\n');
    }
    for t in &page.typed {
        let head = format!("export type {} = ", t.type_name);
        let next = format!("\n\nlocal {}: ", t.local);
        if types_from_mine {
            let from = mine.find(&head).unwrap();
            let to = from + mine[from..].find(&next).unwrap();
            out.push_str(&mine[from..to]);
        } else if expanded(&head) {
            out.push_str(&head);
            raw_type_expanded(&mut out, &t.ty);
        } else {
            out.push_str(&head);
            raw_type(&mut out, &t.ty);
        }
        let head = format!("local {}: {} = ", t.local, t.type_name);
        out.push_str(&format!("\n\n{head}"));
        match &t.value {
            Value::List(items) if expanded(&head) && !items.iter().any(Value::is_table) => {
                out.push_str("{\n");
                for x in items {
                    out.push('\t');
                    raw_value(&mut out, x, 1);
                    out.push_str(",\n");
                }
                out.push('}');
            }
            v => raw_value(&mut out, v, 0),
        }
        out.push_str("\n\n");
    }
    out.push_str("return ");
    raw_value(&mut out, &page.ret, 0);
    out.push('\n');
    out
}

/// A type expanded at its top: a field table one field a line, an array its element alone on a line (a field table
/// there expanded too).
fn raw_type_expanded(out: &mut String, t: &TypeExpr) {
    match t {
        TypeExpr::Table(fields) if !fields.is_empty() => {
            out.push_str("{\n");
            for f in fields {
                out.push('\t');
                let mut one = String::new();
                raw_type(&mut one, &TypeExpr::Table(vec![f.clone()]));
                out.push_str(one.strip_prefix("{ ").and_then(|x| x.strip_suffix(" }")).unwrap());
                out.push_str(",\n");
            }
            out.push('}');
        }
        TypeExpr::Array(e) => {
            out.push_str("{\n\t");
            match e.as_ref() {
                TypeExpr::Table(fields) if !fields.is_empty() => {
                    let mut inner = String::new();
                    raw_type_expanded(&mut inner, e);
                    out.push_str(&inner.replace('\n', "\n\t"));
                }
                _ => raw_type(out, e),
            }
            out.push_str("\n}");
        }
        _ => raw_type(out, t),
    }
}

/// A lattice number from thousandths.
pub fn milli(count: i64) -> Number {
    Number::Lattice(geom::Milli(count))
}
