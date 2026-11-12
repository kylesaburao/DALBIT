//! A strict reader of the one Python expression the spec's `ICONS` is: a dict display of string keys and string
//! values, each value string literals (plain, raw or f-strings, implicitly concatenated) joined by `+`, and
//! `<str>.join(<expr> for <name> in range(<int>))` (the gear's generated teeth). Integers, names bound by that
//! generator, `+` on strings or integers and `*` on integers are the arithmetic. Anything else is an error naming what
//! it found, never a guess: the spec is read, never run.

use std::fmt;

/// The method a generator expression may be joined by.
const JOIN: &str = "join";
/// The one function a generator may iterate.
const RANGE: &str = "range";
/// The generator keywords.
const FOR: &str = "for";
const IN: &str = "in";

/// A value the expression evaluates to.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Value {
    /// A `str`.
    Str(String),
    /// An `int`.
    Int(i64),
}

/// Why the expression couldn't be read.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct ExprError(pub String);

impl fmt::Display for ExprError {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

fn err<T>(reason: impl Into<String>) -> Result<T, ExprError> {
    Err(ExprError(reason.into()))
}

#[derive(Debug, Clone, PartialEq)]
enum Tok {
    Str { text: String, fstring: bool },
    Int(i64),
    Name(String),
    Op(char),
}

/// One piece of a string literal run: literal text, or an f-string's `{expr}`.
#[derive(Debug, Clone)]
enum Piece {
    Text(String),
    Field(Expr),
}

#[derive(Debug, Clone)]
enum Expr {
    Pieces(Vec<Piece>),
    Int(i64),
    Name(String),
    Add(Box<Expr>, Box<Expr>),
    Mul(Box<Expr>, Box<Expr>),
    Join {
        sep: Box<Expr>,
        elt: Box<Expr>,
        var: String,
        count: Box<Expr>,
    },
}

/// Reads a dict display of string keys and values from the start of `text`, which must hold nothing after it but
/// blanks and a comment on its last line. Returns the entries in Python's order: a repeated key keeps its first place
/// and takes its last value.
pub fn read_str_dict(text: &str) -> Result<Vec<(String, String)>, ExprError> {
    let toks = tokenize(text)?;
    let mut p = Parser { toks, pos: 0 };
    let entries = p.dict()?;
    if p.pos != p.toks.len() {
        return err(format!("unexpected {:?} after the dict", p.toks[p.pos]));
    }
    let mut out: Vec<(String, String)> = Vec::new();
    for (k, v) in entries {
        let key = as_str(eval(&k, &[])?, "a dict key")?;
        let value = as_str(eval(&v, &[])?, "a dict value")?;
        match out.iter_mut().find(|(name, _)| *name == key) {
            Some(slot) => slot.1 = value,
            None => out.push((key, value)),
        }
    }
    Ok(out)
}

fn as_str(v: Value, what: &str) -> Result<String, ExprError> {
    match v {
        Value::Str(s) => Ok(s),
        Value::Int(i) => err(format!("{what} is the int {i}, not a str")),
    }
}

// ---------------------------------------------------------------- tokens

/// The tokens of one statement: it ends at a newline outside brackets.
fn tokenize(text: &str) -> Result<Vec<Tok>, ExprError> {
    let chars: Vec<char> = text.chars().collect();
    let mut toks = Vec::new();
    let mut i = 0;
    let mut depth = 0usize;
    while i < chars.len() {
        let c = chars[i];
        if c == '\n' && depth == 0 {
            break;
        }
        if c.is_whitespace() {
            i += 1;
        } else if c == '#' {
            while i < chars.len() && chars[i] != '\n' {
                i += 1;
            }
        } else if let Some((tok, next)) = string_at(&chars, i)? {
            toks.push(tok);
            i = next;
        } else if c.is_ascii_digit() {
            let start = i;
            while i < chars.len() && chars[i].is_ascii_digit() {
                i += 1;
            }
            if i < chars.len() && (chars[i].is_alphanumeric() || chars[i] == '.' || chars[i] == '_') {
                return err(format!(
                    "a number this reader doesn't take at {:?}",
                    tail(&chars, start)
                ));
            }
            let digits: String = chars[start..i].iter().collect();
            let n = digits
                .parse::<i64>()
                .map_err(|e| ExprError(format!("the int {digits}: {e}")))?;
            toks.push(Tok::Int(n));
        } else if c.is_alphabetic() || c == '_' {
            let start = i;
            while i < chars.len() && (chars[i].is_alphanumeric() || chars[i] == '_') {
                i += 1;
            }
            toks.push(Tok::Name(chars[start..i].iter().collect()));
        } else if "+*(){}[],:.".contains(c) {
            match c {
                '(' | '[' | '{' => depth += 1,
                ')' | ']' | '}' => depth = depth.saturating_sub(1),
                _ => {}
            }
            toks.push(Tok::Op(c));
            i += 1;
        } else {
            return err(format!(
                "a character this reader doesn't take: {c:?} at {:?}",
                tail(&chars, i)
            ));
        }
    }
    Ok(toks)
}

fn tail(chars: &[char], at: usize) -> String {
    /// How much of the text an error quotes.
    const QUOTE: usize = 40;
    chars[at..chars.len().min(at + QUOTE)].iter().collect()
}

/// A string literal at `i` (with its prefix), or `None` when none starts there.
fn string_at(chars: &[char], i: usize) -> Result<Option<(Tok, usize)>, ExprError> {
    let mut j = i;
    while j < chars.len() && chars[j].is_ascii_alphabetic() && j - i < 2 {
        j += 1;
    }
    if j >= chars.len() || (chars[j] != '\'' && chars[j] != '"') {
        return Ok(None);
    }
    let prefix: String = chars[i..j].iter().collect::<String>().to_ascii_lowercase();
    let (fstring, raw) = match prefix.as_str() {
        "" | "u" => (false, false),
        "f" => (true, false),
        "r" => (false, true),
        "fr" | "rf" => (true, true),
        _ => return err(format!("a string prefix this reader doesn't take: {prefix:?}")),
    };
    let quote = chars[j];
    let triple = j + 2 < chars.len() && chars[j + 1] == quote && chars[j + 2] == quote;
    let close_len = if triple { 3 } else { 1 };
    let mut k = j + close_len;
    let mut text = String::new();
    loop {
        if k >= chars.len() {
            return err(format!("a string that never closes at {:?}", tail(chars, i)));
        }
        let c = chars[k];
        let closes = c == quote && (!triple || (k + 2 < chars.len() && chars[k + 1] == quote && chars[k + 2] == quote));
        if closes {
            k += close_len;
            break;
        }
        if c == '\n' && !triple {
            return err(format!("a string that never closes at {:?}", tail(chars, i)));
        }
        if c == '\\' && k + 1 < chars.len() {
            let e = chars[k + 1];
            k += 2;
            if raw {
                text.push('\\');
                text.push(e);
                continue;
            }
            match e {
                '\n' => {}
                '\\' | '\'' | '"' => text.push(e),
                'n' => text.push('\n'),
                't' => text.push('\t'),
                'r' => text.push('\r'),
                'x' | 'u' | 'U' | 'N' | '0'..='7' => return err(format!("an escape this reader doesn't take: \\{e}")),
                _ => {
                    text.push('\\');
                    text.push(e);
                }
            }
            continue;
        }
        text.push(c);
        k += 1;
    }
    Ok(Some((Tok::Str { text, fstring }, k)))
}

// ---------------------------------------------------------------- parse

struct Parser {
    toks: Vec<Tok>,
    pos: usize,
}

impl Parser {
    fn peek(&self) -> Option<&Tok> {
        self.toks.get(self.pos)
    }

    fn is_op(&self, c: char) -> bool {
        self.peek() == Some(&Tok::Op(c))
    }

    fn is_name(&self, name: &str) -> bool {
        matches!(self.peek(), Some(Tok::Name(n)) if n == name)
    }

    fn expect_op(&mut self, c: char) -> Result<(), ExprError> {
        if self.is_op(c) {
            self.pos += 1;
            return Ok(());
        }
        err(format!("expected {c:?}, found {:?}", self.peek()))
    }

    fn expect_name(&mut self, name: &str) -> Result<(), ExprError> {
        if self.is_name(name) {
            self.pos += 1;
            return Ok(());
        }
        err(format!("expected {name:?}, found {:?}", self.peek()))
    }

    fn dict(&mut self) -> Result<Vec<(Expr, Expr)>, ExprError> {
        self.expect_op('{')?;
        let mut entries = Vec::new();
        while !self.is_op('}') {
            let key = self.expr()?;
            self.expect_op(':')?;
            let value = self.expr()?;
            entries.push((key, value));
            if !self.is_op('}') {
                self.expect_op(',')?;
            }
        }
        self.expect_op('}')?;
        Ok(entries)
    }

    fn expr(&mut self) -> Result<Expr, ExprError> {
        let mut left = self.product()?;
        while self.is_op('+') {
            self.pos += 1;
            left = Expr::Add(Box::new(left), Box::new(self.product()?));
        }
        Ok(left)
    }

    fn product(&mut self) -> Result<Expr, ExprError> {
        let mut left = self.postfix()?;
        while self.is_op('*') {
            self.pos += 1;
            left = Expr::Mul(Box::new(left), Box::new(self.postfix()?));
        }
        Ok(left)
    }

    fn postfix(&mut self) -> Result<Expr, ExprError> {
        let mut e = self.atom()?;
        while self.is_op('.') {
            self.pos += 1;
            self.expect_name(JOIN)?;
            self.expect_op('(')?;
            let elt = self.expr()?;
            self.expect_name(FOR)?;
            let var = match self.peek() {
                Some(Tok::Name(n)) => n.clone(),
                other => return err(format!("expected a loop name, found {other:?}")),
            };
            self.pos += 1;
            self.expect_name(IN)?;
            self.expect_name(RANGE)?;
            self.expect_op('(')?;
            let count = self.expr()?;
            self.expect_op(')')?;
            self.expect_op(')')?;
            e = Expr::Join {
                sep: Box::new(e),
                elt: Box::new(elt),
                var,
                count: Box::new(count),
            };
        }
        Ok(e)
    }

    fn atom(&mut self) -> Result<Expr, ExprError> {
        match self.peek().cloned() {
            Some(Tok::Str { .. }) => {
                let mut pieces = Vec::new();
                while let Some(Tok::Str { text, fstring }) = self.peek().cloned() {
                    self.pos += 1;
                    if fstring {
                        pieces.extend(fstring_pieces(&text)?);
                    } else {
                        pieces.push(Piece::Text(text));
                    }
                }
                Ok(Expr::Pieces(pieces))
            }
            Some(Tok::Int(n)) => {
                self.pos += 1;
                Ok(Expr::Int(n))
            }
            Some(Tok::Name(n)) => {
                self.pos += 1;
                Ok(Expr::Name(n))
            }
            Some(Tok::Op('(')) => {
                self.pos += 1;
                let e = self.expr()?;
                self.expect_op(')')?;
                Ok(e)
            }
            other => err(format!("an expression this reader doesn't take: {other:?}")),
        }
    }
}

/// An f-string's body as text and `{expr}` fields (`{{` and `}}` are braces; no conversions or format specs).
fn fstring_pieces(body: &str) -> Result<Vec<Piece>, ExprError> {
    let chars: Vec<char> = body.chars().collect();
    let mut pieces = Vec::new();
    let mut text = String::new();
    let mut i = 0;
    while i < chars.len() {
        let c = chars[i];
        let doubled = i + 1 < chars.len() && chars[i + 1] == c;
        if (c == '{' || c == '}') && doubled {
            text.push(c);
            i += 2;
        } else if c == '{' {
            let end = chars[i..]
                .iter()
                .position(|&x| x == '}')
                .ok_or_else(|| ExprError(format!("an f-string field that never closes in {body:?}")))?;
            let inner: String = chars[i + 1..i + end].iter().collect();
            if inner.contains(['!', ':', '{', '\'', '"']) {
                return err(format!("an f-string field this reader doesn't take: {{{inner}}}"));
            }
            let toks = tokenize(&inner)?;
            let mut p = Parser { toks, pos: 0 };
            let e = p.expr()?;
            if p.pos != p.toks.len() {
                return err(format!("an f-string field this reader doesn't take: {{{inner}}}"));
            }
            pieces.push(Piece::Text(std::mem::take(&mut text)));
            pieces.push(Piece::Field(e));
            i += end + 1;
        } else if c == '}' {
            return err(format!("a single '}}' in the f-string {body:?}"));
        } else {
            text.push(c);
            i += 1;
        }
    }
    pieces.push(Piece::Text(text));
    Ok(pieces)
}

// ---------------------------------------------------------------- evaluate

fn eval(e: &Expr, env: &[(String, i64)]) -> Result<Value, ExprError> {
    match e {
        Expr::Pieces(pieces) => {
            let mut s = String::new();
            for piece in pieces {
                match piece {
                    Piece::Text(t) => s.push_str(t),
                    Piece::Field(f) => match eval(f, env)? {
                        Value::Str(v) => s.push_str(&v),
                        Value::Int(v) => s.push_str(&v.to_string()),
                    },
                }
            }
            Ok(Value::Str(s))
        }
        Expr::Int(n) => Ok(Value::Int(*n)),
        Expr::Name(n) => match env.iter().rev().find(|(name, _)| name == n) {
            Some((_, v)) => Ok(Value::Int(*v)),
            None => err(format!("the name {n} isn't bound")),
        },
        Expr::Add(a, b) => match (eval(a, env)?, eval(b, env)?) {
            (Value::Str(x), Value::Str(y)) => Ok(Value::Str(x + &y)),
            (Value::Int(x), Value::Int(y)) => x
                .checked_add(y)
                .map(Value::Int)
                .ok_or_else(|| ExprError(format!("{x} + {y} overflows"))),
            (x, y) => err(format!("+ on {x:?} and {y:?}")),
        },
        Expr::Mul(a, b) => match (eval(a, env)?, eval(b, env)?) {
            (Value::Int(x), Value::Int(y)) => x
                .checked_mul(y)
                .map(Value::Int)
                .ok_or_else(|| ExprError(format!("{x} * {y} overflows"))),
            (x, y) => err(format!("* on {x:?} and {y:?}")),
        },
        Expr::Join { sep, elt, var, count } => {
            let sep = as_str(eval(sep, env)?, "a join's separator")?;
            let n = match eval(count, env)? {
                Value::Int(n) => n,
                Value::Str(s) => return err(format!("range({s:?})")),
            };
            let mut parts = Vec::new();
            let mut scope = env.to_vec();
            for k in 0..n.max(0) {
                scope.push((var.clone(), k));
                parts.push(as_str(eval(elt, &scope)?, "a joined item")?);
                scope.pop();
            }
            Ok(Value::Str(parts.join(&sep)))
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_concatenation_and_the_generated_join() {
        let src = "{\n 'a': '<x/>' + ''.join(\n     f'<r t=\"{k*60}\"/>' for k in range(3)),  # c\n 'b': \"y\" 'z',\n}\nX = 1";
        let d = read_str_dict(src).unwrap();
        assert_eq!(
            d,
            vec![
                ("a".to_owned(), "<x/><r t=\"0\"/><r t=\"60\"/><r t=\"120\"/>".to_owned()),
                ("b".to_owned(), "yz".to_owned())
            ]
        );
    }

    #[test]
    fn a_repeated_key_keeps_its_place_and_takes_the_last_value() {
        let d = read_str_dict("{'a': '1', 'b': '2', 'a': '3'}").unwrap();
        assert_eq!(
            d,
            vec![("a".to_owned(), "3".to_owned()), ("b".to_owned(), "2".to_owned())]
        );
    }

    #[test]
    fn refuses_what_it_does_not_read() {
        assert!(read_str_dict("{'a': open('x')}").is_err());
        assert!(read_str_dict("{'a': f'{k!r}'}").is_err());
        assert!(read_str_dict("{'a': 1.5}").is_err());
        assert!(read_str_dict("{'a': 'x'} + 1").is_err());
    }
}
