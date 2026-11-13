//! The Seoul plan's Site as graph elements (brief 64 item 30.2; the design is `docs/detail-notes/64/rust-site.md`): the
//! port of `seoul_site.py` and `seoul_landscape*.py`, writing `studio/context/SeoulPlanSite.luau` in today's schema.
//! Keep-outs are reserved first (the towers' footprints, the drum, the portal columns, the district's roads, Below's
//! plate openings and the service heads, the plate), fills are placed against them by construction, and checks are
//! local to the elements they read (`docs/ops/rules.md` "Construction architecture").
//!
//! - [`names`]: every name the Site writes or keys on, one constant table each (node kinds and layers, ids and keys,
//!   the keep-out classes, row names and model families, the page's keys).
//! - [`consts`]: the Python's values, one module per Python file, each under its Python name with its `file:line`.
//! - [`facts`]: the fact types the Site's nodes export to each other.
//! - [`node`]: making a node ([`NodeCtx`], [`node::Inputs`], [`node::element_node`]); [`error`]: [`SiteError`].
//! - The kinds, one module per layer: [`inputs`] (layer 1), [`primaries`] (layer 2), [`fills`] (layer 3), [`pieces`]
//!   (layer 4) and [`checks`] (layer 5). A kind whose package hasn't filled its build returns
//!   [`SiteError::Unported`].
//! - [`register`]: one `register_*` per layer.
//! - [`section`]: the run end to end ([`section::build_all`]) and the page it writes.
//! - [`oracle`]: the held Python Site page (and any written one) decoded into rows keyed by Meta and model family, the
//!   packages' shared oracle and the diff report's reader; [`diff`]: the per-element diff report against the committed
//!   page.

pub mod checks;
pub mod consts;
pub mod diff;
pub mod error;
pub mod facts;
pub mod fills;
pub mod inputs;
pub mod names;
pub mod node;
pub mod oracle;
pub mod pieces;
pub mod primaries;
pub mod register;
pub mod section;

pub use error::SiteError;
pub use node::{CODE_HASH, NodeCtx};
pub use seoul_core::node::ElementOut;
