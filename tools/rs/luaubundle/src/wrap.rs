//! The bundle's text (luau_bundle.py `bundle_text`): the script wrapped as a function of its sources, so they reach it
//! as `...` without passing the OS argument limit; it opens on the script's first line, so line numbers in errors are
//! the script's own.

use std::path::Path;

use crate::Result;
use crate::source::{Source, long_string, source_text};

/// The wrapper around the script and its sources (luau_bundle.py `WRAP_OPEN`, `WRAP_CLOSE`, `WRAP_END`, `ARG_JOIN`).
pub const WRAP_OPEN: &str = "return (function(...) ";
pub const WRAP_CLOSE: &str = "\nend)(\n";
pub const WRAP_END: &str = "\n)\n";
pub const ARG_JOIN: &str = ",\n";

/// `script` wrapped as `return (function(...) <script> end)(<sources>)`, each source a long string.
pub fn bundle_text(repo: &Path, script: &str, sources: &[Source<'_>]) -> Result<String> {
    let mut args = Vec::with_capacity(sources.len());
    for source in sources {
        args.push(long_string(&source_text(repo, *source)?));
    }
    Ok(format!(
        "{WRAP_OPEN}{script}{WRAP_CLOSE}{}{WRAP_END}",
        args.join(ARG_JOIN)
    ))
}

/// `bundled` with the Luau expressions `args` added after its sources, before its closing call (generate.py
/// `run_compiler`: `bundled.removesuffix(WRAP_END) + ",\n" + arguments + WRAP_END`).
#[must_use]
pub fn with_args(bundled: &str, args: &[String]) -> String {
    let head = bundled.strip_suffix(WRAP_END).unwrap_or(bundled);
    format!("{head}{ARG_JOIN}{}{WRAP_END}", args.join(ARG_JOIN))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn args_go_before_the_closing_call() {
        let bundled = format!("{WRAP_OPEN}x{WRAP_CLOSE}[=[\na]=]{WRAP_END}");
        assert_eq!(
            with_args(&bundled, &["\"m\"".to_owned(), "\"\"".to_owned()]),
            format!("{WRAP_OPEN}x{WRAP_CLOSE}[=[\na]=],\n\"m\",\n\"\"{WRAP_END}")
        );
    }

    /// The wrapper against luau_bundle.py's text (a drift test).
    #[test]
    fn the_wrapper_matches_the_python() {
        let bundle = pysource::PySource::load(&crate::tree::tests::repo(), "studio/gates/luau_bundle.py")
            .unwrap_or_else(|e| panic!("{e}"));
        let string = |name: &str| bundle.string(name).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(string("WRAP_OPEN"), WRAP_OPEN);
        assert_eq!(string("WRAP_CLOSE"), WRAP_CLOSE);
        assert_eq!(string("WRAP_END"), WRAP_END);
        assert_eq!(string("ARG_JOIN"), ARG_JOIN);
    }
}
