//! The roof Shell (brief 62 order item 3; `docs/detail-notes/62/rust-roof.md` sections 3 and 9, package P5):
//! `seoul_roof_geom.Shell` and `seoul_roof_window.py` built as seoul-core's [`ShellData`] by [`build_shell`] and
//! evaluated over it by [`ShellEval`], plus `seoul_roof_edge_slides.py` ([`slides`]). Every Roof node, Towers, Stadium
//! and Production read the Shell, and a graph node can't output a closure, so the data is a fact and this crate the
//! evaluator: no section crate, pure, no I/O.
//!
//! Outputs equal the Python's given the same seats (the oracle test, `tests/oracle.rs`), by the Python's own float
//! operations in the Python's order (`geom::pymath`, [`turn`]). Beyond the port: the sectors and the window's bridges are found
//! through bearing indexes built once ([`index`]: binary search, then the Python's predicates on the candidates in the
//! Python's order) instead of linear scans; the K table is O(1) per lookup; and the crease lines ([`creases`]) are
//! found exactly from the Shell's breakpoints.
//!
//! - [`construct`]: [`build_shell`] in `Shell.__init__`'s order.
//! - [`outline`]: sectors, R and Z.
//! - [`surface`]: the smoothed K, S, its gradient, normal and frame.
//! - [`lines`]: mouths, spines, springs, the outline and the return.
//! - [`creases`]: S's crease lines.
//! - [`window`], [`fan`], [`index`], [`plane`], [`turn`], [`consts`]: the parts.
//! - [`slides`]: the edge beams' housings along a beam.
//! - [`prism_distance`]: `seoul_roof_geom.prism_distance` (poly's port).

pub mod construct;
pub mod consts;
pub mod creases;
pub mod error;
pub mod eval;
pub mod fan;
pub mod index;
pub mod lines;
pub mod outline;
pub mod plane;
pub mod slides;
pub mod surface;
pub mod turn;
pub mod window;

pub use construct::build_shell;
pub use error::{Result, ShellError};
pub use eval::ShellEval;
pub use lines::{Side, SpringPoints};
pub use outline::Sector;
pub use poly::convex::prism_distance;
pub use seoul_core::facts::shell::ShellData;
