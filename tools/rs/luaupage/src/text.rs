//! The text pieces of StyLua's format for the repo's `stylua.toml` (`column_width = 120`, tabs counted as
//! `indent_width = 4` columns, `quote_style = "AutoPreferDouble"`): string literals, keys, names, and the line limits a
//! table stays inline under.
//!
//! StyLua 2.6 measures a line in bytes of UTF-8 (a Hangul syllable is 3 columns), a leading tab as 4. Whether a table it
//! is given on one line stays there depends on where the table sits; the limits below were measured with `stylua`
//! against inline tables of every context the writer emits (the crate's `stylua` test sweeps each one two columns
//! either side). A table whose `{` is followed by a line break stays expanded whatever its width, so the writer's
//! always-expanded tables (a map, a list holding a table) are stable at any size.

/// `stylua.toml`'s `column_width`.
pub const COLUMN_WIDTH: usize = 120;
/// `stylua.toml`'s `indent_width`: the columns a tab counts for.
pub const INDENT_WIDTH: usize = 4;
/// The widest line, trailing comma included, on which a keyed field's table (`k = { ... },`, `["k"] = { ... },`) or a
/// keyed field's join call (`k = join({ ... }),`) stays inline.
pub const LIMIT_KEYED: usize = COLUMN_WIDTH + 1;
/// The widest line, trailing comma included, on which a list entry's table (`{ ... },`) stays inline.
pub const LIMIT_ITEM: usize = COLUMN_WIDTH;
/// The widest `return { ... }` line that stays inline.
pub const LIMIT_RETURN: usize = COLUMN_WIDTH + 1;
/// The widest `local x = { ... }` or `local x: T = { ... }` line that stays inline. Past it the writer expands the
/// value, where StyLua, given the value on one line, may hang it on the next line (`local x: T =`, then the value one
/// tab in); both are stable.
pub const LIMIT_LOCAL: usize = COLUMN_WIDTH;
/// The widest `export type T = { ... }` line that stays inline. Past it the writer expands the type, where StyLua may
/// hang it ([`crate::types`]' doc); both are stable.
pub const LIMIT_TYPE_EXPORT: usize = COLUMN_WIDTH;
/// The widest type field line (`k: { ... },`, `[string]: { ... }?,`), trailing comma included, that stays inline.
pub const LIMIT_TYPE_FIELD: usize = COLUMN_WIDTH + 2;

/// Luau's reserved words, and the contextual ones the Python writer brackets too (`seoul_plan_luau.RESERVED`): a key
/// that is one of these is written `["key"]`.
pub const RESERVED: [&str; 25] = [
    "and", "break", "do", "else", "elseif", "end", "false", "for", "function", "if", "in", "local", "nil", "not", "or",
    "repeat", "return", "then", "true", "until", "while", "continue", "export", "type", "typeof",
];

/// The double quote.
const DOUBLE: char = '"';
/// The single quote.
const SINGLE: char = '\'';
/// Below this code point a character is a control character, written as a decimal escape.
const CONTROL: u32 = 0x20;
/// A decimal escape's digits when the next character is a digit (`\0012` can't be read as `\12`).
const PADDED_ESCAPE_DIGITS: usize = 3;

/// Whether `s` is a Luau name: a letter or `_`, then letters, digits or `_`.
#[must_use]
pub fn is_name(s: &str) -> bool {
    let mut bytes = s.bytes();
    matches!(bytes.next(), Some(b) if b.is_ascii_alphabetic() || b == b'_')
        && bytes.all(|b| b.is_ascii_alphanumeric() || b == b'_')
}

/// Whether `s` can be written as a bare key or local name: a name that isn't [`RESERVED`].
#[must_use]
pub fn is_bare(s: &str) -> bool {
    is_name(s) && !RESERVED.contains(&s)
}

/// Appends `s` as a string literal in StyLua's AutoPreferDouble style: double quotes, unless `s` holds more double
/// quotes than single ones, then single quotes; the chosen quote, backslash, line feed, carriage return and tab are
/// escaped, and other control characters written as decimal escapes (three digits when a digit follows).
pub fn push_string(out: &mut String, s: &str) {
    let doubles = s.matches(DOUBLE).count();
    let singles = s.matches(SINGLE).count();
    let quote = if doubles > singles { SINGLE } else { DOUBLE };
    out.push(quote);
    let mut chars = s.chars().peekable();
    while let Some(c) = chars.next() {
        match c {
            '\\' => out.push_str("\\\\"),
            '\n' => out.push_str("\\n"),
            '\r' => out.push_str("\\r"),
            '\t' => out.push_str("\\t"),
            c if c == quote => {
                out.push('\\');
                out.push(c);
            }
            c if u32::from(c) < CONTROL => {
                let code = u32::from(c);
                let pad = if chars.peek().is_some_and(char::is_ascii_digit) {
                    PADDED_ESCAPE_DIGITS
                } else {
                    0
                };
                out.push('\\');
                out.push_str(&format!("{code:0pad$}"));
            }
            c => out.push(c),
        }
    }
    out.push(quote);
}

/// Appends a map key: bare when [`is_bare`], else `["key"]`.
pub fn push_key(out: &mut String, key: &str) {
    if is_bare(key) {
        out.push_str(key);
    } else {
        out.push('[');
        push_string(out, key);
        out.push(']');
    }
}

/// The bytes of `s` as the Python writers quote it (`seoul_plan_luau.lua_string`), the text StyLua measures (module
/// doc).
#[must_use]
pub fn python_string_len(s: &str) -> usize {
    let quotes = 2;
    quotes
        + s.chars()
            .map(|c| match c {
                '\\' | '"' | '\n' | '\r' | '\t' => 2,
                c if u32::from(c) < CONTROL => 1 + u32::from(c).to_string().len(),
                c => c.len_utf8(),
            })
            .sum::<usize>()
}

/// Appends `s` as a string literal ([`push_string`]) and returns how many bytes longer the Python's text of it is, or
/// 0 when it isn't longer: a control character's escape padded before a digit (`\0019`, where the Python's `\19` would
/// read as another character) is measured as written, so StyLua finds the line no wider than measured.
pub(crate) fn push_string_measured(out: &mut String, s: &str) -> isize {
    let before = out.len();
    push_string(out, s);
    (signed(python_string_len(s)) - signed(out.len() - before)).max(0)
}

/// Appends a key ([`push_key`]) and returns how many bytes longer the Python's text of it is.
pub(crate) fn push_key_measured(out: &mut String, key: &str) -> isize {
    if is_bare(key) {
        out.push_str(key);
        return 0;
    }
    out.push('[');
    let extra = push_string_measured(out, key);
    out.push(']');
    extra
}

/// A byte count as a signed width difference.
fn signed(n: usize) -> isize {
    isize::try_from(n).unwrap_or(isize::MAX)
}

/// Whether a line at `depth` with `bytes` of text after its tabs, `extra` more bytes in the Python's text and `suffix`
/// bytes after it fits `limit` (module doc).
#[must_use]
pub fn fits(depth: usize, bytes: usize, extra: isize, suffix: usize, limit: usize) -> bool {
    signed(width(depth, bytes) + suffix) + extra <= signed(limit)
}

/// Appends `depth` tabs.
pub fn push_indent(out: &mut String, depth: usize) {
    for _ in 0..depth {
        out.push('\t');
    }
}

/// The width StyLua gives a line at `depth` whose text after its tabs is `bytes` long.
#[must_use]
pub fn width(depth: usize, bytes: usize) -> usize {
    depth * INDENT_WIDTH + bytes
}
