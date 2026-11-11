//! The parser's expressions: Luau's operator precedence, suffixes (fields, indexes, calls, method calls), table
//! constructors, function literals, if-expressions and `::` casts.

use crate::ast::{BinOp, Expr, ExprKind, Field, FieldKind, UnOp};
use crate::parse::{ParseError, Parser};
use crate::token::{Sym, Tok, kw};

/// The priority unary operators bind with (Lua's `UNARY_PRIORITY`): above every binary operator but `^`.
const UNARY_PRIORITY: u8 = 8;
/// The lowest priority, where a whole expression starts.
const LOWEST_PRIORITY: u8 = 0;

/// A binary operator's token and its left and right priorities (Lua's `priority` table; right below left is
/// right-associative).
fn binary(tok: &Tok) -> Option<(BinOp, u8, u8)> {
    let op = match tok {
        Tok::Name(n) if n == kw::OR => (BinOp::Or, 1, 1),
        Tok::Name(n) if n == kw::AND => (BinOp::And, 2, 2),
        Tok::Sym(Sym::Eq | Sym::Ne | Sym::Lt | Sym::Le | Sym::Gt | Sym::Ge) => (BinOp::Compare, 3, 3),
        Tok::Sym(Sym::Concat) => (BinOp::Concat, 5, 4),
        Tok::Sym(Sym::Plus) => (BinOp::Add, 6, 6),
        Tok::Sym(Sym::Minus) => (BinOp::Sub, 6, 6),
        Tok::Sym(Sym::Star) => (BinOp::Mul, 7, 7),
        Tok::Sym(Sym::Slash) => (BinOp::Div, 7, 7),
        Tok::Sym(Sym::DSlash) => (BinOp::FloorDiv, 7, 7),
        Tok::Sym(Sym::Percent) => (BinOp::Mod, 7, 7),
        Tok::Sym(Sym::Caret) => (BinOp::Pow, 10, 9),
        _ => return None,
    };
    Some(op)
}

impl Parser {
    /// A whole expression.
    pub(crate) fn expr(&mut self) -> Result<Expr, ParseError> {
        self.sub_expr(LOWEST_PRIORITY)
    }

    /// An expression whose binary operators bind tighter than `limit`.
    fn sub_expr(&mut self, limit: u8) -> Result<Expr, ParseError> {
        let start = self.peek().start;
        let unary = match &self.peek().tok {
            Tok::Name(n) if n == kw::NOT => Some(UnOp::Not),
            Tok::Sym(Sym::Minus) => Some(UnOp::Neg),
            Tok::Sym(Sym::Hash) => Some(UnOp::Len),
            _ => None,
        };
        let mut left = match unary {
            Some(op) => {
                self.advance();
                let operand = self.sub_expr(UNARY_PRIORITY)?;
                Expr {
                    kind: ExprKind::Unary(op, Box::new(operand)),
                    span: self.span_from(start),
                }
            }
            None => self.simple_expr()?,
        };
        while let Some((op, left_priority, right_priority)) = binary(&self.peek().tok) {
            if left_priority <= limit {
                break;
            }
            self.advance();
            let right = self.sub_expr(right_priority)?;
            left = Expr {
                kind: ExprKind::Binary(op, Box::new(left), Box::new(right)),
                span: self.span_from(start),
            };
        }
        Ok(left)
    }

    /// A literal, constructor, function, if-expression or suffixed expression, then any `::` casts.
    fn simple_expr(&mut self) -> Result<Expr, ParseError> {
        let start = self.peek().start;
        let kind = match self.peek().tok.clone() {
            Tok::Number(v) => {
                self.advance();
                ExprKind::Number(v)
            }
            Tok::Str(s) => {
                self.advance();
                ExprKind::Str(s)
            }
            Tok::Interp => {
                self.advance();
                ExprKind::Interp
            }
            Tok::Sym(Sym::Dots) => {
                self.advance();
                ExprKind::Vararg
            }
            Tok::Sym(Sym::LBrace) => self.table()?,
            Tok::Name(n) => match n.as_str() {
                kw::NIL => self.word_kind(ExprKind::Nil),
                kw::TRUE => self.word_kind(ExprKind::Bool(true)),
                kw::FALSE => self.word_kind(ExprKind::Bool(false)),
                kw::FUNCTION => {
                    self.advance();
                    ExprKind::Function(self.func_body(start)?)
                }
                kw::IF => self.if_expr()?,
                _ => return self.suffixed_then_cast(),
            },
            _ => return self.suffixed_then_cast(),
        };
        let simple = Expr {
            kind,
            span: self.span_from(start),
        };
        self.cast(simple)
    }

    fn suffixed_then_cast(&mut self) -> Result<Expr, ParseError> {
        let expr = self.suffixed_expr()?;
        self.cast(expr)
    }

    fn word_kind(&mut self, kind: ExprKind) -> ExprKind {
        self.advance();
        kind
    }

    /// `e :: T` casts after `e`, which keep its value.
    fn cast(&mut self, expr: Expr) -> Result<Expr, ParseError> {
        while self.eat_sym(Sym::DColon) {
            self.skip_type()?;
        }
        Ok(expr)
    }

    fn if_expr(&mut self) -> Result<ExprKind, ParseError> {
        self.advance();
        let mut arms = Vec::new();
        loop {
            let cond = self.expr()?;
            self.expect_word(kw::THEN)?;
            arms.push((cond, self.expr()?));
            if !self.eat_word(kw::ELSEIF) {
                break;
            }
        }
        self.expect_word(kw::ELSE)?;
        Ok(ExprKind::IfElse(arms, Box::new(self.expr()?)))
    }

    /// A name or parenthesized expression, then its suffixes.
    pub(crate) fn suffixed_expr(&mut self) -> Result<Expr, ParseError> {
        let start = self.peek().start;
        let mut expr = if self.eat_sym(Sym::LParen) {
            let inner = self.expr()?;
            self.expect_sym(Sym::RParen)?;
            Expr {
                kind: ExprKind::Paren(Box::new(inner)),
                span: self.span_from(start),
            }
        } else {
            Expr {
                kind: ExprKind::Name(self.name()?),
                span: self.span_from(start),
            }
        };
        loop {
            let kind = match &self.peek().tok {
                Tok::Sym(Sym::Dot) => {
                    self.advance();
                    let key_start = self.peek().start;
                    let key = Expr {
                        kind: ExprKind::Str(self.name()?),
                        span: self.span_from(key_start),
                    };
                    ExprKind::Index(Box::new(expr), Box::new(key))
                }
                Tok::Sym(Sym::LBracket) => {
                    self.advance();
                    let key = self.expr()?;
                    self.expect_sym(Sym::RBracket)?;
                    ExprKind::Index(Box::new(expr), Box::new(key))
                }
                Tok::Sym(Sym::Colon) => {
                    self.advance();
                    let method = self.name()?;
                    let args = self.call_args()?;
                    ExprKind::Method(Box::new(expr), method, args)
                }
                Tok::Sym(Sym::LParen | Sym::LBrace) | Tok::Str(_) => {
                    let args = self.call_args()?;
                    ExprKind::Call(Box::new(expr), args)
                }
                _ => return Ok(expr),
            };
            expr = Expr {
                kind,
                span: self.span_from(start),
            };
        }
    }

    /// A call's arguments: `(list)`, one table constructor, or one string.
    fn call_args(&mut self) -> Result<Vec<Expr>, ParseError> {
        let start = self.peek().start;
        match self.peek().tok.clone() {
            Tok::Str(s) => {
                self.advance();
                Ok(vec![Expr {
                    kind: ExprKind::Str(s),
                    span: self.span_from(start),
                }])
            }
            Tok::Sym(Sym::LBrace) => {
                let kind = self.table()?;
                Ok(vec![Expr {
                    kind,
                    span: self.span_from(start),
                }])
            }
            _ => {
                self.expect_sym(Sym::LParen)?;
                let args = if self.is_sym(Sym::RParen) {
                    Vec::new()
                } else {
                    self.expr_list()?
                };
                self.expect_sym(Sym::RParen)?;
                Ok(args)
            }
        }
    }

    /// A table constructor, `{` to `}`.
    fn table(&mut self) -> Result<ExprKind, ParseError> {
        self.expect_sym(Sym::LBrace)?;
        let mut fields = Vec::new();
        while !self.is_sym(Sym::RBrace) {
            let start = self.peek().start;
            let kind = if self.eat_sym(Sym::LBracket) {
                let key = self.expr()?;
                self.expect_sym(Sym::RBracket)?;
                self.expect_sym(Sym::Assign)?;
                FieldKind::Keyed(key, self.expr()?)
            } else if matches!(self.peek().tok, Tok::Name(_)) && *self.peek_at(1) == Tok::Sym(Sym::Assign) {
                let name = self.name()?;
                self.advance();
                FieldKind::Named(name, self.expr()?)
            } else {
                FieldKind::Item(self.expr()?)
            };
            fields.push(Field {
                kind,
                span: self.span_from(start),
            });
            if !(self.eat_sym(Sym::Comma) || self.eat_sym(Sym::Semi)) {
                break;
            }
        }
        self.expect_sym(Sym::RBrace)?;
        Ok(ExprKind::Table(fields))
    }
}
