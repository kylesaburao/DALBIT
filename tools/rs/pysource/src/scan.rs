//! A Python file's top-level assignments: its logical lines (a statement continues over newlines inside brackets and
//! after a backslash, and a string, triple-quoted ones included, hides its brackets, quotes and `#`), the ones that
//! start at column 0, split at their first top-level `=` into targets (an annotated one's name before its `:`) and
//! expression.

/// One top-level assignment (or augmented assignment) statement.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Statement {
    /// Its first line, from 1.
    pub line: usize,
    /// The names assigned, in order (`A, B = ...` gives two).
    pub targets: Vec<String>,
    /// The expression after the `=`, comments dropped and newlines as spaces.
    pub expr: String,
    /// The statement's source text, every physical line of it as written.
    pub text: String,
    /// An augmented assignment (`A += ...`): its value is only known when Python runs.
    pub augmented: bool,
}

/// The characters that make a following `=` part of another operator (`==`, `<=`, `+=`, ...).
const OPERATOR_BEFORE_EQ: &str = "=<>!:";
/// Starts an assignment's annotation (`NAME: T = ...`).
const ANNOTATION: char = ':';
/// The characters that make a following `=` an augmented assignment.
const AUGMENTING: &str = "+-*/%&|^@";

/// A logical line's span in the text and its code (comments dropped, newlines in brackets as spaces).
struct Logical {
    start: usize,
    end: usize,
    code: String,
}

/// The file's top-level assignment statements, in file order.
pub fn statements(text: &str) -> Vec<Statement> {
    logical_lines(text)
        .into_iter()
        .filter_map(|l| assignment(text, &l))
        .collect()
}

/// Every logical line of the text.
fn logical_lines(text: &str) -> Vec<Logical> {
    let mut out = Vec::new();
    let mut start = 0;
    let mut code = String::new();
    let mut depth = 0usize;
    let mut chars = text.char_indices().peekable();
    while let Some((i, c)) = chars.next() {
        match c {
            '#' => while chars.next_if(|&(_, n)| n != '\n').is_some() {},
            '"' | '\'' => {
                let rest = &text[i..];
                let triple: String = std::iter::repeat_n(c, 3).collect();
                let end = string_end(rest, c, rest.starts_with(&triple));
                code.push_str(&rest[..end]);
                while chars.next_if(|&(j, _)| j < i + end).is_some() {}
            }
            '\\' if chars.peek().is_some_and(|&(_, n)| n == '\n') => {
                chars.next();
                code.push(' ');
            }
            '\n' if depth == 0 => {
                out.push(Logical {
                    start,
                    end: i,
                    code: std::mem::take(&mut code),
                });
                start = i + 1;
            }
            '\n' => code.push(' '),
            '(' | '[' | '{' => {
                depth += 1;
                code.push(c);
            }
            ')' | ']' | '}' => {
                depth = depth.saturating_sub(1);
                code.push(c);
            }
            _ => code.push(c),
        }
    }
    out.push(Logical {
        start,
        end: text.len(),
        code,
    });
    out
}

/// The byte length of the string literal at the start of `rest` (opened by `quote`, tripled or not), its closing
/// quotes included; the rest of the text when it never closes.
fn string_end(rest: &str, quote: char, triple: bool) -> usize {
    let open = if triple { 3 } else { 1 };
    let mut it = rest.char_indices().skip(open);
    while let Some((j, c)) = it.next() {
        if c == '\\' {
            it.next();
        } else if c == quote && (!triple || rest[j..].starts_with(&rest[..3])) {
            return j + open;
        } else if c == '\n' && !triple {
            return j;
        }
    }
    rest.len()
}

/// The statement a logical line holds when it starts at column 0 and assigns names.
fn assignment(text: &str, l: &Logical) -> Option<Statement> {
    let raw = &text[l.start..l.end];
    if raw.starts_with(char::is_whitespace) || l.code.trim().is_empty() {
        return None;
    }
    let tops = top_level(&l.code);
    let eq = tops.iter().map(|&(i, _)| i).find(|&i| is_assign_eq(&l.code, i))?;
    let before = l.code[..eq].chars().last();
    let augmented = before.is_some_and(|c| AUGMENTING.contains(c));
    let lhs = if augmented { &l.code[..eq - 1] } else { &l.code[..eq] };
    // An annotated assignment (`NAME: T = ...`) assigns the name before its annotation.
    let lhs = top_level(lhs)
        .into_iter()
        .find(|&(_, c)| c == ANNOTATION)
        .map_or(lhs, |(i, _)| &lhs[..i]);
    let targets: Vec<String> = lhs.split(',').map(|t| t.trim().to_owned()).collect();
    if !targets.iter().all(|t| is_identifier(t)) {
        return None;
    }
    Some(Statement {
        line: text[..l.start].matches('\n').count() + 1,
        targets,
        expr: l.code[eq + 1..].trim().to_owned(),
        text: raw.to_owned(),
        augmented,
    })
}

/// Whether the `=` at byte `i` of `code` is an assignment's (not `==`, `<=`, `>=`, `!=` or `:=`).
fn is_assign_eq(code: &str, i: usize) -> bool {
    if code.as_bytes().get(i) != Some(&b'=') || code.as_bytes().get(i + 1) == Some(&b'=') {
        return false;
    }
    !code[..i].chars().last().is_some_and(|c| OPERATOR_BEFORE_EQ.contains(c))
}

/// The byte positions and characters of `code` that are outside every bracket and string.
pub fn top_level(code: &str) -> Vec<(usize, char)> {
    let mut out = Vec::new();
    let mut depth = 0usize;
    let mut it = code.char_indices();
    while let Some((i, c)) = it.next() {
        match c {
            '"' | '\'' => {
                let rest = &code[i..];
                let triple: String = std::iter::repeat_n(c, 3).collect();
                let end = string_end(rest, c, rest.starts_with(&triple));
                while it.clone().next().is_some_and(|(j, _)| j < i + end) {
                    it.next();
                }
            }
            '(' | '[' | '{' => depth += 1,
            ')' | ']' | '}' => depth = depth.saturating_sub(1),
            _ if depth == 0 => out.push((i, c)),
            _ => {}
        }
    }
    out
}

/// `code` split at its top-level commas, each part trimmed; a trailing comma adds no empty part.
pub fn split_commas(code: &str) -> Vec<&str> {
    let mut parts = Vec::new();
    let mut start = 0;
    for (i, c) in top_level(code) {
        if c == ',' {
            parts.push(code[start..i].trim());
            start = i + 1;
        }
    }
    let last = code[start..].trim();
    if !last.is_empty() || parts.is_empty() {
        parts.push(last);
    }
    parts
}

/// A Python identifier (ASCII).
fn is_identifier(t: &str) -> bool {
    let mut b = t.bytes();
    b.next().is_some_and(|c| c.is_ascii_alphabetic() || c == b'_') && b.all(|c| c.is_ascii_alphanumeric() || c == b'_')
}

#[cfg(test)]
mod tests {
    use super::*;

    const TEXT: &str = "\"\"\"Doc.\nX = 9 at column 0 inside the docstring\n\"\"\"\nimport math\n\
A = 1.5   # a comment = with an equals\nB, C = 2, 'x # not a comment'\nD = dict(a=1,\n         b=2)  # end\n\
def f(x=1):\n    E = 3\nA += 1\nF = 1 if A == 2 else 3\nG = (1,\n     2)\n";

    #[test]
    fn finds_the_top_level_assignments_only() {
        let s = statements(TEXT);
        let names: Vec<Vec<&str>> = s
            .iter()
            .map(|t| t.targets.iter().map(String::as_str).collect())
            .collect();
        assert_eq!(
            names,
            [vec!["A"], vec!["B", "C"], vec!["D"], vec!["A"], vec!["F"], vec!["G"]]
        );
        assert_eq!(s[0].expr, "1.5");
        assert_eq!(s[0].line, 5);
        assert_eq!(s[1].expr, "2, 'x # not a comment'");
        assert_eq!(s[2].expr, "dict(a=1,          b=2)");
        assert_eq!(s[2].text, "D = dict(a=1,\n         b=2)  # end");
        assert!(s[3].augmented);
        assert_eq!(s[4].expr, "1 if A == 2 else 3");
    }

    #[test]
    fn splits_at_top_level_commas() {
        assert_eq!(split_commas("1, (2, 3), 'a,b',"), ["1", "(2, 3)", "'a,b'"]);
        assert_eq!(split_commas("7"), ["7"]);
    }
}
