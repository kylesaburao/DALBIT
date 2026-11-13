//! The DistrictPlan page's keys the Site reads (`DistrictPlan.luau`, written by `district_plan.py`'s export), one
//! constant each.

/// `GROUND`.
pub const GROUND: &str = "GROUND";
/// `PLACES`.
pub const PLACES: &str = "PLACES";
/// A table's design values, `D` (`GROUND.D`, `PLACES.D`, `GROUND.street.D`).
pub const D: &str = "D";
/// `STREETS`.
pub const STREETS: &str = "STREETS";
/// `LANE`: a lane's width.
pub const LANE: &str = "LANE";
/// `BLOCKS`.
pub const BLOCKS: &str = "BLOCKS";

/// `GROUND.D.road_z`.
pub const ROAD_Z: &str = "road_z";
/// `GROUND.D.ground_t`.
pub const GROUND_T: &str = "ground_t";
/// `GROUND.D.reach`.
pub const REACH: &str = "reach";
/// `GROUND.D.east_lawn`.
pub const EAST_LAWN: &str = "east_lawn";
/// `GROUND.D.max_part`.
pub const MAX_PART: &str = "max_part";
/// `GROUND.plates`: the ground's plate rects.
pub const PLATES: &str = "plates";
/// `GROUND.street`.
pub const STREET: &str = "street";

/// `PLACES.D.joint_w`.
pub const JOINT_W: &str = "joint_w";
/// `PLACES.D.joint_step`.
pub const JOINT_STEP: &str = "joint_step";
/// `PLACES.D.band_w`.
pub const BAND_W: &str = "band_w";
/// `PLACES.D.band_every`.
pub const BAND_EVERY: &str = "band_every";

/// A street's or block's `id`.
pub const ID: &str = "id";
/// A street's centre line, `c`.
pub const C: &str = "c";
/// A street's `median`.
pub const MEDIAN: &str = "median";
/// A street's `lanes`.
pub const LANES: &str = "lanes";
/// A street's `sidewalks` (south or west, north or east).
pub const SIDEWALKS: &str = "sidewalks";
/// A block's `rect`.
pub const RECT: &str = "rect";

/// Dalbit-daero's id (`district_plan.ST["BV"]`).
pub const BOULEVARD: &str = "BV";
/// Saebyeok-gil's id (`district_plan.ST["EE"]`).
pub const SAEBYEOK: &str = "EE";
/// The prefix of the boulevard extension's walk regions' ids (`BVX_S`, `BVX_N`: `district_plan.site_walks`).
pub const BOULEVARD_WALKS: &str = "BVX_";
/// The Site's walk regions' ids among the BLOCKS rows (`district_plan.site_walks`' `row` regions, `district_plan.py:534`
/// to `:553`): their rects are `site_walk_rects()`.
pub const SITE_WALK_REGIONS: [&str; 6] = ["BVX_S", "BVX_N", "HG_W", "HE_S", "HG_E", "HE_N"];

/// The StreetKit pieces and fields the Site reads (`GROUND.street.D.<piece>.<field>`).
pub mod street {
    /// `tree`.
    pub const TREE: &str = "tree";
    /// `tree.crown`.
    pub const CROWN: &str = "crown";
    /// `grate`.
    pub const GRATE: &str = "grate";
    /// `grate.w`, `planter.w`.
    pub const W: &str = "w";
    /// `lamp`.
    pub const LAMP: &str = "lamp";
    /// `lamp.head_l`.
    pub const HEAD_L: &str = "head_l";
    /// `lamp.foot_r`.
    pub const FOOT_R: &str = "foot_r";
    /// `bench`.
    pub const BENCH: &str = "bench";
    /// `bench.l`, `planter.l`.
    pub const L: &str = "l";
    /// `planter`.
    pub const PLANTER: &str = "planter";
    /// `bin`.
    pub const BIN: &str = "bin";
    /// `bollard`.
    pub const BOLLARD: &str = "bollard";
    /// `bin.r`, `bollard.r`.
    pub const R: &str = "r";
}
