//! The regular expressions a run uses, compiled once by [`Patterns::new`] and passed down: discovery's (and
//! `PLAIN_LUAU`) are the whichsuites crate's, the one port of run_suites.py's; [`Patterns::fail_line`] is the one
//! pattern only the runner applies. A pattern Python applies with `match` starts with `^`.

use regex::Regex;
use whichsuites::py::re::compile;

/// `FAIL_LINE` (studio/gates/run_suites.py:76): a suite's output line that fails it.
const FAIL_LINE: &str = r"^\s*FAIL\b";

/// The compiled patterns.
#[derive(Debug)]
pub struct Patterns {
    /// Discovery's patterns and `PLAIN_LUAU` (whichsuites).
    pub which: whichsuites::patterns::Patterns,
    /// `FAIL_LINE.match`.
    pub fail_line: Regex,
}

impl Patterns {
    /// Compiles every pattern.
    ///
    /// # Errors
    /// Never for these texts; a regex error would be a bug in a constant.
    pub fn new() -> Result<Self, regex::Error> {
        Ok(Self {
            which: whichsuites::patterns::Patterns::new()?,
            fail_line: compile(FAIL_LINE)?,
        })
    }
}
