//! Seoul's production section (s3's, `studio/context/seoul_production*.py`), ported node by node (brief 62 order item
//! 3). Today it holds the Roof-first interface: the rig's clearance boxes (`seoul_production.rig_envelopes`), which the
//! towers' stone spec (GUST's and SKY GATE's housed-column pilasters), the roof's towers (`kit_members`) and the
//! towers' recess read.
//!
//! - [`detail`]: the Python's names, decisions and rig detail;
//! - [`portal`]: the Rig table's footing, column and beam rows from the archive (rounded as the table keeps them),
//!   `column_top` and `_built_top`;
//! - [`envelope`]: the envelopes, pure, fact in, fact out;
//! - [`nodes`]: the graph nodes (`seoul.production.rig_envelope.<archive id>` and `seoul.production.rig_envelopes.all`)
//!   and the source items they read.
//!
//! The roof exposes its spine curves (`seoul_roof.spine_curves`), so no truss is built or boxed: the envelopes are the
//! portal's only (spec 0.4).

pub mod detail;
pub mod envelope;
pub mod error;
pub mod nodes;
pub mod portal;

pub use error::{ProductionError, Result};

/// The code hash of this crate's and the crates' whose code shapes its outputs (`build.rs`), in hex.
pub const CODE_HASH: &str = env!("CODE_HASH");
