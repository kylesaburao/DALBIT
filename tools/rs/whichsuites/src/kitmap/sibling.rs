//! A Kit sibling written as a function Kit calls with itself and Plan (`return function(Kit, Plan)` at column 0, its
//! body one indent in, its closing `end` at column 0), read as the module form the rest of kitmap parses: the opening
//! and closing lines blanked and the body moved out one indent, so its `Kit.<Section>` heads sit at column 0 and every
//! line keeps its number. Any other text is returned as it is.

use std::borrow::Cow;

use super::parse::is_comment_or_blank;

/// How the function form's first code line starts.
const OPENER: &str = "return function";
/// The function form's last code line.
const CLOSER: &str = "end";
/// The one indent the function form's body sits in.
const INDENT: char = '\t';

/// `text` in the module form (see the module comment).
pub fn as_module(text: &str) -> Cow<'_, str> {
    let lines: Vec<&str> = text.split('\n').collect();
    let mut code = lines.iter().enumerate().filter(|(_, line)| !is_comment_or_blank(line));
    let (Some((open, first)), Some((close, last))) = (code.next(), code.next_back()) else {
        return Cow::Borrowed(text);
    };
    if !first.starts_with(OPENER) || last.trim_end() != CLOSER {
        return Cow::Borrowed(text);
    }
    let body = lines.iter().enumerate().map(|(i, line)| {
        if i == open || i == close {
            ""
        } else if i > open && i < close {
            line.strip_prefix(INDENT).unwrap_or(line)
        } else {
            line
        }
    });
    Cow::Owned(body.collect::<Vec<_>>().join("\n"))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_function_form_keeps_its_line_numbers() {
        let text = "-- a\nreturn function(Kit, Plan)\n\tKit.A = {\n\t\tB = 1,\n\t}\nend\n";
        assert_eq!(as_module(text), "-- a\n\nKit.A = {\n\tB = 1,\n}\n\n");
    }

    #[test]
    fn other_text_is_unchanged() {
        let text = "local Kit = {}\nKit.A = 1\nreturn Kit\n";
        assert!(matches!(as_module(text), Cow::Borrowed(_)));
    }
}
