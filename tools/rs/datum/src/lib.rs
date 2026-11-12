//! Layer 0 of the construction graph: the values every plan generator shares, ported from
//! `studio/context/context_plan.py` (which the seoul, district, skygarden and skyceiling generators load as `CP`) as
//! typed Rust values, each a graph source item with a fingerprint.
//!
//! # The values
//!
//! - Plain constants, named as in the Python: [`M_PER_STUD`], [`ALTITUDE_M`], [`GROUND_Z`], [`FADE_GONE`], [`SUN`],
//!   [`SUN_ELEV`], [`PLAIN_MULLION`], [`SEED`], [`TAXI_TOWER_MARGIN`], [`TAXI_SAMPLES`], [`STADIUM_LOW_DEPTH`].
//! - The dict tables as typed structs, field names the Python keys: [`TOWERS`] (with [`tower`], the Python's `BY`),
//!   [`DESIGNS`] (one struct per design), [`TIER`], [`OWN`], [`DETAIL`], [`CITY`] and [`TAXI_ROUTES`]. Measures are
//!   `f64` even where the Python writes an int literal; counts and seeds are integers. A Python key a dict may lack
//!   is an `Option`.
//! - `P` (`plan_scalars()`, Plan.luau's top-level numbers) read through [`kit::Kit`], never by pattern: [`Datum`]
//!   reads them by name ([`PlanScalars`]) and the values derived from them ([`PlanDerived`]: `PLATE`, `Z_MAIN`, `Z_LOWER`,
//!   `OWN_TOWER_FLOOR`, `FALL_MARGIN`, `FALL_Z`, `CENTRE`).
//! - The helpers generators call: [`rect`], [`box_rect`] (`box`), [`turned_reach`], [`extents`], [`rect_dist`] and
//!   [`catmull`].
//!
//! Every derived value is computed as the Python computes it, in the same order of operations, with CPython's
//! `math.radians`, `math.degrees` and `math.hypot` ([`pymath`]), so its bits match. The parity test
//! (`tests/parity.rs`) runs context_plan.py with `python3 -I` and compares every ported value and helper result
//! bit for bit, and every top-level Python name must be ported or listed as skipped, so a Python edit fails
//! `cargo test` until the port follows.
//!
//! # Source items
//!
//! [`Datum::source`] gives an [`Item`]'s [`DatumSource`] (`datum.<NAME>`, `datum.DESIGNS.<key>` per design) and
//! [`Datum::plan_source`] a Plan scalar's (`datum.P.<KEY>`). The fingerprint hashes the name, the value's encoding
//! (`graph::encode`) and, for a value derived from Plan, kit's fingerprint of each Plan entry it reads, so a node
//! reading `GROUND_Z` rebuilds only when `GROUND_Z` changes.

mod designs;
mod detail;
mod error;
mod extents;
pub mod flat;
mod items;
mod plan;
pub use geom::pymath;
mod scalars;
mod shapes;
mod source;
mod tables;
mod towers;

pub use designs::{
    BambooPrism, Break, ConservatoryRing, ConservatoryTower, Cut, DESIGNS, DancheongFrame, DancheongJunction,
    DesignName, Designs, DragonCrown, DragonGarden, Eave, FarCrown, Fin, Finial, GardenBreaks, GardenCrown, Gongpo,
    HallRing, HanjiLantern, InkCap, InkStone, JadePagoda, Lantern, LotusCap, LotusStar, Louvre, Petal, Pier,
    PierEnding, RingBeam, SkyPark, Slab, Terraces,
};
pub use detail::{
    BrassDetail, BridgeDetail, CrownDetail, DETAIL, Detail, FloorDetail, GardenDetail, JunctionDetail, LawnDetail,
    MastDetail, TaxiDetail, TreeDetail,
};
pub use error::DatumError;
pub use extents::extents;
pub use flat::{Leaf, Line, VARIANT_KEY, flatten};
pub use items::{DESIGNS_SEGMENT, Item};
pub use plan::{PLAN_FIELD, PLATE_KEY, PlanDerived, PlanScalars, Z_LOWER_KEY, Z_MAIN_KEY};
pub use scalars::{
    ALTITUDE_M, FADE_GONE, FALL_MARGIN_FLOORS, GROUND_Z, M_PER_STUD, PLAIN_MULLION, SEED, STADIUM_LOW_DEPTH, SUN,
    SUN_ELEV, TAXI_SAMPLES, TAXI_TOWER_MARGIN,
};
pub use shapes::{PlanRect, box_rect, catmull, rect, rect_dist, turned_reach};
pub use source::{Datum, DatumSource, FINGERPRINT_DOMAIN, PLAN_SEGMENT, SOURCE_PREFIX};
pub use tables::{CITY, City, OWN, Own, TAXI_ROUTES, TIER, TaxiRoute, Tier, Window, Windows};
pub use towers::{Bridge, Ring, TOWERS, Tower, tower};
