//! The kit towers' stone evaluator (brief 62 order item 3, step A3): pure functions over seoul-core's
//! [`TowerStoneSpec`](seoul_core::facts::stone::TowerStoneSpec), which carries the Kit values it reads
//! ([`FaceKit`](seoul_core::facts::stone::FaceKit), from Kit by [`face_kit`]), shared by the
//! Towers and Roof section crates (neither depends on the other). Not a graph node: the Roof asks at heights it
//! computes at run time, so the spec is published as data and evaluated here.
//!
//! - [`face`]: the face query, `face_section(spec, z, cuts=False)` of `seoul_towerkit_face.py`.
//! - [`stone`]: the stone the roof reads (`stone_at`, `edge_stone_at`: the loop nearest the root) and `pushed`
//!   (`seoul_roof_kit_faces.py`).
//! - [`fins`]: [`KitFins`] (`seoul_roof_fin_holes.KitFins`): places, footprints, stone, exposed faces and shadows.
//! - [`eave`] and [`eave_split`]: the eave law (`seoul_towerkit_eave.eave_ring`, `split`); [`eaves`]: the eaves as
//!   the face query reads them (the bands' and the collars').
//! - [`union`]: the face query's owned-piece union; [`rhythm`]: the pier and slot rhythm and a main face's slots.
//! - [`needle`]: NEEDLE's courses and fin law; [`law`]: a proud solid's outlines at z.
//! - [`form`]: the form's queries; [`plan`]: plan helpers ported literally; [`values`]: the Kit values.
//!
//! Python parity is on outputs: each port keeps the Python's float operation order, its tie rules (`min` and `max`
//! keep the first) and its tolerances by name, so loop counts, vertex counts, edge kinds and depths and the loop
//! `stone_at` chooses match exactly and coordinates to float noise (`math.hypot` against the platform's `hypot`).

pub mod eave;
pub mod eave_split;
pub mod eaves;
pub mod error;
pub mod face;
pub mod fins;
pub mod form;
pub mod law;
pub mod needle;
pub mod plan;
pub mod rhythm;
pub mod stone;
pub mod union;
pub mod values;

pub use error::{Result, TowerKitError};
pub use face::{FaceEdge, FaceSection, Solids, face_section, face_section_of};
pub use fins::KitFins;
pub use stone::{edge_stone_at, nearest_loop, pushed, stone_at};
pub use union::EdgeKind;
pub use values::{band_law, face_kit};
