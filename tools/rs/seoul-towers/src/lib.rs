//! The Seoul towers' interface nodes (brief 62 order item 3, the Roof-first subset; the port spec's section 3a step A1
//! and 3b): each tower's form placed against the stadium drum and its joint with the drum.
//!
//! - [`form`]: `seoul.towers.form.<Needle|Gust|SkyGate>` -> [`seoul_core::facts::form::PlacedForm`]: the pad's archive
//!   mass, the drum's joint line, Kit's `COLLAR_PROUD` and the tower's [`law::FormLaw`]
//!   (`seoul_towerkit_form.place_on_pad` with the collar meeting the drum).
//! - [`joint`]: `seoul.towers.joint.<Tower>` -> [`seoul_core::facts::joint::JointRecord`] (`seoul_towers_joint.joint`),
//!   from the form, never the stone spec, so the joints carry no Production input.
//! - [`spec`]: `seoul.towers.stone_spec.<Tower>` -> [`seoul_core::facts::stone::TowerStoneSpec`] (each tower module's
//!   `base_spec`), from the form, the rig's envelopes and Kit.
//! - [`nodes`]: the graph nodes and their sources; [`context`]: the repo values they read, with fingerprints.
//! - The ported helpers, under their Python names: [`drum_line`] (`seoul_towers_drum_line`), [`joint_line`]
//!   (`seoul_stadium_wall_dims`), [`kit_form`] and [`place`] (`seoul_towerkit_form`, `seoul_towers_loft`'s pads),
//!   [`law`] (the three tower modules' forms), [`form_query`] (the form's queries), [`towers`] (`TOWERS`, `PADS`).
//!
//! Every float is computed in the Python's operation order with CPython 3.9's `hypot`, `round` and `%`
//! (`geom::pymath`, `seoul_core::pyround`), so the outputs aim at the Python's bits. The oracle
//! (`oracle/dump_form_joints.py`, `tests/oracle.rs`) checks them.

pub mod context;
pub mod drum_line;
pub mod error;
pub mod form;
pub mod form_query;
pub mod housed;
pub mod joint;
pub mod joint_line;
pub mod kit_form;
pub mod law;
pub mod nodes;
pub mod place;
pub mod shoes;
pub mod spec;
pub mod towers;

pub use error::{Result, TowersError};
