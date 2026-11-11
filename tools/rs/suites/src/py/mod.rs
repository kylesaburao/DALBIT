//! CPython behaviour the output depends on, lifted from the whichsuites crate (branch b4-62-which): text-mode reads,
//! `str.splitlines`, `strip` and `split`, and `re` on the regex crate.

pub mod re;
pub mod text;
