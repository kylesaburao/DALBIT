//! The Seoul plan's Roof as graph elements (brief 62 order item 3, Roof first; the design is
//! `docs/detail-notes/62/rust-roof.md`): keep-outs reserved first, fills placed against them by construction, checks
//! local to the elements they read (`docs/ops/rules.md` "Construction architecture").
//!
//! - [`names`]: every name the Roof writes or keys on, one constant table each (node kinds and layers, ids, keep-out
//!   classes, row names).
//! - [`element`]: [`ElementOut`], every node's output.
//! - [`node`]: making a node ([`NodeCtx`], [`node::Inputs`], [`node::element_node`]).
//! - The kinds, one module per work package: [`peers`], [`primaries`], [`spines`], [`edges`], [`facts`],
//!   [`envelopes`], [`lattice`], [`ribs`], [`skin`], [`deck`], [`checks`]. A kind whose package hasn't
//!   filled its build returns [`RoofError::Unported`].
//! - [`joint`]: the joints gate's corner measure and the closers that hold a turn under it (no node; the edges, ribs
//!   and deck read it).
//! - [`rise`]: how far a keep-out stands over a piece's underside (no node; the skin and the deck lift by it).
//! - [`tower_offset`]: a lobe's outline with its tower edges set back (no node; the skin's domain and the deck's cover).
//! - [`register`]: one `register_*` per layer.

pub mod checks;
pub mod deck;
pub mod edges;
pub mod element;
pub mod envelopes;
pub mod error;
pub mod facts;
pub mod joint;
pub mod lattice;
pub mod names;
pub mod node;
pub mod peers;
pub mod primaries;
pub mod register;
pub mod ribs;
pub mod rise;
pub mod skin;
pub mod spines;
pub mod tower_offset;

pub use element::ElementOut;
pub use error::RoofError;
pub use node::{CODE_HASH, NodeCtx};
