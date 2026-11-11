//! The parts of CPython 3.9's runtime the Python tool's output depends on, ported so the same input gives the same
//! bytes: `posixpath` ([`path`]), text reads and `str` whitespace ([`text`]), `shlex` ([`shlex`]), `re`'s
//! differences from the `regex` crate ([`re`]), `json.loads` ([`json`]) and exception texts ([`errors`]).

pub mod errors;
pub mod json;
pub mod path;
pub mod re;
pub mod shlex;
pub mod text;
