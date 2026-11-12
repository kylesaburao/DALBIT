//! Local clash and contact checks for every plan generator (`docs/ops/rules.md` "Construction architecture" points 3
//! and 4): element bounds in `spatial`'s grid first, exact part tests only inside overlapping element pairs, declared
//! contacts excused, only visible findings counted, and each pair's result cached by its two elements' fingerprints.
//! Pure, no I/O beyond the `cache` crate; deterministic (every answer sorted, never hash order); errors are typed,
//! never panics. Every tolerance and cell size is the caller's named value; this crate writes no number of its own.
//!
//! - [`model`]: the caller's input, plain structs generic over its element id and finish ([`Element`], [`Part`],
//!   [`PartRef`]), so the crate depends on no section crate.
//! - [`check`]: [`Check`] (contact: overlap and touch; coplanar faces) and the narrow phase [`part_finding`], on
//!   geom's prepared solids, `keepout::clash_prepared` (the overlap predicate placement shares) and
//!   `planar::coplanar_overlap`.
//! - [`broad`]: element bounds and candidate pairs ([`element_pairs`]), each element's part index ([`PartIndex`]) and
//!   one pair's findings ([`pair_findings`]), all on `spatial::Grid3`.
//! - [`contacts`]: [`Contacts`], declared joints, seats and bearings, and the tier table's `except` pairs.
//! - [`visibility`]: [`Visibility`], the same-finish rule with its textured switch
//!   ([`TEXTURED_SAME_FINISH_COUNTS`]) and the buried test.
//! - [`store`]: the per-pair result cache ([`PairStore`] on `cache::Cache`, [`MemoryStore`]).
//! - [`run`](mod@run): [`run()`], the whole check, into an [`Outcome`] with its [`Stats`].

pub mod broad;
pub mod check;
pub mod contacts;
pub mod error;
pub mod model;
pub mod run;
pub mod store;
pub mod visibility;

pub use broad::{Candidates, Cells, MIN_PARTS_WITHIN, PairFinding, PartIndex, Scope, element_pairs, pair_findings};
pub use check::{CONTACT_NAME, COPLANAR_NAME, Check, Kind, MEETING_GAP, part_finding};
pub use contacts::{ContactKind, Contacts, Declaration};
pub use error::{ClashError, Result};
pub use model::{Element, Part, PartRef};
pub use run::{Finding, Hidden, Outcome, Params, Stats, run};
pub use store::{CODE_HASH, MemoryStore, PairStore, code_hash};
pub use visibility::{TEXTURED_SAME_FINISH_COUNTS, Visibility, buried_in, overlap_box};
