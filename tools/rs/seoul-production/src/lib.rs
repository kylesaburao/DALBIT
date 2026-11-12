//! Seoul's production section (s3's, `studio/context/seoul_production*.py`), ported node by node (brief 62 order item
//! 3, `docs/detail-notes/62/rust-production-stadium.md`). Every node kind of design section 5 is registered here, one
//! `register_*` per layer ([`register`]); a kind whose package hasn't filled its build returns
//! [`ProductionError::Unported`]. The rig envelopes are built: the rig's clearance boxes
//! (`seoul_production.rig_envelopes`), which the towers' stone spec, the roof's towers and the towers' recess read.
//!
//! - [`names`]: node kinds and layers, ids, the keep-out classes and the row names; [`node`]: making a node;
//! - [`detail`]: the Python's names, decisions and rig detail the envelopes read;
//! - [`portal`]: the Rig table's footing, column and beam rows from the archive, `column_top` and `_built_top`;
//! - [`envelope`]: the envelopes, pure, fact in, fact out; [`nodes`]: their graph nodes and source items;
//! - layer 1: [`compound_index`], [`compounds`] (floors; the compound models are layer 4), [`risers`], [`frame`] (the
//!   portal members and the frame's part rows), [`rig`] (rings, cross members, PA hangs; the hangers are layer 2);
//! - layer 3: [`show`] (spots, Detail, sound, monitors, laser sets, fixture rows), [`fixtures`] (the models);
//! - layer 4: [`lines`] (ring lines, strips, laser posts); layer 5: [`anchors`]; layer 6: [`checks`];
//! - the pages: [`client`] (`SeoulShowPlan.Production`) and [`section`] (the Production page).

pub mod anchors;
pub mod checks;
pub mod client;
pub mod compound_index;
pub mod compounds;
pub mod detail;
pub mod envelope;
pub mod error;
pub mod fixtures;
pub mod frame;
pub mod lines;
pub mod names;
pub mod node;
pub mod nodes;
pub mod portal;
pub mod register;
pub mod rig;
pub mod risers;
pub mod section;
pub mod show;

pub use error::{ProductionError, Result};
pub use node::{ElementOut, NodeCtx};

/// The code hash of this crate's and the crates' whose code shapes its outputs (`build.rs`), in hex.
pub const CODE_HASH: &str = env!("CODE_HASH");
