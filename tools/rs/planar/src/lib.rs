//! Planar operations on solids, built on geom's solids and the poly crate's polygons (brief 62 item 3;
//! `docs/ops/rules.md` "Construction architecture"). Pure, no I/O; deterministic; errors are typed, never panics.
//!
//! - [`panel`]: [`cut_panel`], a planar piece (a deck board, a skin panel) less every keep-out's footprint on its
//!   slab, as kept convex pieces and dropped ones under a least area, so its cuts are construction, not fix-up rounds.
//! - [`coplanar`]: the coplanar-face overlap test (z-fighting) of `seoul_stadium_checks.coplanar`, on geom's
//!   polyhedra.
//!
//! They live in their own crate, not in geom, because they need polygon clipping and the poly crate depends on geom
//! (for `Vec2`): geom can't depend on poly without a cycle. Not in poly either, so poly stays pure 2D and a change to
//! these 3D operations doesn't touch the code hash of nodes that only use 2D polygons.

pub mod coplanar;
pub mod error;
pub mod panel;

pub use coplanar::{Offender, coplanar, coplanar_overlap, sliver_area};
pub use error::{PlanarError, Result};
pub use panel::{Footprint, Panel, PanelCut, PanelPiece, cut_panel, footprint};
