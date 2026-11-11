//! The pure formatters and linters a suite may run (stylua, selene, luau-lsp): they read only the files they are given
//! and their own configuration, so a suite that runs one is cached, keyed by the tool's binary, its `--version` and
//! its configuration files ([`crate::key`]), where a tool that reads the repo's or the machine's state (git, cargo,
//! rojo) makes it uncacheable ([`super::RULES`]). A run is found as the tool rule finds one: a Python string literal
//! that starts with the tool's name, or the name as a command word in shell code.

use regex::{Regex, escape};

use super::{Lang, Lexed};

/// A formatter or linter: its program name and the repo files that configure it.
#[derive(Debug)]
pub struct Formatter {
    /// The program, as PATH finds it.
    pub name: &'static str,
    /// Its configuration files, repo-relative (a missing one is keyed as missing).
    pub configs: &'static [&'static str],
}

/// The formatters and linters, in bit order.
pub const FORMATTERS: [Formatter; 3] = [
    Formatter {
        name: "stylua",
        configs: &["stylua.toml", ".styluaignore"],
    },
    Formatter {
        name: "selene",
        configs: &["selene.toml", "moonlight.yml"],
    },
    Formatter {
        name: "luau-lsp",
        configs: &["tools/luau/globalTypes.None.d.luau"],
    },
];

/// A Python string literal that runs the program `{name}`.
const PYTHON_RUN: &str = r"\A\s*{name}(?:\s|\z)";
/// A shell command word that runs the program `{name}`.
const SHELL_RUN: &str = r"(?:^|[\s;&|(`]){name}(?:\s|$)";
/// The field the program's escaped name fills.
const NAME_FIELD: &str = "{name}";

/// The compiled patterns that find each formatter's run.
pub struct Finder {
    python: Vec<Regex>,
    shell: Vec<Regex>,
}

impl Finder {
    /// Compiles the patterns.
    ///
    /// # Errors
    /// Never for these texts; a regex error would be a bug in a constant.
    pub fn new() -> Result<Self, regex::Error> {
        let compile = |template: &str| {
            FORMATTERS
                .iter()
                .map(|f| Regex::new(&template.replace(NAME_FIELD, &escape(f.name))))
                .collect::<Result<Vec<_>, _>>()
        };
        Ok(Self {
            python: compile(PYTHON_RUN)?,
            shell: compile(SHELL_RUN)?,
        })
    }

    /// The formatters a piece of code in `lang` runs, one bit each in [`FORMATTERS`]' order.
    pub fn runs(&self, lang: Lang, lexed: &Lexed) -> u8 {
        let mut bits = 0;
        for i in 0..FORMATTERS.len() {
            let hit = match lang {
                Lang::Python => lexed.strings.iter().any(|s| self.python[i].is_match(s)),
                Lang::Shell => self.shell[i].is_match(&lexed.code),
                Lang::Luau => false,
            };
            if hit {
                bits |= 1 << i;
            }
        }
        bits
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::scan::{python, shell};

    #[test]
    fn finds_a_formatter_in_argv_strings_and_shell_commands() {
        let f = Finder::new().unwrap();
        assert_eq!(
            f.runs(Lang::Python, &python::lex("STYLUA = \"stylua\"\nrun([STYLUA, p])")),
            0b001
        );
        assert_eq!(
            f.runs(Lang::Shell, &shell::lex("selene src\nluau-lsp analyze x\n").lexed),
            0b110
        );
        assert_eq!(f.runs(Lang::Python, &python::lex("# stylua\nx = \"stylua.toml\"")), 0);
    }
}
