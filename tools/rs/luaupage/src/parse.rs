//! The reader: one page's text into a [`Page`], expressions left unresolved ([`crate::resolve`] resolves them).
//!
//! The subset (what the generators write; anything else is an [`Error::Read`] with its line and column):
//!
//! ```text
//! page    := header stmt* 'return' expr EOF
//! header  := the leading lines that start with `--` (`--!strict` first, when present)
//! stmt    := 'local' NAME '=' 'require' '(' STRING ')'
//!          | JOIN_SOURCE                                  the paging join, byte for byte
//!          | REJOIN_SOURCE                                the rebasing join, byte for byte (crate::rejoin)
//!          | 'export' 'type' NAME '=' type 'local' NAME ':' NAME '=' expr     the local typed by that type
//! expr    := 'nil' | 'true' | 'false' | ['-'] NUMBER | STRING | table
//!          | 'require' '(' STRING ')' | 'join' '(' '{' slice {',' slice} [','] '}' ')' | NAME
//!          | 'rejoin' '(' STRING ')' | 'joinStrings' '(' ')' | 'anchor' '(' STRING ',' STRING ',' NUMBER ')'
//!                                                       the joins' calls, each only in a page defining its join
//! slice   := NAME '.' NAME
//! table   := '{' [field {sep field} [sep]] '}'           sep := ',' | ';'
//! field   := NAME '=' expr | '[' STRING ']' '=' expr | expr     all keyed or all positional
//! type    := simple {'|' simple}
//! simple  := (NAME | '{' tbody '}') {'?'}
//! tbody   := empty | type | tfield {sep tfield} [sep]
//! tfield  := NAME ':' type | '[' STRING ']' ':' type | '[' type ']' ':' type
//! ```
//!
//! Comments and whitespace go anywhere between tokens. A number reads as [`Number::parse`] takes it. A list whose
//! every entry is a non-empty flat numeric list reads as [`Value::Rows`]; `{}` reads as an empty [`Value::List`].

use crate::error::{Error, ReadProblem, Result};
use crate::header::{COMMENT, Header, STRICT_LINE};
use crate::layout::{JOIN_FN, REQUIRE_FN};
use crate::lex::{Kind, Lexer, Token, decode_string, read_error};
use crate::number::Number;
use crate::page::{JOIN_SOURCE, Page, Require, TypedLocal};
use crate::rejoin::{ANCHOR_FN, JOIN_STRINGS_FN, REJOIN_FN, REJOIN_SOURCE};

use crate::value::{Anchor, Expr, Slice, Value};

/// The calls a page's expressions may make: each join's, when the page defines it.
#[derive(Clone, Copy, Debug)]
pub(crate) struct Calls {
    /// The paging join's `join`.
    pub(crate) join: bool,
    /// The rebasing join's `rejoin`, `joinStrings` and `anchor`.
    pub(crate) rejoin: bool,
}

impl Calls {
    /// The calls `page` defines so far.
    fn of(page: &Page) -> Self {
        Self {
            join: page.join,
            rejoin: page.rejoin,
        }
    }
}

/// One page's text as a [`Page`].
pub fn parse_page(text: &str) -> Result<Page> {
    let (header, body) = read_header(text);
    let mut p = Parser::new(text, body)?;
    let mut page = Page::new(header, Value::Nil);
    loop {
        let t = p.tok;
        match (t.kind, p.text(t)) {
            (Kind::Name, "local") => p.local(&mut page)?,
            (Kind::Name, "type") => p.rejoin_source(&mut page)?,
            (Kind::Name, "export") => {
                let typed = p.typed_local(Calls::of(&page))?;
                page.typed.push(typed);
            }
            (Kind::Name, "return") => {
                p.advance()?;
                page.ret = p.expr(Calls::of(&page))?;
                p.expect_kind(Kind::Eof, "the end of the page")?;
                return Ok(page);
            }
            _ => return Err(p.expected("`local`, `type`, `export type` or `return`")),
        }
    }
}

/// The header (the leading comment lines) and the byte where the rest starts.
fn read_header(text: &str) -> (Header, usize) {
    let mut header = Header {
        strict: false,
        lines: Vec::new(),
    };
    let mut pos = 0;
    for line in text.split_inclusive('\n') {
        let bare = line.trim_end_matches(['\n', '\r']);
        if !bare.starts_with(COMMENT) || bare.starts_with("--[") {
            break;
        }
        if pos == 0 && bare == STRICT_LINE {
            header.strict = true;
        } else {
            header.lines.push(bare.to_owned());
        }
        pos += line.len();
    }
    (header, pos)
}

/// The parser: the source, the lexer after the current token, and the current token.
pub(crate) struct Parser<'a> {
    /// The source.
    pub(crate) src: &'a str,
    /// The lexer, past `tok`.
    pub(crate) lex: Lexer<'a>,
    /// The current token.
    pub(crate) tok: Token,
}

impl<'a> Parser<'a> {
    /// A parser from byte `pos` of `src`.
    pub(crate) fn new(src: &'a str, pos: usize) -> Result<Self> {
        let mut lex = Lexer::new(src, pos);
        let tok = lex.next_token()?;
        Ok(Self { src, lex, tok })
    }

    /// A token's text.
    pub(crate) fn text(&self, t: Token) -> &'a str {
        self.src.get(t.start..t.end).unwrap_or_default()
    }

    /// Moves to the next token.
    pub(crate) fn advance(&mut self) -> Result<()> {
        self.tok = self.lex.next_token()?;
        Ok(())
    }

    /// The token after the current one, without moving.
    pub(crate) fn peek(&self) -> Result<Token> {
        let mut lex = self.lex;
        lex.next_token()
    }

    /// An error at the current token: the grammar needed `expected`.
    pub(crate) fn expected(&self, expected: &'static str) -> Error {
        let found = match self.tok.kind {
            Kind::Eof => "the end of the page".to_owned(),
            _ => format!("`{}`", self.text(self.tok)),
        };
        self.error(ReadProblem::Expected { expected, found })
    }

    /// An error at the current token.
    pub(crate) fn error(&self, problem: ReadProblem) -> Error {
        read_error(self.src.as_bytes(), self.tok.start, problem)
    }

    /// Whether the current token is the punctuation `p`.
    pub(crate) fn is(&self, p: u8) -> bool {
        self.tok.kind == Kind::Punct(p)
    }

    /// Takes the punctuation `p`, else an error naming `what`.
    pub(crate) fn expect(&mut self, p: u8, what: &'static str) -> Result<()> {
        if !self.is(p) {
            return Err(self.expected(what));
        }
        self.advance()
    }

    /// Takes a token of `kind`, returning it, else an error naming `what`.
    pub(crate) fn expect_kind(&mut self, kind: Kind, what: &'static str) -> Result<Token> {
        let t = self.tok;
        if t.kind != kind {
            return Err(self.expected(what));
        }
        if kind != Kind::Eof {
            self.advance()?;
        }
        Ok(t)
    }

    /// Takes a name, returning its text.
    pub(crate) fn name(&mut self, what: &'static str) -> Result<&'a str> {
        let t = self.expect_kind(Kind::Name, what)?;
        Ok(self.text(t))
    }

    /// Takes the keyword `word`.
    pub(crate) fn keyword(&mut self, word: &'static str) -> Result<()> {
        if self.tok.kind != Kind::Name || self.text(self.tok) != word {
            return Err(self.expected(word));
        }
        self.advance()
    }

    /// Takes a string, decoded.
    pub(crate) fn string(&mut self, what: &'static str) -> Result<String> {
        let t = self.expect_kind(Kind::Str, what)?;
        decode_string(self.src, t.start, t.end)
    }

    /// A `local` statement: a require or the paging join.
    pub(crate) fn local(&mut self, page: &mut Page) -> Result<()> {
        let start = self.tok.start;
        self.advance()?;
        if self.tok.kind == Kind::Name && self.text(self.tok) == "function" {
            if !self.src.get(start..).is_some_and(|rest| rest.starts_with(JOIN_SOURCE)) {
                return Err(read_error(self.src.as_bytes(), start, ReadProblem::UnknownFunction));
            }
            self.lex.seek(start + JOIN_SOURCE.len());
            self.advance()?;
            page.join = true;
            return Ok(());
        }
        let local = self.name("a local's name")?.to_owned();
        self.expect(b'=', "`=`")?;
        self.keyword(REQUIRE_FN)?;
        self.expect(b'(', "`(`")?;
        let path = self.string("a require path")?;
        self.expect(b')', "`)`")?;
        page.requires.push(Require { local, path });
        Ok(())
    }

    /// `export type K = <type>` and the `local k: K = <value>` after it.
    pub(crate) fn typed_local(&mut self, calls: Calls) -> Result<TypedLocal> {
        self.keyword("export")?;
        self.keyword("type")?;
        let type_name = self.name("a type's name")?.to_owned();
        self.expect(b'=', "`=`")?;
        let ty = self.ty()?;
        self.keyword("local")?;
        let local = self.name("a local's name")?.to_owned();
        self.expect(b':', "`:` (the local of an exported type)")?;
        let at = self.tok;
        if self.name("a type's name")? != type_name {
            return Err(read_error(
                self.src.as_bytes(),
                at.start,
                ReadProblem::UntypedLocal(local),
            ));
        }
        self.expect(b'=', "`=`")?;
        let value = self.expr(calls)?;
        Ok(TypedLocal {
            type_name,
            ty,
            local,
            value,
        })
    }

    /// An expression. `calls`: the joins the page defines.
    pub(crate) fn expr(&mut self, calls: Calls) -> Result<Value> {
        let t = self.tok;
        match t.kind {
            Kind::Punct(b'{') => Ok(self.table(calls)?.into_value()),
            Kind::Number | Kind::Punct(b'-') => Ok(Value::Number(self.number()?)),
            Kind::Str => Ok(Value::Str(self.string("a string")?)),
            Kind::Name => self.name_expr(calls),
            _ => Err(self.expected("a value")),
        }
    }

    /// A number, with its sign.
    pub(crate) fn number(&mut self) -> Result<Number> {
        let negative = self.is(b'-');
        if negative {
            self.advance()?;
        }
        let t = self.expect_kind(Kind::Number, "a number")?;
        let text = self.text(t);
        let n = Number::parse(text)
            .ok_or_else(|| read_error(self.src.as_bytes(), t.start, ReadProblem::BadNumber(text.to_owned())))?;
        Ok(if negative { n.negated() } else { n })
    }

    /// An expression that starts with a name: a keyword value, a require, a join or a local.
    pub(crate) fn name_expr(&mut self, calls: Calls) -> Result<Value> {
        let word = self.text(self.tok);
        let value = match word {
            "nil" => Value::Nil,
            "true" => Value::Bool(true),
            "false" => Value::Bool(false),
            _ => {
                let next = self.peek()?;
                return match next.kind {
                    Kind::Punct(b'(') if word == REQUIRE_FN => {
                        self.advance()?;
                        self.advance()?;
                        let path = self.string("a require path")?;
                        self.expect(b')', "`)`")?;
                        Ok(Value::Expr(Expr::Require(path)))
                    }
                    Kind::Punct(b'(') if calls.join && word == JOIN_FN => self.join_call(),
                    Kind::Punct(b'(') if calls.rejoin && word == REJOIN_FN => self.rejoin_call(),
                    Kind::Punct(b'(') if calls.rejoin && word == JOIN_STRINGS_FN => self.strings_call(),
                    Kind::Punct(b'(') if calls.rejoin && word == ANCHOR_FN => self.anchor_call(),
                    Kind::Punct(b'(') => Err(self.error(ReadProblem::UnknownCall(word.to_owned()))),
                    Kind::Punct(b'.') => Err(self.error(ReadProblem::SliceOutsideJoin)),
                    _ => {
                        self.advance()?;
                        Ok(Value::Expr(Expr::Local(word.to_owned())))
                    }
                };
            }
        };
        self.advance()?;
        Ok(value)
    }

    /// `join({ A.k, B.k })`, from `join`.
    pub(crate) fn join_call(&mut self) -> Result<Value> {
        self.advance()?;
        self.expect(b'(', "`(`")?;
        self.expect(b'{', "`{`")?;
        let mut slices = Vec::new();
        while !self.is(b'}') {
            let local = self.name("a page's local")?.to_owned();
            self.expect(b'.', "`.`")?;
            let key = self.name("a row list's key")?.to_owned();
            slices.push(Slice { local, key });
            if !self.is(b'}') {
                self.expect(b',', "`,` or `}`")?;
            }
        }
        self.advance()?;
        self.expect(b')', "`)`")?;
        Ok(Value::Expr(Expr::Join(slices)))
    }

    /// The rebasing join's source, from its first `type`: byte for byte [`REJOIN_SOURCE`].
    pub(crate) fn rejoin_source(&mut self, page: &mut Page) -> Result<()> {
        let start = self.tok.start;
        if !self
            .src
            .get(start..)
            .is_some_and(|rest| rest.starts_with(REJOIN_SOURCE))
        {
            return Err(read_error(self.src.as_bytes(), start, ReadProblem::UnknownSource));
        }
        self.lex.seek(start + REJOIN_SOURCE.len());
        self.advance()?;
        page.rejoin = true;
        Ok(())
    }

    /// `rejoin("Key")`, from `rejoin`.
    pub(crate) fn rejoin_call(&mut self) -> Result<Value> {
        self.advance()?;
        self.expect(b'(', "`(`")?;
        let key = self.string("a row list's key")?;
        self.expect(b')', "`)`")?;
        Ok(Value::Expr(Expr::Rejoin(key)))
    }

    /// `joinStrings()`, from `joinStrings`.
    pub(crate) fn strings_call(&mut self) -> Result<Value> {
        self.advance()?;
        self.expect(b'(', "`(`")?;
        self.expect(b')', "`)`")?;
        Ok(Value::Expr(Expr::JoinStrings))
    }

    /// `anchor("<element id>", "<list>", <index>)`, from `anchor`.
    pub(crate) fn anchor_call(&mut self) -> Result<Value> {
        self.advance()?;
        self.expect(b'(', "`(`")?;
        let element = self.string("an element's id")?;
        self.expect(b',', "`,`")?;
        let list = self.string("a row list's key")?;
        self.expect(b',', "`,`")?;
        let at = self.tok;
        let number = self.number()?;
        let value = number.value();
        if value.fract() != 0.0 || value < 1.0 {
            return Err(read_error(
                self.src.as_bytes(),
                at.start,
                ReadProblem::BadNumber(format!("{value}")),
            ));
        }
        self.expect(b')', "`)`")?;
        // Checked whole and at least 1 above; a row index is far below i64's range.
        #[allow(clippy::cast_possible_truncation)]
        let index = value as i64;
        Ok(Value::Expr(Expr::Anchor(Anchor { element, list, index })))
    }
}
