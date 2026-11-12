//! The Python's values, one module per Python file, each under its Python name with its `file:line` (the drift test,
//! `tests/consts.rs`, reads the Python's text in tests only; the tool never reads a `.py` file). The skeleton holds the
//! values the packages share; each package ports the rest of its own file's values into its module.
//!
//! - [`site`], `seoul_site.py`.
//! - [`landscape`], `seoul_landscape.py`.
//! - [`base`], `seoul_landscape_base.py` (the design values `D`, the overlay layers).
//! - [`entry`], `seoul_landscape_entry.py`.
//! - [`geom`], `seoul_landscape_geom.py`.
//! - [`checks`], `seoul_landscape_checks.py`.
//! - [`district`], the `district_plan.py` values the Site reads that no page holds.
//! - [`court`], Stage B's ground-level values (b6's design; no Python).

pub mod base;
pub mod checks;
pub mod court;
pub mod district;
pub mod entry;
pub mod geom;
pub mod landscape;
pub mod site;

/// One numeric module-level value: its Python name, its line and the value the Rust constant holds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PyNumber {
    /// The Python name (a dict entry's key for `D`).
    pub name: &'static str,
    /// The line its statement or entry is on (1-based).
    pub line: usize,
    /// The value.
    pub value: f64,
}

/// A [`PyNumber`].
#[must_use]
pub const fn py(name: &'static str, line: usize, value: f64) -> PyNumber {
    PyNumber { name, line, value }
}
