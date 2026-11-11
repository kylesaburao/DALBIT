//! CPython's `shlex.split` (POSIX mode, no comments) and `shlex.quote`.

/// `shlex`'s whitespace.
const WHITESPACE: [char; 4] = [' ', '\t', '\r', '\n'];
/// `shlex`'s quote characters.
const QUOTES: [char; 2] = ['\'', '"'];
/// `shlex`'s escape character.
const ESCAPE: char = '\\';
/// The one quote an escape works inside (`shlex.escapedquotes`).
const ESCAPED_QUOTE: char = '"';
/// `shlex.quote`'s answer for an empty string.
const EMPTY_QUOTED: &str = "''";
/// A single quote inside `shlex.quote`'s quoting.
const QUOTE_INSIDE: &str = "'\"'\"'";
/// The punctuation `shlex.quote` leaves unquoted besides ASCII letters, digits and `_`.
const SAFE_PUNCTUATION: &str = "@%+=:,./-";

/// Why `shlex.split` raised ValueError.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum ShlexError {
    /// A quote was never closed.
    NoClosingQuotation,
    /// The text ended on an escape.
    NoEscapedCharacter,
}

/// The lexer's state (`shlex.state`).
#[derive(Clone, Copy, PartialEq, Eq)]
enum State {
    Whitespace,
    Word,
    Quote(char),
    Escape,
}

/// `shlex.split(text)`.
pub fn split(text: &str) -> Result<Vec<String>, ShlexError> {
    let mut chars = text.chars();
    let mut tokens = Vec::new();
    let mut state = State::Whitespace;
    loop {
        let mut token = String::new();
        let mut quoted = false;
        let mut escaped_state = State::Word;
        let mut ended = false;
        loop {
            let next = chars.next();
            match state {
                State::Whitespace => match next {
                    None => {
                        ended = true;
                        break;
                    }
                    Some(c) if WHITESPACE.contains(&c) => {
                        if !token.is_empty() || quoted {
                            break;
                        }
                    }
                    Some(ESCAPE) => {
                        escaped_state = State::Word;
                        state = State::Escape;
                    }
                    Some(c) if QUOTES.contains(&c) => state = State::Quote(c),
                    Some(c) => {
                        token.push(c);
                        state = State::Word;
                    }
                },
                State::Quote(q) => {
                    quoted = true;
                    match next {
                        None => return Err(ShlexError::NoClosingQuotation),
                        Some(c) if c == q => state = State::Word,
                        Some(ESCAPE) if q == ESCAPED_QUOTE => {
                            escaped_state = state;
                            state = State::Escape;
                        }
                        Some(c) => token.push(c),
                    }
                }
                State::Escape => {
                    let Some(c) = next else {
                        return Err(ShlexError::NoEscapedCharacter);
                    };
                    if let State::Quote(q) = escaped_state
                        && c != ESCAPE
                        && c != q
                    {
                        token.push(ESCAPE);
                    }
                    token.push(c);
                    state = escaped_state;
                }
                State::Word => match next {
                    None => {
                        ended = true;
                        break;
                    }
                    Some(c) if WHITESPACE.contains(&c) => {
                        state = State::Whitespace;
                        if !token.is_empty() || quoted {
                            break;
                        }
                    }
                    Some(c) if QUOTES.contains(&c) => state = State::Quote(c),
                    Some(ESCAPE) => {
                        escaped_state = State::Word;
                        state = State::Escape;
                    }
                    Some(c) => token.push(c),
                },
            }
        }
        if quoted || !token.is_empty() {
            tokens.push(token);
        }
        if ended {
            return Ok(tokens);
        }
    }
}

/// `shlex.quote(text)`.
pub fn quote(text: &str) -> String {
    if text.is_empty() {
        return EMPTY_QUOTED.to_owned();
    }
    let safe = |c: char| c.is_ascii_alphanumeric() || c == '_' || SAFE_PUNCTUATION.contains(c);
    if text.chars().all(safe) {
        text.to_owned()
    } else {
        format!("'{}'", text.replace('\'', QUOTE_INSIDE))
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Values from CPython 3.9's shlex.
    #[test]
    fn matches_python() {
        assert_eq!(
            split("a 'b c' \"d\\\"e\" f\\ g ''").unwrap(),
            ["a", "b c", "d\"e", "f g", ""]
        );
        assert_eq!(split("\"$(cat x)\" \"a\\$b\"").unwrap(), ["$(cat x)", "a\\$b"]);
        assert_eq!(split("a#b # c").unwrap(), ["a#b", "#", "c"]);
        assert_eq!(split("x'y'z").unwrap(), ["xyz"]);
        assert_eq!(split("'open"), Err(ShlexError::NoClosingQuotation));
        assert_eq!(split("end\\"), Err(ShlexError::NoEscapedCharacter));
        assert_eq!(split("").unwrap(), Vec::<String>::new());
        assert_eq!(quote(""), "''");
        assert_eq!(quote("a/b.luau"), "a/b.luau");
        assert_eq!(quote("it's"), "'it'\"'\"'s'");
    }
}
