//! `luaubundle`: runs a Luau script the way `studio/gates/luau_bundle.py` runs a test, for the Rust tools that evaluate
//! Luau (trackanalysis's key printers, numerics' compiler).
//!
//! The contract:
//! - [`source`]: what a script receives as its `...` values ([`Source`]: Kit's chunk as `studio/gates/kit_source.py`
//!   writes it, or a file's text), each without its trailing newlines, and [`kit_files`], Kit's source files as
//!   `kit_source.kit_files` lists them.
//! - [`wrap`]: the bundle text, `return (function(...) <script> end)(<each source as a long string>)`
//!   ([`bundle_text`]), and further argument expressions inserted before its closing call ([`with_args`]).
//! - [`tree`]: a private temporary folder ([`TempDir`], removed when dropped) holding a copy of the repo's top folder a
//!   script's virtual path is under, every symlink replaced by a copy of its target, since luau's require resolves no
//!   symlink ([`mirror`]); the script is written at its virtual path in that copy, so its relative requires resolve as in
//!   the repo.
//! - [`run`]: luau's flags (`-O2 --codegen` natively; none on the plain interpreter, asked for by a caller or by a
//!   non-empty `MOONLIGHT_LUAU_PLAIN`), the luau command run from the repo, and a streamed run whose stdout comes line
//!   by line as Python's text mode reads it and whose stderr goes to a file.
//!
//! - [`mock`] and [`boutique`]: the offline build mock's bundle (`build_mock_test.py`'s `entries` and `bundle`) and the
//!   boutique driver on it (`boutique.py`), run by the binary `mockrun` (`tools/rs/bin/mockrun boutique`).
//!
//! Every failure is an [`Error`] holding one line.

pub mod boutique;
pub mod mock;
pub mod run;
pub mod source;
pub mod tree;
pub mod wrap;

use std::fmt;

pub use run::{
    LUAU, MODE_NATIVE, MODE_PLAIN, PLAIN_ENV, Streamed, is_plain, luau_command, luau_flags, luau_mode, stream,
};
pub use source::{Source, kit_chunk, kit_files, kit_files_with, long_string, source_text};
pub use tree::{TEMP_PREFIX, TempDir, copy_tree, mirror};
pub use wrap::{ARG_JOIN, WRAP_END, bundle_text, with_args};

/// What stopped a bundle, as one line.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Error(pub String);

impl fmt::Display for Error {
    fn fmt(&self, f: &mut fmt::Formatter<'_>) -> fmt::Result {
        f.write_str(&self.0)
    }
}

impl std::error::Error for Error {}

/// The crate's result.
pub type Result<T> = std::result::Result<T, Error>;
