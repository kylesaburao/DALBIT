//! The rows' finish keys resolved to what a part of them shows (`studio/context/seoul_rows_finish.py`'s `Finishes`):
//! the material and transparency of `P:<entry>` (Kit.Palette), `F:<entry>` (Context.Finish, `studio/context/
//! Context.luau`) and `K:<table>.<entry>` (Kit[table].Finish[entry]), a `@<step>` tone changing only the colour.
//!
//! - [`key`]: [`FinishKey`], parsed from a key's text by the rows' one grammar (`rows::is_finish`); anything else is
//!   [`FinishError::NotAKey`].
//! - [`swatch`]: [`Swatch`] (material and transparency) and [`Swatch::opaque`], read from the evaluated Kit value.
//! - [`resolve`]: [`Finishes`], every key resolved through the `kit` crate (Kit, and Context.luau read by
//!   [`kit::Kit::load_module`]), each key a graph source item under the fingerprint of the text that decides it
//!   (`kit.Palette.<entry>`, `kit.<table>.Finish.<entry>`, `context.Finish.<entry>`; [`crate::sources`]); an entry
//!   that doesn't resolve is [`FinishError::Unknown`] or [`FinishError::NotASwatch`].
//! - [`set`]: a node's declared finishes: [`finish_inputs`] (the source ids a node declares, tone removed, once
//!   each), [`FinishSet`] (their swatches, read back from a build's inputs or straight from [`Finishes`]), and
//!   [`Opaque`], the compaction's `Spec.opaque` predicate for an element's rows. A writer made with
//!   [`crate::rows::ElementWriter::with_finishes`] rejects a key its set doesn't hold ([`FinishError::Undeclared`]).

pub mod error;
pub mod key;
pub mod resolve;
pub mod set;
pub mod swatch;

pub use error::FinishError;
pub use key::{FinishKey, FinishSource};
pub use resolve::{Finishes, Swatches};
pub use set::{FinishSet, Opaque, finish_inputs};
pub use swatch::Swatch;

/// The context module Context.Finish lives in (`seoul_rows_finish.py` `CONTEXT_PATH`, line 34).
pub const CONTEXT_PATH: &str = "studio/context/Context.luau";
/// The context module's name, as its paths read in messages (`Context.Finish.TowerGlass`).
pub const CONTEXT_NAME: &str = "Context";
/// Kit[table]'s finish table, and the context module's (`seoul_rows_finish.py` `FINISH_TABLE`, line 40).
pub const FINISH_TABLE: &str = "Finish";
/// Kit's palette table (`seoul_rows_finish.py` `PALETTE_TABLE`, line 45).
pub const PALETTE_TABLE: &str = "Palette";
