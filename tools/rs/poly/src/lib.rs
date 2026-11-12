//! 2D polygon operations on geom's [`geom::Vec2`] for every plan generator (brief 62 item 3; `docs/ops/rules.md`
//! "Construction architecture"): the operations the Python generators use, ported by name, not a general library.
//! Pure, no I/O; deterministic (index order throughout); degenerate input is a typed [`PolyError`], never a panic.
//!
//! - [`polygon`]: sides, signed area and winding, centroids, regular polygons and turned rectangles.
//! - [`locate`]: on a segment, inside a polygon (`in_poly` with its boundary, `point_in_polygon` without), distances,
//!   whether polygons meet.
//! - [`convex`]: convexity, side normals, SAT overlap, half-plane and convex clipping (Sutherland-Hodgman), the hull,
//!   distances between convex polygons and upright prisms.
//! - [`difference`]: a convex polygon less convex ones, as disjoint convex pieces (what `planar::cut_panel` uses).
//! - [`simple`]: the simplicity test and straight-run removal.
//! - [`triangulate`]: ear clipping and convex parts (Hertel-Mehlhorn).
//! - [`offset`]: mitred offsets of convex and simple polygons, with a named mitre limit, and of open polylines.
//! - [`strip`] and [`pieces`]: the strip fill of an annulus with convex holes into trapezoids, and their boxes and right
//!   triangles.
//! - [`rect`] and [`fit`]: turned rects cut against convex polygons (`clip`, `carve`, `cut_round`, `clip_fit`,
//!   `fit_all`).
//! - [`boxes`] and [`spans`]: axis-aligned box algebra (subtract, union, outline), interval cuts and `frange`.
//! - [`disc`] and [`band`]: a strip along a line against a disc; a polygon against a band or an upright line.
//! - [`eps`]: the named tolerances with their Python sources.
//!
//! The planar operations on solids (`cut_panel`, the coplanar-face test) are in the `planar` crate, on this one and
//! geom, so geom doesn't depend on it.

pub mod band;
pub mod boxes;
pub mod convex;
pub mod difference;
pub mod disc;
pub mod eps;
pub mod error;
pub mod fit;
pub mod locate;
pub mod offset;
pub mod pieces;
pub mod polygon;
pub mod rect;
pub mod simple;
pub mod spans;
pub mod strip;
pub mod triangulate;

pub use boxes::Box2;
pub use error::{PolyError, Result};
pub use rect::{Clipped, Rect};
pub use strip::{StripFill, Trapezoid};
