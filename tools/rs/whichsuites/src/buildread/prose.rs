//! Text a build file's scan doesn't read as code ([`super::BuildReads::scan`]), emptied with its delimiters and line
//! breaks kept: a Luau string's text, since Luau code reads Kit only through code, and a Python docstring, which is
//! prose (other Python strings stay: they may be regexes over Kit's text).

/// Opens a Luau comment.
const LUAU_COMMENT: &str = "--";
/// Opens a Python comment.
const PY_COMMENT: char = '#';
/// The header keywords a docstring follows (`def`, `async def`, `class`).
const DOC_HEADERS: [&str; 3] = ["def ", "async def ", "class "];
/// A header's parameter brackets, which may span lines.
const HEADER_OPEN: char = '(';
const HEADER_CLOSE: char = ')';
/// Ends a header.
const HEADER_END: char = ':';
/// A Python string's prefix letters.
const PY_PREFIXES: &str = "rRuUbBfF";
/// A string literal's quotes, and Luau's interpolated string's.
const QUOTES: [char; 2] = ['"', '\''];
const BACKTICK: char = '`';
const ESCAPE: char = '\\';

/// The index of the line break at or after `at` (the text's end when none).
fn line_end(chars: &[char], at: usize) -> usize {
    chars[at..]
        .iter()
        .position(|&c| c == '\n')
        .map_or(chars.len(), |n| at + n)
}

/// Pushes the line breaks of `chars[from..to]`, so an emptied string keeps its lines.
fn keep_lines(out: &mut String, chars: &[char], from: usize, to: usize) {
    out.extend(chars[from..to.min(chars.len())].iter().filter(|&&c| c == '\n'));
}

/// A quoted string's end from `from` (just past its opening `quote`): (the closing quote's index, or the line break's
/// or text's end when it's unclosed; whether it closed).
fn quoted_end(chars: &[char], from: usize, quote: char) -> (usize, bool) {
    let mut j = from;
    while j < chars.len() {
        match chars[j] {
            ESCAPE => j += 2,
            '\n' => return (j, false),
            c if c == quote => return (j, true),
            _ => j += 1,
        }
    }
    (chars.len(), false)
}

/// A Luau long bracket's level when one opens at `at` (`[[` is 0, `[=[` 1, ...).
fn long_open(chars: &[char], at: usize) -> Option<usize> {
    if chars.get(at) != Some(&'[') {
        return None;
    }
    let level = chars[at + 1..].iter().take_while(|&&c| c == '=').count();
    (chars.get(at + 1 + level) == Some(&'[')).then_some(level)
}

/// The index just past the long bracket of `level` that closes after `from` (the text's end when none does).
fn long_close(chars: &[char], from: usize, level: usize) -> usize {
    let mut j = from;
    while j < chars.len() {
        if chars[j] == ']'
            && chars[j + 1..].iter().take(level).all(|&c| c == '=')
            && chars.get(j + 1 + level) == Some(&']')
        {
            return j + 2 + level;
        }
        j += 1;
    }
    chars.len()
}

/// Empties a Luau long string or long comment opening at `at` (its brackets at `level`), keeping its lines; returns the
/// index past it.
fn blank_long(out: &mut String, chars: &[char], at: usize, level: usize) -> usize {
    let end = long_close(chars, at + 2 + level, level);
    keep_lines(out, chars, at, end);
    end
}

/// Empties an interpolated string's text opening at `at`, keeping its `{...}` code; returns the index past it (its line
/// break when unclosed: an interpolated string doesn't span lines).
fn blank_interpolated(out: &mut String, chars: &[char], at: usize) -> usize {
    out.push(BACKTICK);
    let mut j = at + 1;
    while j < chars.len() {
        match chars[j] {
            ESCAPE => {
                keep_lines(out, chars, j, j + 2);
                j += 2;
            }
            BACKTICK => {
                out.push(BACKTICK);
                return j + 1;
            }
            '\n' => return j,
            '{' => {
                let mut depth = 0usize;
                while j < chars.len() && chars[j] != '\n' {
                    let c = chars[j];
                    out.push(c);
                    j += 1;
                    match c {
                        '{' => depth += 1,
                        '}' => {
                            depth -= 1;
                            if depth == 0 {
                                break;
                            }
                        }
                        _ => {}
                    }
                }
            }
            _ => j += 1,
        }
    }
    j
}

/// A Luau file's text with every string literal emptied: `"..."` and `'...'` (to their line's end when unclosed), long
/// strings (`[[...]]`, `[=[...]=]`) and an interpolated string's text, whose `{...}` code is kept. A long comment is
/// emptied too; a line comment is left for the caller's strip.
pub fn blank_luau_strings(text: &str) -> String {
    let chars: Vec<char> = text.chars().collect();
    let mut out = String::with_capacity(text.len());
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if c == '-' && chars.get(i + 1) == Some(&'-') {
            out.push_str(LUAU_COMMENT);
            if let Some(level) = long_open(&chars, i + 2) {
                i = blank_long(&mut out, &chars, i + 2, level);
            } else {
                let end = line_end(&chars, i);
                out.extend(&chars[i + 2..end]);
                i = end;
            }
        } else if QUOTES.contains(&c) {
            let (end, closed) = quoted_end(&chars, i + 1, c);
            out.push(c);
            keep_lines(&mut out, &chars, i + 1, end);
            if closed {
                out.push(c);
                i = end + 1;
            } else {
                i = end;
            }
        } else if c == BACKTICK {
            i = blank_interpolated(&mut out, &chars, i);
        } else if let Some(level) = long_open(&chars, i) {
            out.push_str("[[]]");
            i = blank_long(&mut out, &chars, i, level);
        } else {
            out.push(c);
            i += 1;
        }
    }
    out
}

/// The statement that ends on the last line before `line_start` holding code: (its first line, its last line), each
/// with its comment cut at the first `#` and trimmed; a line whose `)` close a `(` on an earlier line joins it.
fn previous_statement(chars: &[char], line_start: usize) -> Option<(String, String)> {
    let mut end = line_start;
    let mut previous = || loop {
        let stop = end.checked_sub(1)?;
        let start = chars[..stop].iter().rposition(|&c| c == '\n').map_or(0, |n| n + 1);
        end = start;
        let line: String = chars[start..stop].iter().collect();
        let code = line.split(PY_COMMENT).next().unwrap_or_default().trim().to_owned();
        if !code.is_empty() {
            return Some(code);
        }
    };
    let last = previous()?;
    let closes = |line: &str| line.matches(HEADER_CLOSE).count() as isize - line.matches(HEADER_OPEN).count() as isize;
    let mut unclosed = closes(&last);
    let mut first = last.clone();
    while unclosed > 0 {
        let Some(line) = previous() else { break };
        unclosed += closes(&line);
        first = line;
    }
    Some((first, last))
}

/// Whether a triple-quoted string opening at `at` is a docstring: it starts its line (after indentation and a prefix)
/// and is the file's first code or follows a `def` or `class` header (one line or several, ending in `:`).
fn is_docstring(chars: &[char], at: usize) -> bool {
    let line_start = chars[..at].iter().rposition(|&c| c == '\n').map_or(0, |n| n + 1);
    let lead: String = chars[line_start..at].iter().collect();
    let lead = lead.trim_start();
    if lead.chars().count() > 2 || !lead.chars().all(|c| PY_PREFIXES.contains(c)) {
        return false;
    }
    previous_statement(chars, line_start)
        .is_none_or(|(first, last)| last.ends_with(HEADER_END) && DOC_HEADERS.iter().any(|h| first.starts_with(h)))
}

/// Whether three `quote`s start at `at`.
fn is_triple(chars: &[char], at: usize, quote: char) -> bool {
    chars
        .get(at..at + 3)
        .is_some_and(|three| three.iter().all(|&c| c == quote))
}

/// A triple-quoted string's end from `from` (its body's start): (the index of its closing quotes, or the text's end
/// when unclosed; whether it closed).
fn triple_end(chars: &[char], from: usize, quote: char) -> (usize, bool) {
    let mut j = from;
    while j < chars.len() {
        if chars[j] == ESCAPE {
            j += 2;
        } else if is_triple(chars, j, quote) {
            return (j, true);
        } else {
            j += 1;
        }
    }
    (chars.len(), false)
}

/// A Python file's text with each docstring's text emptied (`is_docstring`); every other string and comment is kept.
pub fn blank_docstrings(text: &str) -> String {
    let chars: Vec<char> = text.chars().collect();
    let mut out = String::with_capacity(text.len());
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        if c == PY_COMMENT {
            let end = line_end(&chars, i);
            out.extend(&chars[i..end]);
            i = end;
        } else if QUOTES.contains(&c) && is_triple(&chars, i, c) {
            let (body_end, closed) = triple_end(&chars, i + 3, c);
            let end = if closed { body_end + 3 } else { body_end };
            if is_docstring(&chars, i) {
                out.extend(&chars[i..i + 3]);
                keep_lines(&mut out, &chars, i + 3, body_end);
                out.extend(&chars[body_end..end]);
            } else {
                out.extend(&chars[i..end]);
            }
            i = end;
        } else if QUOTES.contains(&c) {
            let (end, closed) = quoted_end(&chars, i + 1, c);
            let end = if closed { end + 1 } else { end };
            out.extend(&chars[i..end.min(chars.len())]);
            i = end;
        } else {
            out.push(c);
            i += 1;
        }
    }
    out
}

#[cfg(test)]
mod tests {
    use super::{blank_docstrings, blank_luau_strings};

    #[test]
    fn luau_strings_empty_and_interpolations_stay() {
        let code = "local a = \"Kit.Display\" -- 'x'\nfail(`font {row.font} {Disp.LabelFontWeight} Kit.Display`)\n";
        let blanked = blank_luau_strings(code);
        assert_eq!(
            blanked,
            "local a = \"\" -- 'x'\nfail(`{row.font}{Disp.LabelFontWeight}`)\n"
        );
        let long = "local s = [==[Kit.A\n]] still]==] .. Kit.B\n--[[ Kit.C\n]] Kit.D\n";
        assert_eq!(blank_luau_strings(long), "local s = [[]]\n .. Kit.B\n--\n Kit.D\n");
        let unclosed = "x = \"Kit.A\ny = Kit.B\n";
        assert_eq!(blank_luau_strings(unclosed), "x = \"\ny = Kit.B\n");
    }

    #[test]
    fn docstrings_empty_and_other_strings_stay() {
        let code = "\"\"\"Kit.A in the module's docstring.\"\"\"\nX = re.compile(\n    r\"\"\"Kit\\.B\"\"\"\n)\n\
                    def f(a,\n      b) -> str:\n    \"\"\"Kit.C's prose.\n    \"\"\"\n    return \"Kit.D\"  # \"\"\"Kit.E\n";
        let blanked = blank_docstrings(code);
        for (kept, name) in [
            (false, "Kit.A"),
            (true, "Kit\\.B"),
            (false, "Kit.C"),
            (true, "Kit.D"),
            (true, "Kit.E"),
        ] {
            assert_eq!(blanked.contains(name), kept, "{name}: {blanked}");
        }
        assert_eq!(blanked.lines().count(), code.lines().count(), "{blanked}");
    }
}
