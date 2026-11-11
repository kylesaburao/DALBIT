//! Python's code apart from its comments and string literals: `#` comments are dropped, each string literal (any
//! prefix, single or triple quoted, docstrings included) becomes `""` in the code and its text a string, and an
//! f-string's `{...}` fields stay code.

use super::Lexed;

/// A comment's start.
const COMMENT: char = '#';
/// The quotes.
const QUOTES: [char; 2] = ['"', '\''];
/// An escape, and an f-string's field marks.
const ESCAPE: char = '\\';
const FIELD_OPEN: char = '{';
const FIELD_CLOSE: char = '}';
/// A named escape (`\N{...}`), whose braces are not a field.
const NAMED_ESCAPE: char = 'N';
/// The letters of a string prefix (`rb`, `f`, `u` ...), and the ones that make it raw or formatted.
const PREFIX_LETTERS: [char; 4] = ['r', 'b', 'u', 'f'];
const RAW: char = 'r';
const FORMATTED: char = 'f';
/// The longest string prefix.
const PREFIX_MAX: usize = 2;
/// A triple quote's length.
const TRIPLE: usize = 3;
/// What a string leaves in the code.
const EMPTY_STRING: &str = "\"\"";

/// Lexes Python source.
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

/// A string literal's form.
struct Form {
    quote: char,
    triple: bool,
    raw: bool,
    formatted: bool,
}

fn is_word(c: char) -> bool {
    c.is_alphanumeric() || c == '_'
}

impl Lexer<'_> {
    fn peek(&self, ahead: usize) -> Option<char> {
        self.chars.get(self.at + ahead).copied()
    }

    /// The string prefix and quote at the cursor, if a string literal starts there: its length before the quote and
    /// its form. Right after a word only a bare quote starts one (the word is no prefix).
    fn string_start(&self) -> Option<(usize, Form)> {
        let after_word = self.at > 0 && self.chars.get(self.at - 1).is_some_and(|c| is_word(*c));
        let mut n = 0;
        while !after_word
            && n < PREFIX_MAX
            && self
                .peek(n)
                .is_some_and(|c| PREFIX_LETTERS.contains(&c.to_ascii_lowercase()))
        {
            n += 1;
        }
        let quote = self.peek(n).filter(|c| QUOTES.contains(c))?;
        let prefix: String = self.chars[self.at..self.at + n]
            .iter()
            .map(char::to_ascii_lowercase)
            .collect();
        Some((
            n,
            Form {
                quote,
                triple: (1..TRIPLE).all(|i| self.peek(n + i) == Some(quote)),
                raw: prefix.contains(RAW),
                formatted: prefix.contains(FORMATTED),
            },
        ))
    }

    /// Code up to the end, or (in a field) up to the `}` that closes it.
    fn code(&mut self, in_field: bool) {
        let mut depth = 0usize;
        while let Some(c) = self.peek(0) {
            if c == COMMENT {
                while self.peek(0).is_some_and(|c| c != '\n') {
                    self.at += 1;
                }
            } else if let Some((n, form)) = self.string_start() {
                self.at += n + if form.triple { TRIPLE } else { 1 };
                self.literal(&form);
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

    fn closes(&self, form: &Form) -> bool {
        let n = if form.triple { TRIPLE } else { 1 };
        (0..n).all(|i| self.peek(i) == Some(form.quote))
    }

    /// A literal's text after its opening quote, to its closing quote (a single-quoted one also ends at the line's
    /// end); an f-string's fields are lexed as code.
    fn literal(&mut self, form: &Form) {
        let mut text = String::new();
        while let Some(c) = self.peek(0) {
            if self.closes(form) {
                self.at += if form.triple { TRIPLE } else { 1 };
                break;
            }
            if c == '\n' && !form.triple {
                break;
            }
            self.at += 1;
            if c == ESCAPE {
                text.push(c);
                if let Some(next) = self.peek(0) {
                    text.push(next);
                    self.at += 1;
                    if next == NAMED_ESCAPE && !form.raw && self.peek(0) == Some(FIELD_OPEN) {
                        while let Some(n) = self.peek(0) {
                            text.push(n);
                            self.at += 1;
                            if n == FIELD_CLOSE {
                                break;
                            }
                        }
                    }
                }
            } else if form.formatted && (c == FIELD_OPEN || c == FIELD_CLOSE) && self.peek(0) == Some(c) {
                text.push(c);
                self.at += 1;
            } else if form.formatted && c == FIELD_OPEN {
                self.out.code.push(' ');
                self.code(true);
                self.out.code.push(' ');
                self.at += 1;
            } else {
                text.push(c);
            }
        }
        self.out.code.push_str(EMPTY_STRING);
        self.out.strings.push(text);
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn comments_docstrings_and_literals_leave_the_code() {
        let lexed = lex("\"\"\"time.time() docs\"\"\"\nx = 'time.time()'  # time.time()\ny = rb'a\\'b' + u\"c\"\n");
        assert_eq!(lexed.code, "\"\"\nx = \"\"  \ny = \"\" + \"\"\n");
        assert_eq!(lexed.strings, ["time.time() docs", "time.time()", "a\\'b", "c"]);
    }

    #[test]
    fn f_string_fields_stay_code() {
        let lexed = lex("s = f\"{{x}} {time.time():.1f} {d['k']}\"\nname_f'x'");
        assert!(lexed.code.contains("time.time()"), "{}", lexed.code);
        assert!(lexed.code.contains("d[\"\"]"), "{}", lexed.code);
        assert_eq!(lexed.strings[0], "k");
        assert_eq!(lexed.strings[1], "{x}  ");
        assert!(lexed.code.ends_with("name_f\"\""), "{}", lexed.code);
    }

    #[test]
    fn a_luau_comment_written_by_python_is_a_string() {
        let lexed = lex("lines.append(\"-- workspace:GetServerTimeNow() drives the clock\")\n");
        assert_eq!(lexed.code, "lines.append(\"\")\n");
    }
}
