//! The parser's statements: `local`, `function`, `do`, `while`, `repeat`, `if`, both `for`s, `return`, `break`,
//! `continue`, type declarations, assignments, compound assignments and calls.

use std::sync::Arc;

use crate::ast::{BinOp, Expr, ExprKind, FuncBody, Stmt, StmtKind};
use crate::parse::{ParseError, Parser};
use crate::token::{Sym, Tok, kw};

/// Words that start a statement only where a name can't (`continue`, `type`, `export`).
const CONTINUE: &str = "continue";
const TYPE: &str = "type";
const EXPORT: &str = "export";
/// A method's implicit first parameter.
const SELF: &str = "self";

impl Parser {
    /// One statement and an optional `;`.
    pub(crate) fn statement(&mut self) -> Result<Stmt, ParseError> {
        let start = self.peek().start;
        let kind = self.statement_kind()?;
        self.eat_sym(Sym::Semi);
        Ok(Stmt {
            kind,
            span: self.span_from(start),
        })
    }

    fn statement_kind(&mut self) -> Result<StmtKind, ParseError> {
        let word = match &self.peek().tok {
            Tok::Name(n) => n.clone(),
            _ => return self.expression_statement(),
        };
        let next_is_name = matches!(self.peek_at(1), Tok::Name(_));
        match word.as_str() {
            kw::LOCAL => self.local_statement(),
            kw::FUNCTION => self.function_statement(),
            kw::DO => {
                self.advance();
                let body = self.block()?;
                self.expect_word(kw::END)?;
                Ok(StmtKind::Do(body))
            }
            kw::WHILE => {
                self.advance();
                let cond = self.expr()?;
                self.expect_word(kw::DO)?;
                let body = self.block()?;
                self.expect_word(kw::END)?;
                Ok(StmtKind::While(cond, body))
            }
            kw::REPEAT => {
                self.advance();
                let body = self.block()?;
                self.expect_word(kw::UNTIL)?;
                Ok(StmtKind::Repeat(body, self.expr()?))
            }
            kw::IF => self.if_statement(),
            kw::FOR => self.for_statement(),
            kw::RETURN => self.return_statement(),
            kw::BREAK => {
                self.advance();
                Ok(StmtKind::Jump)
            }
            CONTINUE if !self.continues_as_expression() => {
                self.advance();
                Ok(StmtKind::Jump)
            }
            TYPE if next_is_name => self.type_declaration(),
            EXPORT if matches!(self.peek_at(1), Tok::Name(n) if n == TYPE) => {
                self.advance();
                self.type_declaration()
            }
            _ => self.expression_statement(),
        }
    }

    /// Whether a leading `continue` is a name in an expression statement (`continue = 1`, `continue()`).
    fn continues_as_expression(&self) -> bool {
        matches!(
            self.peek_at(1),
            Tok::Sym(Sym::Assign | Sym::LParen | Sym::Dot | Sym::LBracket | Sym::Colon | Sym::Comma | Sym::Compound(_))
        )
    }

    fn local_statement(&mut self) -> Result<StmtKind, ParseError> {
        self.advance();
        if self.eat_word(kw::FUNCTION) {
            let name = self.name()?;
            let body = self.func_body(self.last_end())?;
            return Ok(StmtKind::LocalFunction(name, body));
        }
        let mut names = vec![self.name()?];
        self.skip_annotation()?;
        while self.eat_sym(Sym::Comma) {
            names.push(self.name()?);
            self.skip_annotation()?;
        }
        let values = if self.eat_sym(Sym::Assign) {
            self.expr_list()?
        } else {
            Vec::new()
        };
        Ok(StmtKind::Local(names, values))
    }

    fn function_statement(&mut self) -> Result<StmtKind, ParseError> {
        let start = self.peek().start;
        self.advance();
        let name_start = self.peek().start;
        let mut target = Expr {
            kind: ExprKind::Name(self.name()?),
            span: self.span_from(name_start),
        };
        let method = loop {
            let colon = self.is_sym(Sym::Colon);
            if !(colon || self.is_sym(Sym::Dot)) {
                break false;
            }
            self.advance();
            let key_start = self.peek().start;
            let key = Expr {
                kind: ExprKind::Str(self.name()?),
                span: self.span_from(key_start),
            };
            target = Expr {
                kind: ExprKind::Index(Box::new(target), Box::new(key)),
                span: self.span_from(name_start),
            };
            if colon {
                break true;
            }
        };
        let receiver = method.then_some(SELF);
        Ok(StmtKind::Function(target, self.func_body_with(start, receiver)?))
    }

    /// A function's generics, parameters, return type and body, through its `end`; `start` is where it began.
    pub(crate) fn func_body(&mut self, start: usize) -> Result<Arc<FuncBody>, ParseError> {
        self.func_body_with(start, None)
    }

    /// A function body whose first parameter is `receiver` when it is a method (`function a:b()`'s `self`).
    fn func_body_with(&mut self, start: usize, receiver: Option<&str>) -> Result<Arc<FuncBody>, ParseError> {
        self.skip_generics()?;
        self.expect_sym(Sym::LParen)?;
        let mut params: Vec<String> = receiver.map(str::to_owned).into_iter().collect();
        let mut vararg = false;
        while !self.is_sym(Sym::RParen) {
            if self.eat_sym(Sym::Dots) {
                vararg = true;
                self.skip_annotation()?;
                break;
            }
            params.push(self.name()?);
            self.skip_annotation()?;
            if !self.eat_sym(Sym::Comma) {
                break;
            }
        }
        self.expect_sym(Sym::RParen)?;
        self.skip_annotation()?;
        let body = self.block()?;
        self.expect_word(kw::END)?;
        Ok(Arc::new(FuncBody {
            params,
            vararg,
            body,
            span: self.span_from(start),
        }))
    }

    fn if_statement(&mut self) -> Result<StmtKind, ParseError> {
        self.advance();
        let mut arms = Vec::new();
        loop {
            let cond = self.expr()?;
            self.expect_word(kw::THEN)?;
            arms.push((cond, self.block()?));
            if !self.eat_word(kw::ELSEIF) {
                break;
            }
        }
        let otherwise = if self.eat_word(kw::ELSE) {
            self.block()?
        } else {
            Vec::new()
        };
        self.expect_word(kw::END)?;
        Ok(StmtKind::If(arms, otherwise))
    }

    fn for_statement(&mut self) -> Result<StmtKind, ParseError> {
        self.advance();
        let mut names = vec![self.name()?];
        self.skip_annotation()?;
        if self.eat_sym(Sym::Assign) {
            let range = self.expr_list()?;
            self.expect_word(kw::DO)?;
            let body = self.block()?;
            self.expect_word(kw::END)?;
            return Ok(StmtKind::NumericFor(names.remove(0), range, body));
        }
        while self.eat_sym(Sym::Comma) {
            names.push(self.name()?);
            self.skip_annotation()?;
        }
        self.expect_word(kw::IN)?;
        let exprs = self.expr_list()?;
        self.expect_word(kw::DO)?;
        let body = self.block()?;
        self.expect_word(kw::END)?;
        Ok(StmtKind::GenericFor(names, exprs, body))
    }

    fn return_statement(&mut self) -> Result<StmtKind, ParseError> {
        self.advance();
        let ends = match &self.peek().tok {
            Tok::Eof | Tok::Sym(Sym::Semi) => true,
            Tok::Name(n) => matches!(n.as_str(), kw::END | kw::ELSE | kw::ELSEIF | kw::UNTIL),
            _ => false,
        };
        Ok(StmtKind::Return(if ends { Vec::new() } else { self.expr_list()? }))
    }

    fn type_declaration(&mut self) -> Result<StmtKind, ParseError> {
        self.advance();
        self.name()?;
        self.skip_generics()?;
        self.expect_sym(Sym::Assign)?;
        self.skip_type()?;
        Ok(StmtKind::TypeDecl)
    }

    fn expression_statement(&mut self) -> Result<StmtKind, ParseError> {
        let first = self.suffixed_expr()?;
        if let Tok::Sym(Sym::Compound(op)) = self.peek().tok {
            self.advance();
            return Ok(StmtKind::Compound(BinOp::from(op), first, self.expr()?));
        }
        if self.is_sym(Sym::Assign) || self.is_sym(Sym::Comma) {
            let mut targets = vec![first];
            while self.eat_sym(Sym::Comma) {
                targets.push(self.suffixed_expr()?);
            }
            self.expect_sym(Sym::Assign)?;
            return Ok(StmtKind::Assign(targets, self.expr_list()?));
        }
        match first.kind {
            ExprKind::Call(..) | ExprKind::Method(..) => Ok(StmtKind::Call(first)),
            _ => Err((first.span.start, "expected a call or an assignment".to_owned())),
        }
    }
}
