//! What S4's courses lay before they are written: a [`Slab`] (a turned rect between two heights, its finish, family,
//! flags, and whether it is a walkable or planted top and a base), and the house values they are laid by ([`Rules`]:
//! the district's paving grid and levels, Kit.Detail's coplanar step and brass line).

use poly::Rect;

use crate::error::SiteError;
use crate::facts::{District, Surface};
use crate::fills::out::{Course, Out};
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
    /// The top's surface class, when it is a walkable or planted top ([`Surface`]).
    pub surface: Option<Surface>,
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

/// The rules of the view's district with the node's Kit.Detail inputs (`COPLANAR_SET`, `BRASS_LINE`).
pub fn rules_from(s: &SiteView, inputs: &graph::BuildInputs) -> Result<Rules, graph::BuildError> {
    use crate::consts::base::kit_reads::{BRASS_LINE_PATH, COPLANAR_SET_PATH};
    use seoul_core::sources::kit_number_from;
    Ok(Rules::new(
        &s.facts.district,
        kit_number_from(inputs, &COPLANAR_SET_PATH)?,
        kit_number_from(inputs, &BRASS_LINE_PATH)?,
    ))
}

/// The plaza's Meta placement (the exits' too).
pub const PLAZA_PLACEMENT: &str = crate::names::rows::EXIT_PLACEMENT;
/// The entry plaza's Meta placement (`seoul_landscape_entry.py:26`).
pub const ENTRY_PLACEMENT: &str = "entry";
/// The lawn's Meta placement (`seoul_landscape.py:1033`).
pub const LAWN_PLACEMENT: &str = "grounds";

/// Writes `slabs` under one Meta row (`house.site.<role>.001`, `placement`): each part's index, in order.
pub fn lay(out: &mut Out, role: &str, placement: &str, slabs: &[Slab]) -> Result<Vec<u32>, SiteError> {
    let meta = out.house_meta(role, placement)?;
    slabs
        .iter()
        .map(|s| {
            let mut c = Course::new(s.z0, s.z1, s.finish, s.family, meta).flags(s.flags);
            if let Some(top) = s.surface {
                c = c.surface(top);
            }
            if s.base {
                c = c.base();
            }
            out.part(&s.rect, &c)
        })
        .collect()
}

/// The towers a fill reads, from its reads' footprint ids, in order.
pub fn towers_of(reads: &[graph::NodeId]) -> Vec<seoul_core::facts::tower_key::TowerKey> {
    reads
        .iter()
        .filter(|id| id.kind() == crate::names::kinds::FOOTPRINT)
        .filter_map(|id| seoul_core::facts::tower_key::TowerKey::from_key(id.key()))
        .collect()
}

/// A fill's view, rules and writer: the view of its reads (`fills::primaries`), the rules with its Kit inputs, and an
/// [`Out`] for the element `kind.key`.
pub fn start(
    kind: &str,
    key: &str,
    reads: &[graph::NodeId],
    inputs: &graph::BuildInputs,
) -> Result<(SiteView, Rules, Out), graph::BuildError> {
    let s = SiteView::from_inputs(inputs, crate::names::kinds::Layer::Fill, &towers_of(reads))?;
    let rules = rules_from(&s, inputs)?;
    let id = seoul_core::ElementId::of(crate::names::ids::SECTION, kind, key).map_err(SiteError::from)?;
    Ok((s, rules, Out::new(id)))
}
