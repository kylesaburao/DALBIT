//! The shared construction kernel (brief 62 item 3; `docs/ops/rules.md` "Construction architecture"): pure 3D
//! geometry for every plan generator, with no I/O.
//!
//! - [`vec`]: f64 vectors in plan space (x east, y north, z up, studs).
//! - [`lattice`]: the output lattice of integer thousandths; every output piece is put on it before it is checked.
//! - [`mat3`] and [`frame`]: a part row's frame, built exactly as `docs/detail-notes/seoul/rows.md`'s transform.
//! - [`aabb`]: axis-aligned boxes.
//! - [`solid`]: the solid kinds (block, wedge, cylinder, ball, convex hull, prism, capsule), their supports, bounds,
//!   polyhedra and growth by a clearance; triangles as wedges.
//! - [`sat`]: overlap of convex polyhedra with a touching tolerance (`seoul_stadium_checks.solids`' semantics).
//! - [`gjk`]: the exact distance between convex solids, and penetration when they overlap.
//! - [`prepared`]: a solid prepared once ([`Prepared`]: its bounds, polyhedron and axes) for repeated SAT and GJK tests
//!   ([`prepared::overlap_prepared`], [`gjk::proximity_prepared`]).
//! - [`cut`]: `cut_linear`, a member cut against keep-outs along its axis, and `cut_linear_prepared` on prepared
//!   keep-outs.
//! - [`pymath`]: CPython 3.9's `math.hypot`, `math.radians` and `math.degrees` with the Python's bits, for ported code.
//!
//! The 2D polygon operations are the `poly` crate's, and `cut_panel` (a planar piece minus keep-outs) and the
//! coplanar-face overlap test (`seoul_stadium_checks.coplanar`), which need polygon clipping, the `planar` crate's: both
//! build on this one, which depends on neither.
//!
//! The optional `serde` feature (off by default) derives serde's `Serialize` and `Deserialize` on [`Vec2`], [`Vec3`],
//! [`Mat3`], [`Frame`], [`Solid`] and every solid kind and part a solid holds, so a crate can cache solids as graph node
//! outputs; a [`Prepared`] encodes as its solid and is prepared again on decode. Decoding builds the values field by
//! field, without the constructors' checks: decode only bytes this crate's own values encoded.

pub mod aabb;
pub mod cut;
pub mod error;
pub mod frame;
pub mod gjk;
pub mod lattice;
pub mod mat3;
pub mod prepared;
pub mod pymath;
pub mod sat;
pub mod solid;
pub mod vec;

pub use aabb::Aabb3;
pub use error::{GeomError, Result};
pub use frame::{Frame, RowAngles};
pub use lattice::{LatticeFrame, LatticeVec3, Milli};
pub use mat3::Mat3;
pub use prepared::{Prepared, overlap_prepared};
pub use solid::Solid;
pub use vec::{Vec2, Vec3};
