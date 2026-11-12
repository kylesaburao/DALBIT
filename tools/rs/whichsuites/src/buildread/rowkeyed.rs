//! A Kit block a build file indexes by a Seoul row's value ([`super::ROW_KEYED_READS`]): whether a whole mention of the
//! block (`Kit.A` with no key after it) has that read's shape ([`shape`]), and the keys it names besides.
//!
//! The shapes, in code with its comments and strings emptied:
//! - `ROW_INDEXER(<chain>Kit.A, <key>)`, the indexer's `t[k]`;
//! - `local X = <chain>Kit.A`, where every other use of `X` is `X.Key` (it names `A.Key`), `X[<key>]`, or a cast of
//!   `X` so indexed (`((X :: T) :: U)[<key>]`).
//!
//! Anything else (the block iterated, passed whole, indexed by another expression, or a local that does any of
//! these) isn't the shape, and the mention reads all of A.

use crate::error::Error;
use crate::patterns::Patterns;
use crate::py::re::{compile, group, is_word};

use super::ROW_INDEXER;

/// What a use of the local may be followed by: a key (`.Key`, group 1).
const KEY_AFTER: &str = r"^\s*\.\s*([A-Za-z_]\w*)";
/// A cast's operator after the local.
const CAST: &str = "::";

/// Where a chain such as `kit.Kit.A` starts, from its `Kit` at `at`.
fn chain_start(code: &str, at: usize) -> usize {
    code[..at]
        .char_indices()
        .rev()
        .take_while(|&(_, c)| is_word(c) || c == '.')
        .last()
        .map_or(at, |(i, _)| i)
}

/// Whether `after` (the text past an index's target) opens with `[<key>]`.
fn indexed_by(after: &str, key: &str) -> Result<bool, Error> {
    let index = compile(&format!(r"^\s*\[\s*{}\s*\]", regex::escape(key))).map_err(Error::Pattern)?;
    Ok(index.is_match(after))
}

/// The text past a cast nest the local opens: `opened` `(` before it, closed in order past it (the casts' types may
/// hold brackets of their own). None when they don't close as a nest.
fn past_casts(after: &str, opened: usize) -> Option<&str> {
    if !after.trim_start().starts_with(CAST) {
        return None;
    }
    let mut depth = opened;
    let mut inner: Vec<char> = Vec::new();
    for (i, c) in after.char_indices() {
        match c {
            '(' | '{' | '[' => inner.push(c),
            ')' if inner.is_empty() => {
                depth -= 1;
                if depth == 0 {
                    return Some(&after[i + 1..]);
                }
            }
            ')' | '}' | ']' => {
                let open = match c {
                    ')' => '(',
                    '}' => '{',
                    _ => '[',
                };
                if inner.pop() != Some(open) {
                    return None;
                }
            }
            _ => {}
        }
    }
    None
}

/// The keys the alias names when every use of it (past its declaration) is a key, an index by `key` or a cast so
/// indexed; None at the first other use.
fn alias_uses(code: &str, alias: &str, declared: (usize, usize), key: &str) -> Result<Option<Vec<String>>, Error> {
    let uses = compile(&format!(r"\b{}\b", regex::escape(alias))).map_err(Error::Pattern)?;
    let key_after = compile(KEY_AFTER).map_err(Error::Pattern)?;
    let mut named = Vec::new();
    let mut declaration_seen = false;
    for m in uses.find_iter(code) {
        if code[..m.start()].ends_with('.') {
            continue;
        }
        if !declaration_seen && (declared.0..declared.1).contains(&m.start()) {
            declaration_seen = true;
            continue;
        }
        let after = &code[m.end()..];
        if let Some(found) = key_after.captures(after) {
            named.push(group(&found, 1).to_owned());
            continue;
        }
        if indexed_by(after, key)? {
            continue;
        }
        let opened = code[..m.start()]
            .trim_end()
            .chars()
            .rev()
            .take_while(|&c| c == '(' || c.is_whitespace());
        let opened = opened.filter(|&c| c == '(').count();
        match (opened > 0).then(|| past_casts(after, opened)).flatten() {
            Some(rest) if indexed_by(rest, key)? => {}
            _ => return Ok(None),
        }
    }
    Ok(Some(named))
}

/// Whether the whole mention of `block` at `at` (its `Kit.A`, from `Kit` to the block's end) in `code` is a row-keyed
/// read indexed by `key`: Some(the keys of the block it names besides) when it is, None when it isn't.
pub fn shape(
    p: &Patterns,
    code: &str,
    at: (usize, usize),
    block: &str,
    key: &str,
) -> Result<Option<Vec<String>>, Error> {
    let start = chain_start(code, at.0);
    let before = code[..start].trim_end();
    if let Some(call) = before.strip_suffix('(')
        && call.trim_end().ends_with(ROW_INDEXER)
        && !call.trim_end()[..call.trim_end().len() - ROW_INDEXER.len()].ends_with(is_word)
    {
        let rest = compile(&format!(r"^\s*,\s*{}\s*\)", regex::escape(key))).map_err(Error::Pattern)?;
        return Ok(rest.is_match(&code[at.1..]).then(Vec::new));
    }
    let line_start = code[..at.0].rfind('\n').map_or(0, |n| n + 1);
    let line_end = code[at.1..].find('\n').map_or(code.len(), |n| at.1 + n);
    let Some(alias) = p.kit_alias.captures(&code[line_start..line_end]) else {
        return Ok(None);
    };
    if group(&alias, 2) != format!(".{block}") {
        return Ok(None);
    }
    alias_uses(code, group(&alias, 1), (line_start, line_end), key)
}

#[cfg(test)]
mod tests {
    #![allow(clippy::unwrap_used)]

    use super::shape;
    use crate::patterns::Patterns;

    /// The shape of the first `Kit.Display` mention in `code`.
    fn of(code: &str, key: &str) -> Option<Vec<String>> {
        let p = Patterns::new().unwrap();
        let at = code.find("Kit.Display").unwrap();
        shape(&p, code, (at, at + "Kit.Display".len()), "Display", key).unwrap()
    }

    #[test]
    fn an_alias_read_by_keys_and_the_row_key_is_the_shape() {
        let code = "local function setFont(kit, label, font)\n\tlocal Disp = kit.Kit.Display\n\
                    \tlocal family = ((Disp :: unknown) :: { [string]: unknown })[font]\n\
                    \tlocal w = Enum.FontWeight:FromName(Disp.LabelFontWeight)\n\tlocal again = Disp[font]\nend\n";
        assert_eq!(of(code, "font"), Some(vec!["LabelFontWeight".to_owned()]));
    }

    #[test]
    fn the_indexer_with_the_row_key_is_the_shape() {
        let code = "if type(lookup(kit.Kit.Display, row.font)) ~= \"string\" then\n";
        assert_eq!(of(code, "row.font"), Some(Vec::new()));
        assert_eq!(of(code, "font"), None, "another key expression");
        assert_eq!(
            of("mylookup(kit.Kit.Display, row.font)", "row.font"),
            None,
            "another function"
        );
    }

    #[test]
    fn an_alias_iterated_passed_or_indexed_by_another_key_is_not() {
        for use_ in [
            "for k, v in Disp do end",
            "for k, v in pairs(Disp) do end",
            "print(Disp)",
            "local t = Disp[other]",
            "local t = (Disp :: any)[other]",
            "local t = (Disp :: any)",
            "Disp:method()",
        ] {
            let code = format!("local Disp = kit.Kit.Display\nlocal x = Disp[font]\n{use_}\n");
            assert_eq!(of(&code, "font"), None, "{use_}");
        }
        assert_eq!(of("print(kit.Kit.Display)\n", "font"), None, "a bare mention");
    }
}
