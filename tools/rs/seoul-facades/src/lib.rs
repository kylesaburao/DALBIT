//! The Seoul towers' facades (brief 64; the plan is `docs/detail-notes/64/rust-facades.md`): GUST, NEEDLE and SKY GATE
//! as the accepted facade study draws them (`docs/detail-notes/64/facade-3d.html` at [`SPEC_COMMIT`],
//! sha256 [`SPEC_SHA256`]), then lowered to the game's rows.
//!
//! - [`names`]: every name the crate keys on, one table each (the study's material keys, its towers and build order,
//!   its builders and helpers, element ids, the Towers check ids and keep-out classes).
//! - [`study`]: stage 1, the study's code ported as written, emitting [`study::StudyPiece`]s into a [`study::Tower`]
//!   sink in the study's own frame and order. Its oracle is the study's export (`tests/fixtures/`, sampled by the
//!   ignored `sample_oracle` test) and the node harness in `oracle/` that runs the study's code verbatim.
//! - [`lower`]: stage 2, the total map from study pieces to game rows ([`lower::MapOutcome`]).
//! - [`game`]: what the study only stands in for, made as game rows (rooms, planting, park, ceiling, seals, elements,
//!   show lines).
//! - [`ground`]: the ground level's rows ported from today's towers (the drum-side interface band).
//! - [`keep`]: the Towers keep-outs, reserved before any tower element; [`checks`]: the Towers checks over the rows.
//! - [`run`], [`page`], [`facts`]: the Towers section's run (stage 1, then stage 2 and the game layer per tower,
//!   cached per element), its pages and the facts other sections read; the `towers` binary drives them.
//! - [`error`]: [`FacadeError`], the crate's one error type.

pub mod checks;
pub mod error;
pub mod facts;
pub mod game;
pub mod ground;
pub mod keep;
pub mod lower;
pub mod names;
pub mod page;
pub mod run;
pub mod study;

pub use error::{FacadeError, Result};

/// The code fingerprint of the crate's build path (`build.rs`): its sources, its path dependencies', the data files cut
/// from the study, and the workspace's `Cargo.lock`, as hex.
pub const CODE_HASH: &str = env!("CODE_HASH");

/// The sha256 of the study file the port follows: line numbers in the docs are to this version.
pub const SPEC_SHA256: &str = "9f20ee01b690bd9960dbb43ab03876ed846f279a8a53bf15f8f33836a5a491c4";

/// The main commit whose `docs/detail-notes/64/facade-3d.html` is the spec ([`SPEC_SHA256`]).
pub const SPEC_COMMIT: &str = "eeda0bd9d";
