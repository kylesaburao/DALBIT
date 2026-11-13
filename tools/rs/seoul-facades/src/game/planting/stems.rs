//! The park's pine trunks and bamboo culms built as the Sky Garden builds them (brief 64 item 31.3.1), in place of the
//! study's upright boxes (`study::park::site::PINE_TRUNKS` and `CULMS`), each at the study's position and size:
//!
//! - **A pine's trunk** leans from its foot to its head in three round lengths with a bend, as
//!   `studio/context/skygarden_plan.py`'s `pine` lays it and `SkyGarden.pines` builds it. The study draws the trunk
//!   upright at the middle of its foot and head (html line 1223) and its top pad on the head (line 1224), so the head
//!   is the highest pad's centre across the ground and the foot its mirror about the box; a trunk with no pads stays
//!   upright.
//! - **A culm** is one round length from its foot to a top leaned off its axis, as `SkyGarden.bamboo`'s. The study's
//!   data holds no lean, so each culm's is drawn from [`Lcg`] seeded with [`CULM_SEED`], two draws a culm in the
//!   study's draw order, each over -1 to 1 times [`CULM_LEAN`] at the park's scale. Its crown follows its top
//!   ([`Culm::offset_at`]).
//!
//! [`stems`] gives the parts in the study's frame with the box each replaces; `planting` places them in the boxes'
//! own elements with the boxes' flags.

use geom::Vec3;

use super::plants::{Plant, PlantKind, Trunk};
use crate::game::park::solids::Local;
use crate::lower::limits::COINCIDENT;
use crate::names::{Builder, Mat};
use crate::study::park::{PS, site};
use crate::study::rng::Lcg;
use crate::study::{PieceTag, Tower};

/// The trunk's nodes after its foot, as shares of its height (`skygarden_plan.py`'s `pine`: `for f in (0.35, 0.7,
/// 1.0)`).
pub const TRUNK_CUTS: [f64; 3] = [0.35, 0.7, 1.0];
/// The bend's size at mid height (`pine`'s `math.sin(f * math.pi) * 0.6`).
pub const TRUNK_BEND: f64 = 0.6;
/// The bend's share of the lean, across it (`pine`'s `bend * 0.3`).
pub const TRUNK_SWAY: f64 = 0.3;
/// The top length's width over the trunk's (`SkyGarden.pines`' `p.r / 2`).
pub const TRUNK_TOP_SHARE: f64 = 0.5;
/// A culm top's most offset along each ground axis, in the garden plan's studs (`skygarden_plan.py`'s
/// `BAMBOO["lean"]`).
pub const CULM_LEAN: f64 = 1.2;
/// The seed of the culms' lean draws (the garden plan's seed, `skygarden_plan.py`'s `SEED`).
pub const CULM_SEED: u32 = 20_261_030;

/// One part that replaces a study box: the part, the box's tag and its material.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Stem {
    /// The part, in the study's frame.
    pub part: Local,
    /// The study box it replaces.
    pub tag: PieceTag,
    /// The box's material.
    pub mat: Mat,
}

/// One culm: its study box, foot, leaned top and width.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Culm {
    /// The study box.
    pub tag: PieceTag,
    /// The foot's centre.
    pub foot: Vec3,
    /// The top's centre.
    pub top: Vec3,
    /// The width (the study box's).
    pub width: f64,
}

impl Culm {
    /// The centre line's offset across the ground from its foot at height `y`.
    pub fn offset_at(&self, y: f64) -> Vec3 {
        let rise = self.top.y - self.foot.y;
        let f = if rise > 0.0 { (y - self.foot.y) / rise } else { 0.0 };
        let lean = self.top - self.foot;
        Vec3::new(lean.x * f, 0.0, lean.z * f)
    }

    /// The centre line's point `along` up the culm from its foot.
    pub fn point(&self, along: f64) -> Vec3 {
        let len = (self.top - self.foot).length();
        self.foot.lerp(self.top, if len > 0.0 { along / len } else { 0.0 })
    }

    /// Its length along its lean.
    pub fn length(&self) -> f64 {
        (self.top - self.foot).length()
    }
}

/// The park's trunk boxes at `at` of material `mat`, in the sink's order.
fn boxes(t: &Tower, mat: Mat, at: u32) -> Vec<(PieceTag, Trunk)> {
    t.boxes
        .get(mat)
        .unwrap_or_default()
        .iter()
        .filter(|b| b.tag.builder == Builder::Park && b.tag.site == at)
        .map(|b| (b.tag, Trunk::of(&b.piece)))
        .collect()
}

/// Every culm of `t`, in the study's draw order.
pub fn culms(t: &Tower) -> Vec<Culm> {
    let mut rng = Lcg(CULM_SEED);
    boxes(t, Mat::Bamboo, site::CULMS)
        .into_iter()
        .map(|(tag, b)| {
            let mut lean = || (rng.rnd() * 2.0 - 1.0) * CULM_LEAN * PS;
            let (dx, dz) = (lean(), lean());
            let [x, z] = b.axis;
            Culm {
                tag,
                foot: Vec3::new(x, b.span[0], z),
                top: Vec3::new(x + dx, b.span[1], z + dz),
                width: 2.0 * b.half,
            }
        })
        .collect()
}

/// The culm whose axis a crown at `centre` stands on, if any.
pub fn culm_under(culms: &[Culm], centre: Vec3) -> Option<&Culm> {
    culms
        .iter()
        .find(|c| (c.foot.x - centre.x).hypot(c.foot.z - centre.z) <= COINCIDENT)
}

/// A pine trunk's centre line: its foot, then a node at each of [`TRUNK_CUTS`], leaning to `head` across the ground
/// (its mirror about the box's axis is the foot).
pub fn pine_line(trunk: &Trunk, head: [f64; 2]) -> [Vec3; 4] {
    let [mx, mz] = trunk.axis;
    let (fx, fz) = (2.0 * mx - head[0], 2.0 * mz - head[1]);
    let (lx, lz) = (head[0] - fx, head[1] - fz);
    let [y0, y1] = trunk.span;
    let node = |f: f64| {
        let sway = (f * std::f64::consts::PI).sin() * TRUNK_BEND * TRUNK_SWAY;
        Vec3::new(fx + lx * f + lz * sway, y0 + (y1 - y0) * f, fz + lz * f - lx * sway)
    };
    [node(0.0), node(TRUNK_CUTS[0]), node(TRUNK_CUTS[1]), node(TRUNK_CUTS[2])]
}

/// The pine trunks' and the culms' parts: each pine trunk box of `t` as its three lengths (leaning as its pine in
/// `plants` does, upright with no pine), then each culm as its one length.
pub fn stems(t: &Tower, plants: &[Plant]) -> Vec<Stem> {
    let mut out = Vec::new();
    for (tag, upright) in boxes(t, Mat::Trunk, site::PINE_TRUNKS) {
        let trunk = plants
            .iter()
            .filter(|p| p.kind == PlantKind::Pine)
            .filter_map(|p| p.trunk)
            .find(|tr| tr.axis == upright.axis)
            .unwrap_or(upright);
        let width = 2.0 * trunk.half;
        for (k, pair) in trunk.line.windows(2).enumerate() {
            let across = if k + 2 < trunk.line.len() {
                width
            } else {
                width * TRUNK_TOP_SHARE
            };
            if let [a, b] = *pair {
                out.extend(Local::tube(a, b, across).map(|part| Stem {
                    part,
                    tag,
                    mat: Mat::Trunk,
                }));
            }
        }
    }
    for c in culms(t) {
        out.extend(Local::tube(c.foot, c.top, c.width).map(|part| Stem {
            part,
            tag: c.tag,
            mat: Mat::Bamboo,
        }));
    }
    out
}
