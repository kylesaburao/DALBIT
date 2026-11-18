//! The plan tool: the sky-junction plan sheet and its checks, Plan.luau and the NPC approach survey, as one crate
//! whose binary is `plan` (run as `tools/rs/bin/plan`). It is the source of truth for the plan's coordinates: a layout
//! change is an edit of [`consts`] or of a floor's drawing, then `plan render` and `plan export`
//! (`docs/ops/plan.md`). It replaced `plans/render_plan.py`, `export_luau.py` and `npc_approaches.py` at byte
//! parity; those files are frozen, and `render_plan.py` stays on disk, read-only, while Python readers of its constants
//! remain (`tests/frozen_readers.rs` holds those constants equal to this crate's).
//!
//! # Contracts for the porting stages
//!
//! - **Numbers** ([`num`]): every value that can reach an output is a [`Num`], Python's `int` or `float`, with Python's
//!   operator semantics, so a port of a Python expression is written as the expression (`(CORE[0] + CORE[2]) / 2`) and
//!   prints as Python prints it. Tuples are arrays (`[Num; 4]`, indexed as Python indexes them), variable-length
//!   sequences `Vec`s, records of mixed fields Rust tuples. [`value`] turns any of them into the exporter's tree.
//! - **Builtins and math** ([`py`]): `round`, `min`, `max`, `sum`, `sorted`, `range`, `math.*` with Python's result
//!   types and CPython's bits; `hypot` and `dist` are CPython 3.12 and later's (the committed outputs' writer).
//! - **Formatting** ([`pyfmt`]): `repr`/`str` and the f-string specs render_plan.py uses (`.Nf`, `W.Nf`, `g`, `W`,
//!   `Wd`, `Ws`), and `html.escape`.
//! - **Constants** ([`consts`]): every module-level constant of render_plan.py, under its Python name, with a
//!   `render_plan.py:LINE` comment naming where it was ported from in the frozen file.
//! - **Sheet** ([`svg`], [`draw`], [`registry`], [`sector`], [`build`]): `main_plan` and `lower_plan` as the Python's
//!   5c3 wrappers leave them, statement for statement, each building its SVG elements and registering what it draws in
//!   a [`registry::Registry`] (the clearance registries as a build context: no globals); a `target` keeps the
//!   [`registry::Group`] `npc_approaches.py` reads from its caller's locals. Python's raises are panics.
//! - **Checks** ([`checks`]): the reports `render_plan.py OUT.svg` prints after the sheet's size line, from the same
//!   registry and the Kit values they read; `plan render` runs them and prints their lines in the Python's order.
//! - **Export** ([`export`], [`exported`]): `plan export OUT.luau` writes what export_luau.py writes (constants and the
//!   TARGETS block); the exported set is pinned in [`exported::exported`].
//! - **Approaches** ([`approaches`]): `plan approaches` prints what `npc_approaches.py` prints, from the same
//!   registry: the seat groups, the walk grid with its named obstacles and the max-bottleneck search.
//! - No file of the Python is read at run time; the tests read the committed outputs (Plan.luau, the sheet and the
//!   goldens under `tests/`) and run the frozen file only to compare the constants its readers take.

pub mod approaches;
pub mod build;
pub mod checks;
pub mod consts;
pub mod draw;
pub mod export;
pub mod exported;
pub mod num;
pub mod py;
pub mod pyfmt;
pub mod registry;
pub mod sector;
pub mod svg;
pub mod value;

pub use num::Num;
