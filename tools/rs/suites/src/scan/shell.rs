//! A shell script's code apart from its comments and literal text, and the code of other languages it carries: `#`
//! comments are dropped; a quoted string becomes `""` in the code and its literal text a string, while the `$(...)`,
//! backtick and `$NAME` expansions inside double quotes stay code; a here-document fed to `python3`, `luau` or a shell
//! (`python3 - <<'EOF'`), and the `-c` string of `python3 -c` or `sh -c`, is that language's code; any other
//! here-document is literal text, its expansions code unless its delimiter is quoted.

use super::{Lang, Lexed};

/// A comment's start (at a word's start).
const COMMENT: char = '#';
/// The quotes.
const SINGLE: char = '\'';
const DOUBLE: char = '"';
const BACKTICK: char = '`';
/// An escape, an expansion's mark and its brackets.
const ESCAPE: char = '\\';
const DOLLAR: char = '$';
const PAREN_OPEN: char = '(';
const PAREN_CLOSE: char = ')';
const BRACE_OPEN: char = '{';
const BRACE_CLOSE: char = '}';
/// A here-document's operator and its tab-stripping mark.
const HEREDOC: &str = "<<";
const HERESTRING: &str = "<<<";
const STRIP_TABS: char = '-';
/// The characters that end a command (the next word starts a new one).
const COMMAND_ENDS: [char; 3] = [';', '&', '|'];
/// The characters that end an unquoted here-document delimiter.
const DELIMITER_ENDS: [char; 8] = [' ', '\t', '\n', ';', '&', '|', '<', '>'];
/// The flag that hands a command its code as text.
const CODE_FLAG: &str = "-c";
/// The programs whose here-document or `-c` string is code, by name.
const PROGRAMS: [(&str, Lang); 6] = [
    ("python3", Lang::Python),
    ("python", Lang::Python),
    ("luau", Lang::Luau),
    ("sh", Lang::Shell),
    ("bash", Lang::Shell),
    ("zsh", Lang::Shell),
];
/// What a string leaves in the code.
const EMPTY_STRING: &str = "\"\"";

/// A script's lexed shell code and the code of other languages it carries.
#[derive(Debug, Default)]
pub struct ShellLexed {
    /// The shell code and the literal text.
    pub lexed: Lexed,
    /// Each piece of another language's code it carries.
    pub embedded: Vec<(Lang, String)>,
}

/// Lexes a shell script.
pub fn lex(text: &str) -> ShellLexed {
    let chars: Vec<char> = text.chars().collect();
    let mut lexer = Lexer::new(&chars);
    lexer.run(None);
    lexer.out
}

/// The expansions in text a shell reads as if double-quoted (an unquoted here-document's body).
fn expansions(text: &str) -> ShellLexed {
    let chars: Vec<char> = text.chars().collect();
    let mut lexer = Lexer::new(&chars);
    let literal = lexer.double_quoted(None);
    lexer.out.lexed.strings.push(literal);
    lexer.out
}

/// The language a program name's code is in.
fn program_lang(word: &str) -> Option<Lang> {
    let name = word.rsplit('/').next().unwrap_or(word);
    PROGRAMS.iter().find(|(n, _)| *n == name).map(|(_, lang)| *lang)
}

/// A here-document waiting for its line to end.
struct Heredoc {
    delimiter: String,
    strip_tabs: bool,
    quoted: bool,
    lang: Option<Lang>,
}

struct Lexer<'c> {
    chars: &'c [char],
    at: usize,
    out: ShellLexed,
    words: Vec<String>,
    word: String,
    in_word: bool,
    heredocs: Vec<Heredoc>,
}

impl<'c> Lexer<'c> {
    fn new(chars: &'c [char]) -> Self {
        Self {
            chars,
            at: 0,
            out: ShellLexed::default(),
            words: Vec::new(),
            word: String::new(),
            in_word: false,
            heredocs: Vec::new(),
        }
    }

    fn peek(&self, ahead: usize) -> Option<char> {
        self.chars.get(self.at + ahead).copied()
    }

    fn starts_with(&self, s: &str) -> bool {
        s.chars().enumerate().all(|(i, c)| self.peek(i) == Some(c))
    }

    fn push(&mut self, c: char) {
        self.out.lexed.code.push(c);
    }

    fn end_word(&mut self) {
        if self.in_word {
            self.words.push(std::mem::take(&mut self.word));
            self.in_word = false;
        }
    }

    fn end_command(&mut self) {
        self.end_word();
        self.words.clear();
    }

    fn merge(&mut self, other: ShellLexed, with_strings: bool) {
        self.out.lexed.code.push(' ');
        self.out.lexed.code.push_str(&other.lexed.code);
        self.out.lexed.code.push(' ');
        if with_strings {
            self.out.lexed.strings.extend(other.lexed.strings);
        }
        self.out.embedded.extend(other.embedded);
    }

    /// Code up to the end, or up to `stop` (`)` closing a `$(`, or a backtick) at depth 0.
    fn run(&mut self, stop: Option<char>) {
        let mut depth = 0usize;
        while let Some(c) = self.peek(0) {
            if stop == Some(c) && depth == 0 {
                return;
            }
            match c {
                '\n' => {
                    self.end_command();
                    self.push(c);
                    self.at += 1;
                    self.read_heredocs();
                }
                ' ' | '\t' => {
                    self.end_word();
                    self.push(c);
                    self.at += 1;
                }
                PAREN_OPEN | PAREN_CLOSE => {
                    if c == PAREN_OPEN {
                        depth += 1;
                    } else {
                        depth = depth.saturating_sub(1);
                    }
                    self.end_command();
                    self.push(c);
                    self.at += 1;
                }
                _ if COMMAND_ENDS.contains(&c) => {
                    self.end_command();
                    self.push(c);
                    self.at += 1;
                }
                COMMENT if !self.in_word => {
                    while self.peek(0).is_some_and(|c| c != '\n') {
                        self.at += 1;
                    }
                }
                ESCAPE => {
                    self.at += 1;
                    if let Some(next) = self.peek(0) {
                        self.at += 1;
                        if next != '\n' {
                            self.push(c);
                            self.push(next);
                            self.word.push(next);
                            self.in_word = true;
                        }
                    }
                }
                SINGLE => {
                    self.at += 1;
                    let mut text = String::new();
                    while let Some(c) = self.peek(0) {
                        self.at += 1;
                        if c == SINGLE {
                            break;
                        }
                        text.push(c);
                    }
                    self.quoted(text);
                }
                DOUBLE => {
                    self.at += 1;
                    let text = self.double_quoted(Some(DOUBLE));
                    self.quoted(text);
                }
                DOLLAR if self.peek(1) == Some(PAREN_OPEN) => {
                    self.at += 2;
                    self.substitution(PAREN_CLOSE);
                }
                BACKTICK => {
                    self.at += 1;
                    self.substitution(BACKTICK);
                }
                _ if self.starts_with(HEREDOC) && !self.starts_with(HERESTRING) => {
                    self.at += HEREDOC.len();
                    self.heredoc();
                }
                _ => {
                    self.push(c);
                    self.word.push(c);
                    self.in_word = true;
                    self.at += 1;
                }
            }
        }
    }

    /// A quoted string's literal `text`: a string, `""` in the code, and code of its own language when it is the `-c`
    /// argument of a program [`PROGRAMS`] names.
    fn quoted(&mut self, text: String) {
        if self.word.is_empty()
            && self.words.last().is_some_and(|w| w == CODE_FLAG)
            && let Some(lang) = self.words.first().and_then(|w| program_lang(w))
        {
            self.out.embedded.push((lang, text.clone()));
        }
        self.out.lexed.code.push_str(EMPTY_STRING);
        self.word.push_str(&text);
        self.in_word = true;
        self.out.lexed.strings.push(text);
    }

    /// A command substitution after its opening: lexed as a command of its own up to `close`, which it consumes.
    fn substitution(&mut self, close: char) {
        let words = std::mem::take(&mut self.words);
        let word = std::mem::take(&mut self.word);
        let in_word = std::mem::replace(&mut self.in_word, false);
        self.out.lexed.code.push_str(" $( ");
        self.run(Some(close));
        self.out.lexed.code.push_str(" ) ");
        self.at += 1;
        self.words = words;
        self.word = word;
        self.in_word = in_word;
    }

    /// Double-quoted text after its opening quote, to `close` (or the end): its literal text, returned; its
    /// expansions are code.
    fn double_quoted(&mut self, close: Option<char>) -> String {
        let mut text = String::new();
        while let Some(c) = self.peek(0) {
            self.at += 1;
            if Some(c) == close {
                break;
            }
            match c {
                ESCAPE => {
                    text.push(c);
                    if let Some(next) = self.peek(0) {
                        text.push(next);
                        self.at += 1;
                    }
                }
                DOLLAR if self.peek(0) == Some(PAREN_OPEN) => {
                    self.at += 1;
                    self.substitution(PAREN_CLOSE);
                }
                BACKTICK => self.substitution(BACKTICK),
                DOLLAR if self.peek(0) == Some(BRACE_OPEN) => {
                    self.push(' ');
                    self.push(c);
                    while let Some(n) = self.peek(0) {
                        self.push(n);
                        self.at += 1;
                        if n == BRACE_CLOSE {
                            break;
                        }
                    }
                    self.push(' ');
                }
                DOLLAR if self.peek(0).is_some_and(|n| n.is_alphanumeric() || n == '_') => {
                    self.push(' ');
                    self.push(c);
                    while let Some(n) = self.peek(0).filter(|n| n.is_alphanumeric() || *n == '_') {
                        self.push(n);
                        self.at += 1;
                    }
                    self.push(' ');
                }
                _ => text.push(c),
            }
        }
        text
    }

    /// A here-document's operator's rest: `-`, then its delimiter, quoted or not; its body is read at the line's end.
    fn heredoc(&mut self) {
        self.end_word();
        self.out.lexed.code.push_str(HEREDOC);
        let strip_tabs = self.peek(0) == Some(STRIP_TABS);
        if strip_tabs {
            self.at += 1;
        }
        while self.peek(0).is_some_and(|c| c == ' ' || c == '\t') {
            self.at += 1;
        }
        let mut delimiter = String::new();
        let mut quoted = false;
        while let Some(c) = self.peek(0) {
            if c == SINGLE || c == DOUBLE {
                quoted = true;
                self.at += 1;
                while let Some(q) = self.peek(0) {
                    self.at += 1;
                    if q == c {
                        break;
                    }
                    delimiter.push(q);
                }
            } else if c == ESCAPE {
                quoted = true;
                self.at += 1;
            } else if DELIMITER_ENDS.contains(&c) {
                break;
            } else {
                delimiter.push(c);
                self.at += 1;
            }
        }
        let lang = self.words.first().and_then(|w| program_lang(w));
        self.heredocs.push(Heredoc {
            delimiter,
            strip_tabs,
            quoted,
            lang,
        });
    }

    /// The bodies of the here-documents the line just ended opened, each up to its delimiter's line.
    fn read_heredocs(&mut self) {
        for doc in std::mem::take(&mut self.heredocs) {
            let mut body = String::new();
            while self.peek(0).is_some() {
                let mut line = String::new();
                while let Some(c) = self.peek(0) {
                    self.at += 1;
                    if c == '\n' {
                        break;
                    }
                    line.push(c);
                }
                let bare = if doc.strip_tabs {
                    line.trim_start_matches('\t')
                } else {
                    &line
                };
                if bare == doc.delimiter {
                    break;
                }
                body.push_str(&line);
                body.push('\n');
            }
            if !doc.quoted {
                let found = expansions(&body);
                self.merge(found, doc.lang.is_none());
            }
            match doc.lang {
                Some(Lang::Shell) => self.merge(lex(&body), true),
                Some(lang) => self.out.embedded.push((lang, body)),
                None if doc.quoted => self.out.lexed.strings.push(body),
                None => {}
            }
            self.push('\n');
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn comments_and_literal_text_leave_the_code() {
        let lexed = lex("# date\necho 'curl x' \"git show $(date +%s) `date` $RANDOM ${HOME}\" # wget\nx=1\n").lexed;
        assert!(!lexed.code.contains("curl") && !lexed.code.contains("wget") && !lexed.code.contains("git"));
        assert!(
            lexed.code.contains("$( date +%s )") && lexed.code.contains("$( date )"),
            "{}",
            lexed.code
        );
        assert!(
            lexed.code.contains("$RANDOM") && lexed.code.contains("${HOME}"),
            "{}",
            lexed.code
        );
        assert_eq!(lexed.strings[0], "curl x");
    }

    #[test]
    fn heredocs_and_c_strings_carry_their_language() {
        let found = lex(
            "python3 - \"$TMP\" <<'EOF'\nimport time\nprint(time.time())\nEOF\nx=$(python3 -c \"import uuid\")\ncat > f <<EOF\nwhen $(date)\nEOF\necho done\n",
        );
        assert_eq!(
            found.embedded[0],
            (Lang::Python, "import time\nprint(time.time())\n".to_owned())
        );
        assert_eq!(found.embedded[1], (Lang::Python, "import uuid".to_owned()));
        assert!(found.lexed.code.contains("$( date )"), "{}", found.lexed.code);
        assert!(found.lexed.code.contains("echo done"), "{}", found.lexed.code);
        assert!(!found.lexed.code.contains("import"), "{}", found.lexed.code);
    }

    #[test]
    fn a_hash_inside_a_word_is_no_comment() {
        assert!(lex("echo a#b $(date)\n").lexed.code.contains("a#b"));
    }
}
