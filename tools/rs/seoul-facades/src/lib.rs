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
//! - [`error`]: [`FacadeError`], the crate's one error type.
//!
//! A study function whose wave-1 package hasn't ported it returns [`FacadeError::Unported`].

pub mod error;
pub mod lower;
pub mod names;
pub mod study;

pub use error::{FacadeError, Result};

/// The code fingerprint of the crate's build path (`build.rs`): its sources, its path dependencies', the data files cut
/// from the study, and the workspace's `Cargo.lock`, as hex.
pub const CODE_HASH: &str = env!("CODE_HASH");

/// The sha256 of the study file the port follows: line numbers in the docs are to this version.
pub const SPEC_SHA256: &str = "564d5323471d53a2ff45a4285060491552225603accf1be3ab3b69b783cf6b1f";

/// The main commit whose `docs/detail-notes/64/facade-3d.html` is the spec ([`SPEC_SHA256`]).
pub const SPEC_COMMIT: &str = "34a610342";
