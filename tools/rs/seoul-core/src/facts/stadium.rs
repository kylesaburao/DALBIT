//! Stadium's cross-section fact types (`docs/detail-notes/62/rust-production-stadium.md` section 3.1): the plan
//! (spans, arch, regions, screens, piers, drum plan, openings), entrances and door leaves, interfaces, stage and DJ
//! sets, the joints and forks facts the Towers read, and strip facts. Fields follow the Python tables in Python order;
//! each cites its source. One file per family.

pub mod entrances;
pub mod forks;
pub mod plan;
pub mod stage;
pub mod strips;

pub use entrances::{DoorLeaf, EntranceKind, EntranceRecord, EntranceSpecs, HeadSpec, Spec, Stack};
pub use forks::{FaceCut, ForkBearings, JointQuad, TowerFaceCuts};
pub use plan::{
    Arch, DrumPlan, HalfPlane, Openings, Pier, PierKind, PierTable, Region, Screen, Span, SpanKind, StepOff,
};
pub use stage::{DjApproach, DjSet, DjSets, Interfaces, StageFacts};
pub use strips::{BoxArgs, StripFact, StripKey, Strips};
