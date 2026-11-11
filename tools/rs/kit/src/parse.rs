//! The parser's core: a recursive-descent reader of Luau's full grammar, so every statement's span is exact whether
//! or not its value is static. Statements are in [`crate::parse_stmt`], expressions in [`crate::parse_expr`], type
//! annotations (read and dropped) in [`crate::parse_type`].

use crate::ast::{Expr, Span, Stmt};
use crate::token::{KEYWORDS, Sym, Tok, Token, kw};

/// A parse error: the byte offset and the reason.
pub type ParseError = (usize, String);

/// The parser's state: the tokens and the position.
pub struct Parser {
    tokens: Vec<Token>,
    pos: usize,
}

/// Parses a module's tokens into its statements.
pub fn parse_module(tokens: Vec<Token>) -> Result<Vec<Stmt>, ParseError> {
    let mut parser = Parser { tokens, pos: 0 };
    let block = parser.block()?;
    if !matches!(parser.peek().tok, Tok::Eof) {
        return Err(parser.unexpected("a statement"));
    }
    Ok(block)
}

impl Parser {
    /// The next token (the end token once past it).
    pub(crate) fn peek(&self) -> &Token {
        let last = self.tokens.len().saturating_sub(1);
        &self.tokens[self.pos.min(last)]
    }

    /// The token `ahead` past the next one.
    pub(crate) fn peek_at(&self, ahead: usize) -> &Tok {
        let last = self.tokens.len().saturating_sub(1);
        &self.tokens[(self.pos + ahead).min(last)].tok
    }

    /// Takes the next token.
    pub(crate) fn advance(&mut self) -> Token {
        let token = self.peek().clone();
        if self.pos < self.tokens.len() {
            self.pos += 1;
        }
        token
    }

    /// The end of the last token taken.
    pub(crate) fn last_end(&self) -> usize {
        self.pos
            .checked_sub(1)
            .and_then(|i| self.tokens.get(i))
            .map_or(0, |t| t.end)
    }

    /// The span from `start` to the end of the last token taken.
    pub(crate) fn span_from(&self, start: usize) -> Span {
        Span {
            start,
            end: self.last_end(),
        }
    }

    /// Whether the next token is `sym`.
    pub(crate) fn is_sym(&self, sym: Sym) -> bool {
        self.peek().tok == Tok::Sym(sym)
    }

    /// Whether the next token is the name or keyword `word`.
    pub(crate) fn is_word(&self, word: &str) -> bool {
        matches!(&self.peek().tok, Tok::Name(n) if n == word)
    }

    /// Takes the next token if it is `sym`; whether it did.
    pub(crate) fn eat_sym(&mut self, sym: Sym) -> bool {
        let found = self.is_sym(sym);
        if found {
            self.advance();
        }
        found
    }

    /// Takes the next token if it is `word`; whether it did.
    pub(crate) fn eat_word(&mut self, word: &str) -> bool {
        let found = self.is_word(word);
        if found {
            self.advance();
        }
        found
    }

    /// Takes `sym`, or fails naming it.
    pub(crate) fn expect_sym(&mut self, sym: Sym) -> Result<(), ParseError> {
        if self.eat_sym(sym) {
            Ok(())
        } else {
            Err(self.unexpected(&format!("{sym:?}")))
        }
    }

    /// Takes `word`, or fails naming it.
    pub(crate) fn expect_word(&mut self, word: &str) -> Result<(), ParseError> {
        if self.eat_word(word) {
            Ok(())
        } else {
            Err(self.unexpected(&format!("`{word}`")))
        }
    }

    /// A name that isn't a keyword.
    pub(crate) fn name(&mut self) -> Result<String, ParseError> {
        match &self.peek().tok {
            Tok::Name(n) if !KEYWORDS.contains(&n.as_str()) => {
                let n = n.clone();
                self.advance();
                Ok(n)
            }
            _ => Err(self.unexpected("a name")),
        }
    }

    /// The error at the next token: `wanted` was expected there.
    pub(crate) fn unexpected(&self, wanted: &str) -> ParseError {
        let token = self.peek();
        (token.start, format!("expected {wanted}, found {:?}", token.tok))
    }

    /// Statements up to a block's end (`end`, `else`, `elseif`, `until` or the end of the text).
    pub(crate) fn block(&mut self) -> Result<Vec<Stmt>, ParseError> {
        let mut out = Vec::new();
        loop {
            let ends = match &self.peek().tok {
                Tok::Eof => true,
                Tok::Name(n) => matches!(n.as_str(), kw::END | kw::ELSE | kw::ELSEIF | kw::UNTIL),
                _ => false,
            };
            if ends {
                return Ok(out);
            }
            if self.eat_sym(Sym::Semi) {
                continue;
            }
            out.push(self.statement()?);
        }
    }

    /// Expressions separated by commas.
    pub(crate) fn expr_list(&mut self) -> Result<Vec<Expr>, ParseError> {
        let mut out = vec![self.expr()?];
        while self.eat_sym(Sym::Comma) {
            out.push(self.expr()?);
        }
        Ok(out)
    }
}
