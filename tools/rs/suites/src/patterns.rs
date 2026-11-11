//! run_suites.py's regular expressions, compiled once by [`Patterns::new`] and passed down. Each keeps its Python
//! name and text; a pattern Python applies with `match` starts with `^`.

use regex::Regex;

use crate::py::re::compile;

/// The commands a suite header names (`TOOLS`).
const TOOLS: &str = "(?:luau|sh|python3)";

/// The compiled patterns.
#[derive(Debug)]
pub struct Patterns {
    /// `COMMENT_COMMAND.match`.
    pub comment_command: Regex,
    /// `DOCSTRING_COMMAND.match`.
    pub docstring_command: Regex,
    /// `INLINE_COMMAND.search`.
    pub inline_command: Regex,
    /// `CONTINUATION_PREFIX.sub`.
    pub continuation_prefix: Regex,
    /// `OPTIONAL_ARGS.sub`.
    pub optional_args: Regex,
    /// `SCRIPT.findall`.
    pub script: Regex,
    /// `PLAIN_LUAU.match`.
    pub plain_luau: Regex,
    /// `PLACEHOLDER.search`: a usage line in a helper's header (e.g. `<test>`), not a suite command.
    pub placeholder: Regex,
    /// `discover()`'s inline pattern for the tests a shell script runs.
    pub wrapped_luau: Regex,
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
            comment_command: compile(&format!(r"^(?:--|#)\s+({TOOLS} studio/.*)$"))?,
            docstring_command: compile(&format!(r"^\s+({TOOLS} studio/.*)$"))?,
            inline_command: compile(&format!(r"Run from the repo root:\s+({TOOLS} studio/\S+)\s*$"))?,
            continuation_prefix: compile(r"^(?:--|#)?\s*")?,
            optional_args: compile(r"\s*\[[^\]]*\]\s*$")?,
            script: compile(r"\bstudio/\S+\.(?:luau|sh|py)\b")?,
            plain_luau: compile(r"^luau (studio/\S+\.luau)$")?,
            placeholder: compile(r"<[a-z_]+>")?,
            wrapped_luau: compile(r"\bluau (studio/\S+\.luau)")?,
            fail_line: compile(r"^\s*FAIL\b")?,
        })
    }
}
