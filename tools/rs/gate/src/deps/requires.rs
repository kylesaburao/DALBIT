//! What each `require` in a file can reach, as a set of [`Reach`]es that always holds the module luau-lsp resolves.
//!
//! luau-lsp resolves a require syntactically (Luau's RequireTracer and the Roblox platform's `resolveModule`): from
//! `script`, `game`, a constant string, or a local traced to its `local x = <expr>` initializer, it takes steps that
//! each push a literal name (`.Name`, `["Name"]`, `:WaitForChild("Name")`, `:FindFirstChild("Name")`,
//! `:GetService("Name")`), pop one (`.Parent`), or jump to a named ancestor (`:FindFirstAncestor("Name")`); a group
//! or a `::` cast passes its operand through; anything else (a computed index, another call, an operator) resolves to
//! nothing. So the module reached is named by the expression's last step, or, when that step is `.Parent` or a bare
//! `script`, is the file itself or an ancestor ([`Reach::Ancestors`]). This module reads that last step from the
//! tokens; where it can't be sure (a local declared second in a list, an escape it can't read) it answers
//! [`Reach::Wide`], every module named anywhere in the file, which holds the true target by the same argument.

use std::collections::{BTreeMap, BTreeSet};

use super::strings::{Literal, literal};
use crate::lex::{Kind, Token};

/// The methods whose constant first argument names the instance reached.
pub const FIND_METHODS: [&str; 4] = ["WaitForChild", "FindFirstChild", "FindFirstAncestor", "GetService"];
/// The global a require call names.
const REQUIRE: &str = "require";
/// The global that is the file's own instance.
const SCRIPT: &str = "script";
/// The global that is the data model (never a module itself).
const GAME: &str = "game";
/// The step that pops a name.
const PARENT: &str = "Parent";
/// The keywords of a local declaration.
const LOCAL: &str = "local";
const FUNCTION: &str = "function";

/// A set of modules one require can reach.
#[derive(Debug, Clone, PartialEq, Eq, PartialOrd, Ord)]
pub enum Reach {
    /// Any module whose instance has this name.
    Named(String),
    /// A string require: the path as written.
    Path(String),
    /// The file's own instance or one of its ancestors, or anything named in the file.
    Ancestors,
    /// Any module named by a name or constant string anywhere in the file.
    Wide,
}

/// The last step of a chain.
#[derive(Debug, Clone, PartialEq, Eq)]
enum Step {
    Named(String),
    Up,
    Nothing,
    Local(String),
    StringRequire(String),
    Wide,
}

/// A local's declaration: its initializer's token index when it is a list's first name, or `None` when it is a later
/// name of a list with values (the resolver then widens).
type Decls = BTreeMap<String, Vec<Option<usize>>>;

/// The index just past the bracket that closes the one at `i`.
fn skip_balanced(toks: &[Token], mut i: usize) -> usize {
    let mut depth: i64 = 0;
    while i < toks.len() {
        let t = &toks[i];
        if t.kind == Kind::Other && matches!(t.text.as_str(), "(" | "[" | "{") {
            depth += 1;
        } else if t.kind == Kind::Other && matches!(t.text.as_str(), ")" | "]" | "}") {
            depth -= 1;
            if depth == 0 {
                return i + 1;
            }
        }
        i += 1;
    }
    i
}

/// The step a constant string argument or index gives.
fn named(token: Option<&Token>) -> Step {
    match token.and_then(literal) {
        Some(Literal::Const(name)) => Step::Named(name),
        Some(Literal::Bad) => Step::Wide,
        Some(Literal::Interp) | None => Step::Nothing,
    }
}

/// The last step of the chain starting at `i`.
fn chain(toks: &[Token], mut i: usize) -> Step {
    let Some(first) = toks.get(i) else { return Step::Nothing };
    let mut step = match first.kind {
        Kind::Name if first.text == SCRIPT => Step::Up,
        Kind::Name if first.text == GAME => Step::Nothing,
        Kind::Name => Step::Local(first.text.clone()),
        Kind::Other if first.text == "(" => {
            let inner = chain(toks, i + 1);
            i = skip_balanced(toks, i) - 1;
            inner
        }
        Kind::Str | Kind::Long => match literal(first) {
            Some(Literal::Const(path)) => Step::StringRequire(path),
            Some(Literal::Bad) => Step::Wide,
            _ => Step::Nothing,
        },
        Kind::Other => return Step::Nothing,
    };
    i += 1;
    while let Some(t) = toks.get(i) {
        let next = toks.get(i + 1);
        if t.is_op(".") && next.is_some_and(|n| n.kind == Kind::Name) {
            let name = &toks[i + 1].text;
            step = if name == PARENT {
                Step::Up
            } else {
                Step::Named(name.clone())
            };
            i += 2;
        } else if t.is_op("[") {
            let end = skip_balanced(toks, i);
            let inner = toks.get(i + 1..end.saturating_sub(1)).unwrap_or_default();
            step = if inner.len() == 1 {
                named(inner.first())
            } else {
                Step::Nothing
            };
            i = end;
        } else if t.is_op(":") && next.is_some_and(|n| n.kind == Kind::Name) {
            let method = toks[i + 1].text.clone();
            i += 2;
            let first_arg = match toks.get(i) {
                Some(a) if a.is_op("(") => {
                    let end = skip_balanced(toks, i);
                    let arg = toks.get(i + 1).filter(|_| i + 1 < end.saturating_sub(1));
                    i = end;
                    arg
                }
                Some(a) if matches!(a.kind, Kind::Str | Kind::Long) => {
                    i += 1;
                    Some(a)
                }
                Some(a) if a.is_op("{") => {
                    i = skip_balanced(toks, i);
                    None
                }
                _ => None,
            };
            step = if FIND_METHODS.contains(&method.as_str()) {
                named(first_arg)
            } else {
                Step::Nothing
            };
        } else if t.is_op("(") || t.is_op("{") {
            i = skip_balanced(toks, i);
            step = Step::Nothing;
        } else if matches!(t.kind, Kind::Str | Kind::Long) {
            i += 1;
            step = Step::Nothing;
        } else {
            break;
        }
    }
    step
}

/// The index after a type annotation starting at `i` (just past the `:`): the next `,` or `=` outside brackets.
fn skip_type(toks: &[Token], mut i: usize) -> usize {
    let mut depth: i64 = 0;
    while let Some(t) = toks.get(i) {
        if t.kind == Kind::Other {
            match t.text.as_str() {
                "(" | "[" | "{" | "<" => depth += 1,
                ")" | "]" | "}" | ">" => depth -= 1,
                "," | "=" if depth == 0 => return i,
                _ => {}
            }
        }
        if depth < 0 || (depth == 0 && t.is(Kind::Name, LOCAL)) {
            return i;
        }
        i += 1;
    }
    i
}

/// Every `local` declaration with values: each name's initializer (see [`Decls`]).
fn declarations(toks: &[Token]) -> Decls {
    let mut decls = Decls::new();
    for (i, t) in toks.iter().enumerate() {
        if !t.is(Kind::Name, LOCAL)
            || toks
                .get(i + 1)
                .is_none_or(|n| n.kind != Kind::Name || n.text == FUNCTION)
        {
            continue;
        }
        let mut names = Vec::new();
        let mut j = i + 1;
        while let Some(name) = toks.get(j).filter(|n| n.kind == Kind::Name) {
            names.push(name.text.clone());
            j += 1;
            if toks.get(j).is_some_and(|c| c.is_op(":")) {
                j = skip_type(toks, j + 1);
            }
            if toks.get(j).is_some_and(|c| c.is_op(",")) {
                j += 1;
            } else {
                break;
            }
        }
        if toks.get(j).is_some_and(|e| e.is_op("=")) {
            for (k, name) in names.into_iter().enumerate() {
                decls.entry(name).or_default().push((k == 0).then_some(j + 1));
            }
        }
    }
    decls
}

/// The reaches of the expression starting at `i`, tracing locals through their initializers.
fn reaches_at(toks: &[Token], decls: &Decls, i: usize, seen: &mut BTreeSet<String>, out: &mut BTreeSet<Reach>) {
    match chain(toks, i) {
        Step::Named(name) => {
            out.insert(Reach::Named(name));
        }
        Step::StringRequire(path) => {
            out.insert(Reach::Path(path));
        }
        Step::Up => {
            out.insert(Reach::Ancestors);
        }
        Step::Wide => {
            out.insert(Reach::Wide);
        }
        Step::Nothing => {}
        Step::Local(name) => {
            if !seen.insert(name.clone()) {
                return;
            }
            for init in decls.get(&name).into_iter().flatten() {
                match init {
                    Some(start) => reaches_at(toks, decls, *start, seen, out),
                    None => {
                        out.insert(Reach::Wide);
                    }
                }
            }
        }
    }
}

/// What the file's requires can reach.
pub fn requires(toks: &[Token]) -> BTreeSet<Reach> {
    let decls = declarations(toks);
    let mut out = BTreeSet::new();
    for (i, t) in toks.iter().enumerate() {
        if !t.is(Kind::Name, REQUIRE) || (i > 0 && (toks[i - 1].is_op(".") || toks[i - 1].is_op(":"))) {
            continue;
        }
        let start = match toks.get(i + 1) {
            Some(n) if n.is_op("(") => i + 2,
            Some(n) if matches!(n.kind, Kind::Str | Kind::Long) => i + 1,
            _ => continue,
        };
        reaches_at(toks, &decls, start, &mut BTreeSet::new(), &mut out);
    }
    out
}

/// Every name and constant string in the file: the names [`Reach::Wide`] stands for.
pub fn all_names(toks: &[Token]) -> BTreeSet<String> {
    toks.iter()
        .filter_map(|t| match t.kind {
            Kind::Name => Some(t.text.clone()),
            Kind::Str | Kind::Long => match literal(t) {
                Some(Literal::Const(text)) => Some(text),
                _ => None,
            },
            Kind::Other => None,
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::lex::tokens;

    fn reach(src: &str) -> Vec<Reach> {
        requires(&tokens(src)).into_iter().collect()
    }

    fn named(n: &str) -> Reach {
        Reach::Named(n.into())
    }

    #[test]
    fn last_step_names_the_module() {
        assert_eq!(
            reach("local K = require(game.ReplicatedStorage.Shared.Kit)"),
            vec![named("Kit")]
        );
        assert_eq!(reach("require(script.Parent:WaitForChild(\"B\", 5))"), vec![named("B")]);
        assert_eq!(reach("require(x:FindFirstAncestor('Root'))"), vec![named("Root")]);
        assert_eq!(reach("require(script.Parent:WaitForChild(NAMES.B))"), vec![]);
        assert_eq!(reach("require((script.Parent.B :: ModuleScript))"), vec![named("B")]);
        assert_eq!(reach("require(x[\"C\"])"), vec![named("C")]);
        assert_eq!(reach("require(script.Parent)"), vec![Reach::Ancestors]);
        assert_eq!(reach("require(\"./A/B\")"), vec![Reach::Path("./A/B".into())]);
        assert_eq!(reach("require \"./B\""), vec![Reach::Path("./B".into())]);
        assert_eq!(reach("x.require(script.B)"), vec![]);
    }

    #[test]
    fn locals_are_traced() {
        let src = "local S: Instance = script.Parent\nlocal M = S.B\nlocal v = require(M)\nlocal a, T = 1, script\nrequire(T)";
        assert_eq!(reach(src), vec![named("B"), Reach::Wide]);
        assert_eq!(reach("local function f(m) return require(m) end"), vec![]);
        assert_eq!(
            reach("local m = script.Parent.B :: ModuleScript\nrequire(m)"),
            vec![named("B")]
        );
    }
}
