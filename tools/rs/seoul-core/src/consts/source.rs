//! A datum row: [`PyDatum`] names the Python module value a Rust constant ports (its Python name, file and line, and
//! what the constant holds, [`PyValue`]). The rows are data for the drift test (`tests/consts.rs`, which reads the
//! Python text in tests only); the tool never reads a `.py` file, and a constant's fingerprint is the crate's code hash.

/// What a datum's Rust constant holds, as the Python assigns it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub enum PyValue {
    /// A float literal.
    Float(f64),
    /// An int literal.
    Int(i64),
    /// A string literal.
    Str(&'static str),
    /// A tuple of string literals.
    Strs(&'static [&'static str]),
    /// An expression over other names, its text as the Python writes it (whitespace aside); the Rust constant
    /// computes the same expression.
    Expr(&'static str),
    /// An expression whose last operand is this string literal (`_K + "TowerBand"`).
    Tail(&'static str),
    /// A call whose one argument is this string literal (`kit("BAND_H")`).
    CallOf(&'static str),
    /// A function (`def name(...)`), whose body the Rust function mirrors.
    Function,
}

/// One module-level Python value a Rust constant ports.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PyDatum {
    /// The Python name (the Rust constant's).
    pub name: &'static str,
    /// The file, under the repo.
    pub file: &'static str,
    /// The line its statement starts on (1-based).
    pub line: usize,
    /// For a tuple or a call (`Family(...)`), the position of this datum's item in it.
    pub item: Option<usize>,
    /// What the Rust constant holds.
    pub value: PyValue,
}
