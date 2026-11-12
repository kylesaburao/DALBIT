//! A strict reader for the TOML subset the workspace's `Cargo.toml` and `Cargo.lock` use, to compare two versions of a
//! file structurally: comments, `[table]` and `[[array of tables]]` headers, bare, quoted and dotted keys, basic and
//! literal strings, arrays over several lines with a trailing comma, and inline tables. Any other scalar (a boolean, a
//! number, a date) is kept as its raw text. Anything outside the subset (a multi-line string, a duplicate key or table,
//! trailing text, an unterminated value) is a [`ParseError`], never skipped, so two different files never read equal.

use std::collections::BTreeMap;
use std::fmt;

/// A TOML value.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Value {
    /// A basic or literal string, unescaped.
    String(String),
    /// Any other scalar, as written.
    Raw(String),
    /// An array, or an array of tables.
    Array(Vec<Value>),
    /// A table, by key.
    Table(Table),
}

/// A table's entries, by key.
pub type Table = BTreeMap<String, Value>;

/// Why a text isn't in the subset: the 1-based line and what was wrong there.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ParseError {
    /// The line the reader stopped on.
    pub line: usize,
    /// What it found.
    pub what: &'static str,
}

impl fmt::Display for ParseError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        write!(f, "line {}: {}", self.line, self.what)
    }
}

impl std::error::Error for ParseError {}

/// Characters a scalar written without quotes may hold (booleans, numbers, dates without a space).
const RAW_CHARS: &str = "+-._:";
/// Opens a multi-line basic string, outside the subset.
const MULTILINE_BASIC: &str = "\"\"\"";
/// Opens a multi-line literal string, outside the subset.
const MULTILINE_LITERAL: &str = "'''";
/// The hex digits of a `\u` escape.
const SHORT_UNICODE_DIGITS: usize = 4;
/// The hex digits of a `\U` escape.
const LONG_UNICODE_DIGITS: usize = 8;
/// The radix of a unicode escape's digits.
const HEX: u32 = 16;

/// Reads `text` into its root table.
pub fn parse(text: &str) -> Result<Table, ParseError> {
    let mut reader = Reader {
        chars: text.chars().collect(),
        at: 0,
        line: 1,
    };
    reader.document()
}

struct Reader {
    chars: Vec<char>,
    at: usize,
    line: usize,
}

impl Reader {
    fn fail<T>(&self, what: &'static str) -> Result<T, ParseError> {
        Err(ParseError { line: self.line, what })
    }

    fn peek(&self) -> Option<char> {
        self.chars.get(self.at).copied()
    }

    fn starts_with(&self, text: &str) -> bool {
        text.chars()
            .enumerate()
            .all(|(i, c)| self.chars.get(self.at + i) == Some(&c))
    }

    fn bump(&mut self) -> Option<char> {
        let c = self.peek()?;
        self.at += 1;
        if c == '\n' {
            self.line += 1;
        }
        Some(c)
    }

    fn expect(&mut self, c: char, what: &'static str) -> Result<(), ParseError> {
        if self.peek() == Some(c) {
            self.bump();
            Ok(())
        } else {
            self.fail(what)
        }
    }

    /// Skips spaces and tabs.
    fn blanks(&mut self) {
        while matches!(self.peek(), Some(' ' | '\t')) {
            self.bump();
        }
    }

    /// Skips spaces, tabs, line ends and comments (inside arrays and between statements).
    fn gaps(&mut self) {
        loop {
            match self.peek() {
                Some(' ' | '\t' | '\n' | '\r') => {
                    self.bump();
                }
                Some('#') => self.comment(),
                _ => return,
            }
        }
    }

    fn comment(&mut self) {
        while !matches!(self.peek(), None | Some('\n')) {
            self.bump();
        }
    }

    /// After a statement: blanks, an optional comment, then a line end or the end.
    fn line_end(&mut self) -> Result<(), ParseError> {
        self.blanks();
        if self.peek() == Some('#') {
            self.comment();
        }
        if self.peek() == Some('\r') {
            self.bump();
        }
        match self.peek() {
            None => Ok(()),
            Some('\n') => {
                self.bump();
                Ok(())
            }
            Some(_) => self.fail("text after a statement"),
        }
    }

    fn document(&mut self) -> Result<Table, ParseError> {
        let mut root = Table::new();
        let mut current: Vec<String> = Vec::new();
        loop {
            self.gaps();
            match self.peek() {
                None => return Ok(root),
                Some('[') => current = self.header(&mut root)?,
                Some(_) => {
                    let (path, value) = self.key_value()?;
                    let table = walk(&mut root, &current).ok_or(self.error("a key under a value"))?;
                    insert(table, &path, value).ok_or(self.error("a duplicate key"))?;
                }
            }
            self.line_end()?;
        }
    }

    fn error(&self, what: &'static str) -> ParseError {
        ParseError { line: self.line, what }
    }

    /// A `[table]` or `[[array of tables]]` header: creates its table and returns its path.
    fn header(&mut self, root: &mut Table) -> Result<Vec<String>, ParseError> {
        self.bump();
        let array = self.peek() == Some('[');
        if array {
            self.bump();
        }
        self.blanks();
        let path = self.key()?;
        self.blanks();
        self.expect(']', "an unclosed table header")?;
        if array {
            self.expect(']', "an unclosed array-of-tables header")?;
        }
        let Some((last, parents)) = path.split_last() else {
            return self.fail("an empty table header");
        };
        let parent = create(root, parents).ok_or(self.error("a table header under a value"))?;
        if array {
            match parent.entry(last.clone()).or_insert_with(|| Value::Array(Vec::new())) {
                Value::Array(items) if items.iter().all(|item| matches!(item, Value::Table(_))) => {
                    items.push(Value::Table(Table::new()));
                }
                _ => return self.fail("an array of tables over another value"),
            }
        } else if parent.insert(last.clone(), Value::Table(Table::new())).is_some() {
            return self.fail("a table defined twice");
        }
        Ok(path)
    }

    /// `key = value`, the key's dotted parts and the value.
    fn key_value(&mut self) -> Result<(Vec<String>, Value), ParseError> {
        let path = self.key()?;
        self.blanks();
        self.expect('=', "a key without '='")?;
        self.blanks();
        Ok((path, self.value()?))
    }

    /// A dotted key's parts.
    fn key(&mut self) -> Result<Vec<String>, ParseError> {
        let mut parts = vec![self.key_part()?];
        loop {
            self.blanks();
            if self.peek() != Some('.') {
                return Ok(parts);
            }
            self.bump();
            self.blanks();
            parts.push(self.key_part()?);
        }
    }

    fn key_part(&mut self) -> Result<String, ParseError> {
        match self.peek() {
            Some('"' | '\'') => self.string(),
            _ => {
                let start = self.at;
                while self
                    .peek()
                    .is_some_and(|c| c.is_ascii_alphanumeric() || c == '_' || c == '-')
                {
                    self.bump();
                }
                if self.at == start {
                    return self.fail("a missing key");
                }
                Ok(self.chars[start..self.at].iter().collect())
            }
        }
    }

    fn value(&mut self) -> Result<Value, ParseError> {
        match self.peek() {
            Some('"' | '\'') => Ok(Value::String(self.string()?)),
            Some('[') => self.array(),
            Some('{') => self.inline_table(),
            _ => {
                let start = self.at;
                while self
                    .peek()
                    .is_some_and(|c| c.is_ascii_alphanumeric() || RAW_CHARS.contains(c))
                {
                    self.bump();
                }
                if self.at == start {
                    return self.fail("a missing value");
                }
                Ok(Value::Raw(self.chars[start..self.at].iter().collect()))
            }
        }
    }

    /// A basic (`"..."`, with escapes) or literal (`'...'`) string on one line.
    fn string(&mut self) -> Result<String, ParseError> {
        if self.starts_with(MULTILINE_BASIC) || self.starts_with(MULTILINE_LITERAL) {
            return self.fail("a multi-line string");
        }
        let Some(quote) = self.bump() else {
            return self.fail("a missing string");
        };
        let mut out = String::new();
        loop {
            match self.bump() {
                None | Some('\n') => return self.fail("an unterminated string"),
                Some(c) if c == quote => return Ok(out),
                Some('\\') if quote == '"' => out.push(self.escape()?),
                Some(c) => out.push(c),
            }
        }
    }

    fn escape(&mut self) -> Result<char, ParseError> {
        let c = match self.bump() {
            Some('"') => '"',
            Some('\\') => '\\',
            Some('n') => '\n',
            Some('t') => '\t',
            Some('r') => '\r',
            Some('b') => '\u{8}',
            Some('f') => '\u{c}',
            Some('u') => return self.unicode(SHORT_UNICODE_DIGITS),
            Some('U') => return self.unicode(LONG_UNICODE_DIGITS),
            _ => return self.fail("an unknown escape"),
        };
        Ok(c)
    }

    fn unicode(&mut self, digits: usize) -> Result<char, ParseError> {
        let mut code = 0;
        for _ in 0..digits {
            let Some(digit) = self.bump().and_then(|c| c.to_digit(HEX)) else {
                return self.fail("a bad unicode escape");
            };
            code = code * HEX + digit;
        }
        char::from_u32(code).ok_or(self.error("a bad unicode escape"))
    }

    fn array(&mut self) -> Result<Value, ParseError> {
        self.bump();
        let mut items = Vec::new();
        loop {
            self.gaps();
            if self.peek() == Some(']') {
                self.bump();
                return Ok(Value::Array(items));
            }
            items.push(self.value()?);
            self.gaps();
            match self.bump() {
                Some(',') => {}
                Some(']') => return Ok(Value::Array(items)),
                _ => return self.fail("an unterminated array"),
            }
        }
    }

    fn inline_table(&mut self) -> Result<Value, ParseError> {
        self.bump();
        let mut table = Table::new();
        self.blanks();
        if self.peek() == Some('}') {
            self.bump();
            return Ok(Value::Table(table));
        }
        loop {
            self.blanks();
            let (path, value) = self.key_value()?;
            insert(&mut table, &path, value).ok_or(self.error("a duplicate key"))?;
            self.blanks();
            match self.bump() {
                Some(',') => {}
                Some('}') => return Ok(Value::Table(table)),
                _ => return self.fail("an unterminated inline table"),
            }
        }
    }
}

/// The table at `path` under `root`, stepping into an array of tables' last table; None when a value is in the way.
fn walk<'a>(root: &'a mut Table, path: &[String]) -> Option<&'a mut Table> {
    let mut table = root;
    for part in path {
        table = match table.get_mut(part)? {
            Value::Table(next) => next,
            Value::Array(items) => match items.last_mut()? {
                Value::Table(next) => next,
                _ => return None,
            },
            _ => return None,
        };
    }
    Some(table)
}

/// Like [`walk`], creating missing tables on the way.
fn create<'a>(root: &'a mut Table, path: &[String]) -> Option<&'a mut Table> {
    let mut table = root;
    for part in path {
        let next = table.entry(part.clone()).or_insert_with(|| Value::Table(Table::new()));
        table = match next {
            Value::Table(next) => next,
            Value::Array(items) => match items.last_mut()? {
                Value::Table(next) => next,
                _ => return None,
            },
            _ => return None,
        };
    }
    Some(table)
}

/// Sets dotted `path` to `value` under `table`; None when the key is already set or a value is in the way.
fn insert(table: &mut Table, path: &[String], value: Value) -> Option<()> {
    let (last, parents) = path.split_last()?;
    let parent = create(table, parents)?;
    if parent.contains_key(last) {
        return None;
    }
    parent.insert(last.clone(), value);
    Some(())
}
