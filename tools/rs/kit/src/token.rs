//! The tokens the tokenizer ([`crate::lex`]) makes: names, numbers, strings, symbols, and their byte spans.

/// A symbol token.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Sym {
    /// `+`
    Plus,
    /// `-`
    Minus,
    /// `*`
    Star,
    /// `/`
    Slash,
    /// `//`
    DSlash,
    /// `%`
    Percent,
    /// `^`
    Caret,
    /// `#`
    Hash,
    /// `==`
    Eq,
    /// `~=`
    Ne,
    /// `<=`
    Le,
    /// `>=`
    Ge,
    /// `<`
    Lt,
    /// `>`
    Gt,
    /// `=`
    Assign,
    /// `(`
    LParen,
    /// `)`
    RParen,
    /// `{`
    LBrace,
    /// `}`
    RBrace,
    /// `[`
    LBracket,
    /// `]`
    RBracket,
    /// `::`
    DColon,
    /// `;`
    Semi,
    /// `:`
    Colon,
    /// `,`
    Comma,
    /// `.`
    Dot,
    /// `..`
    Concat,
    /// `...`
    Dots,
    /// `->` (types)
    Arrow,
    /// `|` (types)
    Pipe,
    /// `&` (types)
    Amp,
    /// `?` (types)
    Question,
    /// `+=`, `-=`, `*=`, `/=`, `//=`, `%=`, `^=`, `..=`: the operator's own symbol.
    Compound(CompoundOp),
}

/// The operator of a compound assignment.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum CompoundOp {
    /// `+=`
    Add,
    /// `-=`
    Sub,
    /// `*=`
    Mul,
    /// `/=`
    Div,
    /// `//=`
    FloorDiv,
    /// `%=`
    Mod,
    /// `^=`
    Pow,
    /// `..=`
    Concat,
}

/// A token's kind and value.
#[derive(Debug, Clone, PartialEq)]
pub enum Tok {
    /// A name or keyword.
    Name(String),
    /// A number literal's value.
    Number(f64),
    /// A string literal's decoded text.
    Str(String),
    /// An interpolated string (its value is only known when Kit runs).
    Interp,
    /// A symbol.
    Sym(Sym),
    /// The end of the text.
    Eof,
}

/// A token and its byte span.
#[derive(Debug, Clone, PartialEq)]
pub struct Token {
    /// What it is.
    pub tok: Tok,
    /// Its first byte.
    pub start: usize,
    /// One past its last byte.
    pub end: usize,
}

/// Luau's reserved words, by name.
pub mod kw {
    /// `and`
    pub const AND: &str = "and";
    /// `break`
    pub const BREAK: &str = "break";
    /// `do`
    pub const DO: &str = "do";
    /// `else`
    pub const ELSE: &str = "else";
    /// `elseif`
    pub const ELSEIF: &str = "elseif";
    /// `end`
    pub const END: &str = "end";
    /// `false`
    pub const FALSE: &str = "false";
    /// `for`
    pub const FOR: &str = "for";
    /// `function`
    pub const FUNCTION: &str = "function";
    /// `if`
    pub const IF: &str = "if";
    /// `in`
    pub const IN: &str = "in";
    /// `local`
    pub const LOCAL: &str = "local";
    /// `nil`
    pub const NIL: &str = "nil";
    /// `not`
    pub const NOT: &str = "not";
    /// `or`
    pub const OR: &str = "or";
    /// `repeat`
    pub const REPEAT: &str = "repeat";
    /// `return`
    pub const RETURN: &str = "return";
    /// `then`
    pub const THEN: &str = "then";
    /// `true`
    pub const TRUE: &str = "true";
    /// `until`
    pub const UNTIL: &str = "until";
    /// `while`
    pub const WHILE: &str = "while";
}

/// Luau's reserved words, which can't be names.
pub const KEYWORDS: [&str; 21] = [
    kw::AND,
    kw::BREAK,
    kw::DO,
    kw::ELSE,
    kw::ELSEIF,
    kw::END,
    kw::FALSE,
    kw::FOR,
    kw::FUNCTION,
    kw::IF,
    kw::IN,
    kw::LOCAL,
    kw::NIL,
    kw::NOT,
    kw::OR,
    kw::REPEAT,
    kw::RETURN,
    kw::THEN,
    kw::TRUE,
    kw::UNTIL,
    kw::WHILE,
];
