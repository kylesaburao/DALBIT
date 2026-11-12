//! The Seoul plan's Stadium as graph elements (brief 62 order item 3; the design is
//! `docs/detail-notes/62/rust-production-stadium.md`): keep-outs reserved first, fills placed against them by
//! construction, checks local to the elements they read (`docs/ops/rules.md` "Construction architecture").
//!
//! - [`names`]: every name the Stadium writes or keys on, one constant table each (node kinds and layers, ids and key
//!   patterns, the crate-local keep-out classes, row names, components, the door leaves' names).
//! - [`node`]: making a node ([`NodeCtx`], [`node::Inputs`], [`node::element_node`]); [`error`]: [`StadiumError`].
//! - The kinds, one module per work package (design section 9): [`plan`] and [`keepouts`] (ST2), [`parts`] (ST1),
//!   [`drum`] (ST3), [`entrances`] and [`lobby`] (ST4), [`floor`] (ST5), [`stage`], [`djgear`], [`djsets`] and
//!   [`interfaces`] (ST6), [`wall`] (ST7, ST8) and [`joint`] (ST7), [`innerwall`] (ST9), [`forks`] (ST10 to ST14),
//!   [`show`] and [`section`] (ST15), [`checks`] (ST16). A kind whose package hasn't filled its build returns
//!   [`StadiumError::Unported`].
//! - [`doors`]: the tower joints' glazed closure and its `DoorLeaf` models, appended to the committed Stadium pages
//!   (brief 64 items 30.1 and 34.4), with the `stadium_doors` binary.
//! - [`register`]: one `register_*` per layer.
//! - `seoul.stadium.joints.all` ([`nodes::joints_all_node`]): the three towers' joint records assigned to `GALLERIES`
//!   by each record's centre ([`joints`], `seoul_stadium.joints_at`). The records themselves are seoul-towers'
//!   (`seoul.towers.joint.<Tower>`).

pub mod checks;
pub mod djgear;
pub mod djsets;
pub mod doors;
pub mod drum;
pub mod entrances;
pub mod error;
pub mod floor;
pub mod forks;
pub mod innerwall;
pub mod interfaces;
pub mod joint;
pub mod joints;
pub mod keepouts;
pub mod lobby;
pub mod names;
pub mod node;
pub mod nodes;
pub mod parts;
pub mod plan;
pub mod register;
pub mod section;
pub mod show;
pub mod stage;
pub mod wall;

pub use error::StadiumError;
pub use joints::{JointsError, joints_all};
pub use node::{CODE_HASH, NodeCtx};
pub use seoul_core::node::ElementOut;
