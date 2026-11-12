//! The per-element diff report (brief 62 item 3, the construction plan's "The diff report"): two plans' parts, A (the
//! reference, e.g. a Python generator's pages) and B (e.g. its Rust rewrite's output), compared element by element, for
//! any plan generator. A generator's adapter turns its rows into [`Part`]s; nothing here knows a generator.
//!
//! - **Matching** inside each element ([`matching`]): parts match only within their shape and finish and only when
//!   their canonical sizes agree within [`SIZE_TOL`]; identical parts pair first, then parts with nearby centres by a
//!   greedy pass in ascending solid shift (greedy-stable, [`matching`]'s doc), with a rigid-shift stage between, over a
//!   [`spatial::Grid3`]. A part in A left unmatched is **removed**, one in B **added**; a matched part whose centre
//!   moved more than [`MOVE_TOL`] is **moved**, and one whose centre stayed but whose solid shifted more than that is
//!   **turned**, each with the distance, the solid's shift and the turn (the measures compare solids, so a part
//!   re-encoded to the same solid is no change). Flags are not a match key: a matched part whose flags differ is also
//!   **reflagged** (old and new flags), a change of its own beside any move or turn, so a part both moved and reflagged
//!   counts once under each.
//! - **Joined counts** ([`join`], the director's answer 3): with [`Options::join`], touching blocks inside an element are
//!   joined on both sides as `seoul_rows_compact.py` joins rows, and the diff runs on the joined parts too; the report
//!   prints both.
//! - **Region groups** ([`select`], the director's answer 4): named sets of elements or boxes (e.g. "former ACCEPT
//!   regions"), each its own section, left out of the main list.
//! - **Named cases** ([`select`]): boxes with a description, each listing its changes and a verdict line.
//! - **Output** ([`report`], [`csv`]): a text report and a CSV, both deterministic.
//!
//! Pure: no I/O; the caller writes the text and the CSV.

pub mod change;
pub mod csv;
pub mod diff;
pub mod error;
pub mod join;
pub mod matching;
pub mod part;
mod placed;
pub mod report;
pub mod select;

pub use change::{Change, ChangeKind, Counts, PartRef};
pub use diff::{Diff, ElementDiff, Options, diff};
pub use error::{PlanDiffError, Result, Side};
pub use part::{Part, Shape};
pub use select::{Case, RegionGroup};

/// Studs: a matched part whose centre moved more than this is reported as moved (brief 62 item 3, `MOVE_TOL`).
pub const MOVE_TOL: f64 = 0.1;
/// Studs: the most two parts' canonical sizes may differ, per extent, and still match; a part resized by more is
/// removed and added.
pub const SIZE_TOL: f64 = 0.01;
/// Studs: the farthest a part's centre may move and still match, unless half its longest extent is more.
pub const MATCH_RADIUS: f64 = 8.0;
/// Float slack on every comparison against a tolerance (`EPS`, `seoul_rows_compact.py`).
pub const EPS: f64 = 1e-9;
