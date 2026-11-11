//! The parser's type annotations, read and dropped: `: T` after a local, parameter or function, `<T>` generics,
//! `type T = ...` declarations and `::` casts. Types never change a value, so only their extent matters.

use crate::parse::{ParseError, Parser};
use crate::token::{Sym, Tok, kw};

/// The name of Luau's `typeof(expr)` type.
const TYPEOF: &str = "typeof";

/// A bracket's closer.
fn closer(open: Sym) -> Option<Sym> {
    match open {
        Sym::LParen => Some(Sym::RParen),
        Sym::LBrace => Some(Sym::RBrace),
        Sym::LBracket => Some(Sym::RBracket),
        Sym::Lt => Some(Sym::Gt),
        _ => None,
    }
}

impl Parser {
    /// `: T`, if a colon is next.
    pub(crate) fn skip_annotation(&mut self) -> Result<(), ParseError> {
        if self.eat_sym(Sym::Colon) {
            self.skip_type()?;
        }
        Ok(())
    }

    /// `<...>` generics, if a `<` is next.
    pub(crate) fn skip_generics(&mut self) -> Result<(), ParseError> {
        if self.is_sym(Sym::Lt) {
            self.skip_balanced()?;
        }
        Ok(())
    }

    /// A type: simple types joined by `|` or `&`, each with optional `?` suffixes.
    pub(crate) fn skip_type(&mut self) -> Result<(), ParseError> {
        let _leading = self.eat_sym(Sym::Pipe) || self.eat_sym(Sym::Amp);
        loop {
            self.skip_simple_type()?;
            while self.eat_sym(Sym::Question) {}
            if !(self.eat_sym(Sym::Pipe) || self.eat_sym(Sym::Amp)) {
                return Ok(());
            }
        }
    }

    fn skip_simple_type(&mut self) -> Result<(), ParseError> {
        match self.peek().tok.clone() {
            Tok::Sym(Sym::Lt) => {
                self.skip_balanced()?;
                self.skip_function_type()
            }
            Tok::Sym(Sym::LParen) => self.skip_function_type(),
            Tok::Sym(Sym::LBrace) => self.skip_balanced(),
            Tok::Sym(Sym::Dots) => {
                self.advance();
                self.skip_type()
            }
            Tok::Str(_) => {
                self.advance();
                Ok(())
            }
            Tok::Name(n) if n == TYPEOF && *self.peek_at(1) == Tok::Sym(Sym::LParen) => {
                self.advance();
                self.skip_balanced()
            }
            Tok::Name(n) if matches!(n.as_str(), kw::NIL | kw::TRUE | kw::FALSE) => {
                self.advance();
                Ok(())
            }
            Tok::Name(_) => {
                self.name()?;
                while self.eat_sym(Sym::Dot) {
                    self.name()?;
                }
                self.skip_generics()
            }
            _ => Err(self.unexpected("a type")),
        }
    }

    /// `(...)`, then `-> T` if an arrow follows (a function type; without one it is a parenthesized type).
    fn skip_function_type(&mut self) -> Result<(), ParseError> {
        if !self.is_sym(Sym::LParen) {
            return Err(self.unexpected("a function type's parameters"));
        }
        self.skip_balanced()?;
        if self.eat_sym(Sym::Arrow) {
            self.skip_type()?;
        }
        Ok(())
    }

    /// From an opening bracket (`(`, `{`, `[` or `<`) to its matching closer, nested brackets included.
    fn skip_balanced(&mut self) -> Result<(), ParseError> {
        let mut stack = Vec::new();
        loop {
            let token = self.advance();
            let Tok::Sym(sym) = token.tok else {
                if token.tok == Tok::Eof {
                    return Err((token.start, "unclosed bracket in a type".to_owned()));
                }
                continue;
            };
            if let Some(close) = closer(sym) {
                stack.push(close);
            } else if matches!(sym, Sym::RParen | Sym::RBrace | Sym::RBracket | Sym::Gt) {
                if stack.pop() != Some(sym) {
                    return Err((token.start, format!("mismatched {sym:?} in a type")));
                }
                if stack.is_empty() {
                    return Ok(());
                }
            }
            if stack.is_empty() {
                return Err((token.start, "expected a bracket opening a type".to_owned()));
            }
        }
    }
}
