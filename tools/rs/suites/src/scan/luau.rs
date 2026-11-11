//! Luau's code apart from its comments and string literals: `--` and `--[==[ ]==]` comments are dropped, each
//! string (`"..."`, `'...'`, `[==[ ]==]`, and the text of a backtick string) becomes `""` in the code and its text a
//! string, and a backtick string's `{...}` fields stay code.

use super::Lexed;

/// A line comment's start.
const COMMENT: &str = "--";
/// A long bracket's opening and closing characters and its level mark.
const LONG_OPEN: char = '[';
const LONG_CLOSE: char = ']';
const LEVEL: char = '=';
/// The quotes of a short string, and an interpolated string's.
const QUOTES: [char; 2] = ['"', '\''];
const BACKTICK: char = '`';
/// An escape, and an interpolated string's field marks.
const ESCAPE: char = '\\';
const FIELD_OPEN: char = '{';
const FIELD_CLOSE: char = '}';
/// What a string leaves in the code.
const EMPTY_STRING: &str = "\"\"";

/// Lexes Luau source.
pub fn lex(text: &str) -> Lexed {
    let chars: Vec<char> = text.chars().collect();
    let mut lexer = Lexer {
        chars: &chars,
        at: 0,
        out: Lexed::default(),
    };
    lexer.code(false);
    lexer.out
}

struct Lexer<'c> {
    chars: &'c [char],
    at: usize,
    out: Lexed,
}

impl Lexer<'_> {
    fn peek(&self, ahead: usize) -> Option<char> {
        self.chars.get(self.at + ahead).copied()
    }

    fn starts_with(&self, s: &str) -> bool {
        s.chars().enumerate().all(|(i, c)| self.peek(i) == Some(c))
    }

    /// The level of a long bracket opening at the cursor (`[`, `=`*n, `[`), if one does.
    fn long_level(&self) -> Option<usize> {
        if self.peek(0) != Some(LONG_OPEN) {
            return None;
        }
        let mut n = 0;
        while self.peek(1 + n) == Some(LEVEL) {
            n += 1;
        }
        (self.peek(1 + n) == Some(LONG_OPEN)).then_some(n)
    }

    /// Skips a long bracket of `level` opening at the cursor; returns its text.
    fn long_bracket(&mut self, level: usize) -> String {
        self.at += level + 2;
        let mut text = String::new();
        while let Some(c) = self.peek(0) {
            if c == LONG_CLOSE
                && (1..=level).all(|i| self.peek(i) == Some(LEVEL))
                && self.peek(level + 1) == Some(LONG_CLOSE)
            {
                self.at += level + 2;
                return text;
            }
            text.push(c);
            self.at += 1;
        }
        text
    }

    /// Code up to the end, or (in a field) up to the `}` that closes it.
    fn code(&mut self, in_field: bool) {
        let mut depth = 0usize;
        while let Some(c) = self.peek(0) {
            if self.starts_with(COMMENT) {
                self.at += COMMENT.len();
                if let Some(level) = self.long_level() {
                    self.long_bracket(level);
                } else {
                    while self.peek(0).is_some_and(|c| c != '\n') {
                        self.at += 1;
                    }
                }
            } else if let Some(level) = self.long_level() {
                let text = self.long_bracket(level);
                self.string(text);
            } else if QUOTES.contains(&c) {
                self.at += 1;
                let text = self.short_string(c);
                self.string(text);
            } else if c == BACKTICK {
                self.at += 1;
                self.interpolated();
            } else if in_field && c == FIELD_CLOSE && depth == 0 {
                return;
            } else {
                if c == FIELD_OPEN {
                    depth += 1;
                } else if c == FIELD_CLOSE {
                    depth = depth.saturating_sub(1);
                }
                self.out.code.push(c);
                self.at += 1;
            }
        }
    }

    fn string(&mut self, text: String) {
        self.out.code.push_str(EMPTY_STRING);
        self.out.strings.push(text);
    }

    /// A short string's text after its opening `quote`, to its closing quote or the line's end.
    fn short_string(&mut self, quote: char) -> String {
        let mut text = String::new();
        while let Some(c) = self.peek(0) {
            self.at += 1;
            if c == quote || c == '\n' {
                break;
            }
            text.push(c);
            if c == ESCAPE
                && let Some(next) = self.peek(0)
            {
                text.push(next);
                self.at += 1;
            }
        }
        text
    }

    /// A backtick string after its opening backtick: its text is a string, each `{...}` field code.
    fn interpolated(&mut self) {
        let mut text = String::new();
        while let Some(c) = self.peek(0) {
            self.at += 1;
            match c {
                BACKTICK => break,
                ESCAPE => {
                    text.push(c);
                    if let Some(next) = self.peek(0) {
                        text.push(next);
                        self.at += 1;
                    }
                }
                FIELD_OPEN => {
                    self.out.code.push(' ');
                    self.code(true);
                    self.out.code.push(' ');
                    self.at += 1;
                }
                _ => text.push(c),
            }
        }
        self.string(text);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn comments_and_strings_leave_the_code() {
        let lexed = lex("local a = \"os.clock()\" -- tick()\n--[==[ os.time() ]==] local b = [[x]] .. 'y\\'z'\nf()");
        assert_eq!(lexed.code, "local a = \"\" \n local b = \"\" .. \"\"\nf()");
        assert_eq!(lexed.strings, ["os.clock()", "x", "y\\'z"]);
    }

    #[test]
    fn interpolated_fields_stay_code() {
        let lexed = lex("print(`at {os.clock()} {t[\"k\"]} s`)");
        assert!(lexed.code.contains("os.clock()"), "{}", lexed.code);
        assert!(lexed.code.contains("t[\"\"]"), "{}", lexed.code);
        assert_eq!(lexed.strings, ["k", "at   s"]);
    }

    #[test]
    fn index_brackets_are_not_long_strings() {
        assert_eq!(lex("a[b[1]] = x").code, "a[b[1]] = x");
    }
}
