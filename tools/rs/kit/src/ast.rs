//! The syntax tree the parser builds: Luau's statements and expressions, each with its byte span. Type annotations
//! are read and dropped; they never change a value.

use std::sync::Arc;

use crate::token::CompoundOp;

/// A byte span in one file.
#[derive(Debug, Clone, Copy, PartialEq, Eq, PartialOrd, Ord)]
pub struct Span {
    /// The first byte.
    pub start: usize,
    /// One past the last byte.
    pub end: usize,
}

/// A binary operator.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum BinOp {
    /// `+`
    Add,
    /// `-`
    Sub,
    /// `*`
    Mul,
    /// `/`
    Div,
    /// `//`
    FloorDiv,
    /// `%`
    Mod,
    /// `^`
    Pow,
    /// `..`
    Concat,
    /// `==`, `~=`, `<`, `<=`, `>`, `>=`
    Compare,
    /// `and`
    And,
    /// `or`
    Or,
}

impl From<CompoundOp> for BinOp {
    fn from(op: CompoundOp) -> Self {
        match op {
            CompoundOp::Add => Self::Add,
            CompoundOp::Sub => Self::Sub,
            CompoundOp::Mul => Self::Mul,
            CompoundOp::Div => Self::Div,
            CompoundOp::FloorDiv => Self::FloorDiv,
            CompoundOp::Mod => Self::Mod,
            CompoundOp::Pow => Self::Pow,
            CompoundOp::Concat => Self::Concat,
        }
    }
}

/// A unary operator.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum UnOp {
    /// `-`
    Neg,
    /// `not`
    Not,
    /// `#`
    Len,
}

/// An expression and its span.
#[derive(Debug, Clone)]
pub struct Expr {
    /// What it is.
    pub kind: ExprKind,
    /// Where.
    pub span: Span,
}

/// An expression's kind.
#[derive(Debug, Clone)]
pub enum ExprKind {
    /// `nil`
    Nil,
    /// `true` or `false`
    Bool(bool),
    /// A number literal.
    Number(f64),
    /// A string literal.
    Str(String),
    /// An interpolated string.
    Interp,
    /// `...`
    Vararg,
    /// A function literal.
    Function(Arc<FuncBody>),
    /// A table constructor.
    Table(Vec<Field>),
    /// A name.
    Name(String),
    /// `base[key]`, and `base.name` with the name as a string key.
    Index(Box<Expr>, Box<Expr>),
    /// `callee(args)`.
    Call(Box<Expr>, Vec<Expr>),
    /// `receiver:method(args)`.
    Method(Box<Expr>, String, Vec<Expr>),
    /// A binary operation.
    Binary(BinOp, Box<Expr>, Box<Expr>),
    /// A unary operation.
    Unary(UnOp, Box<Expr>),
    /// `(e)`, which keeps one value.
    Paren(Box<Expr>),
    /// `if c then a elseif c2 then b else d`: the arms, then the else.
    IfElse(Vec<(Expr, Expr)>, Box<Expr>),
}

/// A table constructor's field and its span.
#[derive(Debug, Clone)]
pub struct Field {
    /// What it is.
    pub kind: FieldKind,
    /// Where: the key (if any) and the value.
    pub span: Span,
}

/// A table field's kind.
#[derive(Debug, Clone)]
pub enum FieldKind {
    /// A positional value.
    Item(Expr),
    /// `name = value`.
    Named(String, Expr),
    /// `[key] = value`.
    Keyed(Expr, Expr),
}

/// A function's parameters and body.
#[derive(Debug)]
pub struct FuncBody {
    /// The named parameters.
    pub params: Vec<String>,
    /// Whether it takes `...` after them.
    pub vararg: bool,
    /// The body.
    pub body: Vec<Stmt>,
    /// The whole function, from `function` to `end`.
    pub span: Span,
}

/// A statement and its span.
#[derive(Debug, Clone)]
pub struct Stmt {
    /// What it is.
    pub kind: StmtKind,
    /// Where.
    pub span: Span,
}

/// A statement's kind.
#[derive(Debug, Clone)]
pub enum StmtKind {
    /// `local a, b = e1, e2`.
    Local(Vec<String>, Vec<Expr>),
    /// `local function name`.
    LocalFunction(String, Arc<FuncBody>),
    /// `function a.b.c` or `function a.b:c` (the method name joined as the last key).
    Function(Expr, Arc<FuncBody>),
    /// `targets = values`.
    Assign(Vec<Expr>, Vec<Expr>),
    /// `target op= value`.
    Compound(BinOp, Expr, Expr),
    /// A call on its own.
    Call(Expr),
    /// `do ... end`.
    Do(Vec<Stmt>),
    /// `while c do ... end`.
    While(Expr, Vec<Stmt>),
    /// `repeat ... until c`.
    Repeat(Vec<Stmt>, Expr),
    /// `if c then ... elseif ... else ... end`: the arms, then the else block.
    If(Vec<(Expr, Vec<Stmt>)>, Vec<Stmt>),
    /// `for v = a, b, c do ... end`.
    NumericFor(String, Vec<Expr>, Vec<Stmt>),
    /// `for a, b in exprs do ... end`.
    GenericFor(Vec<String>, Vec<Expr>, Vec<Stmt>),
    /// `return values`.
    Return(Vec<Expr>),
    /// `break` or `continue`.
    Jump,
    /// `type T = ...` or `export type T = ...`.
    TypeDecl,
}
