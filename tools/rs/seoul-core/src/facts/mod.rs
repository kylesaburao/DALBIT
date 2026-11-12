//! The cross-section fact types (`docs/detail-notes/62/rust-roof.md` section 3.1): what one Seoul section's nodes
//! export and another's read as graph inputs, so section crates never depend on each other. Each is a serde value
//! for `graph::encode` and `graph::decode`. One file per family.

pub mod envelope;
pub mod form;
pub mod joint;
pub mod member;
pub mod mouth;
pub mod outline;
pub mod peers;
pub mod production;
pub mod rig;
pub mod section;
pub mod shell;
pub mod spring;
pub mod stadium;
pub mod stone;
pub mod tower_key;
pub mod truss;
pub mod zones;

pub use envelope::{EnvelopeRole, RoofEnvelope, RoofEnvelopes, ShellTile, ShoePair};
pub use member::RoofTower;
pub use mouth::{EndFrame, EndRole, EndSide, MouthEnd, MouthPlan, MouthTrim, Plane, StationJoint, WedgeLegs};
pub use outline::{LineBand, RoofEdge, RoofReturn};
pub use peers::{
    Fixture, Hanger, PagePeers, PeerRow, PeerSection, RigBar, RigBox, RigColumn, RigPortal, RigRing, RigTruss, Saddle,
    Terrace, TerraceEnd,
};
pub use rig::MemberFace;
pub use section::MemberSection;
pub use spring::{RoofSpring, SpineCurve, SpringRole};
pub use truss::{RoofBand, RoofHeights, Truss};
pub use zones::{DryZone, ForkClearances, HousedRange, ZRange};
