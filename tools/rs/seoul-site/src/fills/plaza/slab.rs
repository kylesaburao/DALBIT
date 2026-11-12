//! What S4's courses lay before they are written: a [`Slab`] (a turned rect between two heights, its finish, family,
//! flags, and whether it is a walkable or planted top and a base), and the house values they are laid by ([`Rules`]:
//! the district's paving grid and levels, Kit.Detail's coplanar step and brass line).

use poly::Rect;

use crate::facts::District;
use crate::primaries::view::SiteView;

/// One part a course lays (`Out.box`'s arguments).
#[derive(Clone, Debug, PartialEq)]
pub struct Slab {
    /// The plan rect.
    pub rect: Rect,
    /// Its bottom.
    pub z0: f64,
    /// Its top.
    pub z1: f64,
    /// The finish key.
    pub finish: &'static str,
    /// The model family (`names::rows::family`).
    pub family: &'static str,
    /// The flags.
    pub flags: &'static str,
    /// The top's surface class, when it is a walkable or planted top (`SURF_*`).
    pub surface: Option<&'static str>,
    /// Whether it closes the site from below (`Out.bases`).
    pub base: bool,
}

/// The house values the courses are laid by.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Rules {
    /// `JOINT` (DistrictPlan `PLACES.D.joint_w`).
    pub joint: f64,
    /// `GRID` (`PLACES.D.joint_step`).
    pub grid: f64,
    /// `BAND` (`PLACES.D.band_w`).
    pub band: f64,
    /// `BAND_EVERY` (`PLACES.D.band_every`).
    pub band_every: u32,
    /// `ROAD_Z` (`GROUND.D.road_z`).
    pub road_z: f64,
    /// `MAX_PART` (`GROUND.D.max_part`).
    pub max_part: f64,
    /// `SET` (Kit.Detail `COPLANAR_SET`).
    pub set: f64,
    /// `BRASS_W` (Kit.Detail `BRASS_LINE`).
    pub brass_w: f64,
}

impl Rules {
    /// The rules of `district` with Kit.Detail's `COPLANAR_SET` and `BRASS_LINE`.
    #[must_use]
    pub fn new(district: &District, set: f64, brass_w: f64) -> Self {
        Self {
            joint: district.joint,
            grid: district.grid,
            band: district.band,
            band_every: district.band_every,
            road_z: district.road_z,
            max_part: district.max_part,
            set,
            brass_w,
        }
    }

    /// The top of overlay layer `n`: `n` coplanar steps over the paving (`L`).
    #[must_use]
    pub fn l(&self, n: u32) -> f64 {
        f64::from(n) * self.set
    }
}

/// The finish keys, flags and surface classes S4 lays, until S5's `names::rows::finish` lands and replaces them.
pub mod look {
    /// `F_SLAB`.
    pub const SLAB: &str = "P:Stone";
    /// `F_BAND`.
    pub const BAND: &str = "P:Paving";
    /// `F_BED`.
    pub const BED: &str = "P:Concrete";
    /// `F_DARK`.
    pub const DARK: &str = "P:BlackStone";
    /// `F_BRASS`.
    pub const BRASS: &str = "P:Brass";
    /// `F_LAWN`.
    pub const LAWN: &str = "P:Lawn";
    /// `LOCKED`.
    pub const LOCKED: &str = "s";
    /// `FLAG_S + FLAG_N`.
    pub const LOCKED_NO_SHADOW: &str = "sn";
    /// `SURF_PAVE`.
    pub const SURF_PAVE: &str = "pave";
    /// `SURF_OVER`.
    pub const SURF_OVER: &str = "overlay";
    /// `SURF_LAWN`.
    pub const SURF_LAWN: &str = "lawn";
    /// `SIGN_FONT`.
    pub const SIGN_FONT: &str = "LabelFont";
    /// `FACE_LEFT`.
    pub const FACE_LEFT: &str = "Left";
    /// `FACE_RIGHT`.
    pub const FACE_RIGHT: &str = "Right";
}

/// Kit.Detail's `BRASS_LINE` (`seoul_landscape_base.BRASS_W`, `seoul_landscape_base.py:62`).
pub const BRASS_LINE_PATH: [&str; 2] = [seoul_core::consts::kit_refs::DETAIL, "BRASS_LINE"];

/// Borrowed polygons, as poly's cuts take them.
#[must_use]
pub fn polys(list: &[Vec<geom::Vec2>]) -> Vec<&[geom::Vec2]> {
    list.iter().map(Vec::as_slice).collect()
}

/// The boulevard's outer sidewalk edges (`district["boulevard"]`): its south walk's south edge, its north walk's north
/// edge.
#[must_use]
pub fn boulevard(s: &SiteView) -> [f64; 2] {
    let b = &s.frame().boulevard;
    [b[0][1], b[2][3]]
}

/// The rules of the view's district with the node's Kit.Detail inputs (`COPLANAR_SET`, [`BRASS_LINE_PATH`]).
pub fn rules_from(s: &SiteView, inputs: &graph::BuildInputs) -> Result<Rules, graph::BuildError> {
    use seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
    use seoul_core::sources::kit_number_from;
    Ok(Rules::new(
        &s.facts.district,
        kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        kit_number_from(inputs, &BRASS_LINE_PATH)?,
    ))
}
