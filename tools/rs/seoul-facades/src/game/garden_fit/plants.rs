//! The planting's detail (the plan's G2 and G5, and the trees of GUST, NEEDLE and SKY GATE's terraces), beside the
//! plants `game::planting` builds, which keep their place and size:
//!
//! - **Bamboo node rings** ([`node_rings`]): a ring every [`NODE_PITCH`] up each culm, on its leaning centre line.
//! - **Rocks** ([`rocks`]): two more pieces a rock (`shapes::rock_extras`), inside the blob's margin, and a moss pad
//!   round each rock that stands in a lawn.
//! - **Moss at the pines' feet** ([`pine_moss`]): a pad round each pine's foot. A pad is a low block of the lawn's
//!   finish on the lawn's top, held inside its lawn; no lawn changes. It is a block turned an eighth of a turn, not a
//!   disc: a block's top steps back from a plane it would share with another finish, which a disc's can't.
//! - **Trees** ([`trees`]): each `tree()` tree gains two limbs and two spur lobes inside its blob
//!   (`shapes::tree_extras`); on GUST and NEEDLE it gains a soil ring at its foot, and on GUST's planted steps
//!   (`plantTerrace`'s trees) an understorey shrub of three stacked discs under its canopy, a third of them azaleas
//!   as the park's are, standing on the step's top: its foot's plane is a declared floor of the package
//!   (`Fit::floor`), so it stays on the step whatever else stands there.

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;

use super::{FLAGS, Fit, THIN};
use crate::Result;
use crate::game::ceiling::finish as finish_of_key;
use crate::game::layers::DetailLayer;
use crate::game::park::solids::Local;
use crate::game::park::{ParkBox, park_boxes};
use crate::game::planting::finish_key;
use crate::game::planting::plants::{Mass, Plant, PlantKind, plants as all_plants};
use crate::game::planting::shapes::{
    Piece, ROCK_RISE, ROCK_TALL, TREE_FOOT, ico_long, margin, rock_extras, tree_extras,
};
use crate::game::planting::stems::culms;
use crate::lower::LowerError;
use crate::lower::limits::EPS;
use crate::names::{Helper, Mat};
use crate::study::park::site;
use crate::study::rng::Lcg;

/// The node rings' spacing up a culm, studs: twice the Sky Garden's (`skygarden_plan.py`'s `BAMBOO["node"]`, 5), about
/// one ring to 10 studs of culm.
pub const NODE_PITCH: f64 = 10.0;
/// A node ring's diameter over its culm's, and its height (`BAMBOO["node_r"]`, `BAMBOO["node_h"]`).
pub const NODE_R: f64 = 1.25;
pub const NODE_H: f64 = THIN;
/// A moss pad's height over its lawn: the package's least size.
pub const MOSS_T: f64 = THIN;
/// How far a moss pad is let into its lawn, of its lawn's finish: its foot lies inside the lawn, so it shares no plane
/// with the foot of anything else that stands on the lawn. Less than a lawn is thick.
pub const MOSS_SINK: f64 = MOSS_T / 2.0;
/// A rock's moss pad's radius over the rock's wider semi-axis, and a pine's over its trunk's width.
pub const MOSS_ROCK: f64 = 1.8;
pub const MOSS_PINE: f64 = 2.5;
/// A soil ring's diameter over its tree's canopy radius, and its height.
pub const SOIL_RING: f64 = 0.7;
pub const SOIL_T: f64 = 0.3;
/// An understorey shrub: its distance from its tree's trunk, its radius and its height, each over the tree's canopy
/// radius (under the canopy, so on the deck the tree stands on).
pub const SHRUB_OUT: f64 = 0.7;
pub const SHRUB_R: f64 = 0.3;
pub const SHRUB_H: f64 = 0.35;
/// A shrub's three discs, foot to top: each one's radius over the shrub's and its share of the height.
pub const SHRUB_DISCS: [[f64; 2]; 3] = [[1.0, 0.4], [0.8, 0.35], [0.5, 0.25]];
/// Every third shrub flowers, from the first (the park's azaleas, html line 1235).
pub const SHRUB_FLOWERS: usize = 3;
/// The seed of the shrubs' directions from their trees (the garden plan's seed, `skygarden_plan.py`'s `SEED`).
pub const SHRUB_SEED: u32 = 20_261_030;

/// The study's up.
const UP: usize = 1;

/// The planting's detail.
pub fn plants(fit: &mut Fit<'_>) -> Result<()> {
    let all = all_plants(fit.inputs.t)?;
    let boxes = park_boxes(fit.inputs.t);
    node_rings(fit)?;
    fit.mark("G2 node rings");
    rocks(fit, &all, &boxes)?;
    pine_moss(fit, &all, &boxes)?;
    fit.mark("G5 rocks and moss");
    trees(fit, &all)?;
    fit.mark("trees");
    Ok(())
}

/// G2: the culms' node rings.
fn node_rings(fit: &mut Fit<'_>) -> Result<()> {
    let finish = fit.finish(Mat::Bamboo);
    for culm in culms(fit.inputs.t) {
        let mut along = NODE_PITCH;
        while along < culm.length() {
            let (a, b) = (culm.point(along - NODE_H / 2.0), culm.point(along + NODE_H / 2.0));
            if let Some(ring) = Local::tube(a, b, culm.width * NODE_R) {
                fit.add(culm.tag, ring, finish.clone(), FLAGS, DetailLayer::NodeRing)?;
            }
            along += NODE_PITCH;
        }
    }
    Ok(())
}

/// One of `planting`'s pieces as this package's part, with its role's finish.
fn piece(fit: &mut Fit<'_>, p: &Piece) -> Result<()> {
    let key = finish_key(p.role, p.mass.mat).ok_or(LowerError::Unmapped {
        tag: p.mass.tag,
        why: "a planting part with no finish key",
    })?;
    let part = Local {
        shape: p.shape,
        centre: p.centre,
        axes: p.axes,
        size: p.size,
    };
    fit.add(p.mass.tag, part, finish_of_key(key)?, FLAGS, DetailLayer::Planting)?;
    Ok(())
}

/// A moss pad at (`x`, `z`) on the lawn of `boxes` that holds the point at height `y`, `radius` wide at most and
/// held inside that lawn; none when no lawn holds it or the pad would be narrower than `least`.
fn moss(
    fit: &mut Fit<'_>,
    host: crate::study::PieceTag,
    boxes: &[ParkBox],
    at: [f64; 3],
    radius: f64,
    least: f64,
) -> Result<()> {
    let [x, y, z] = at;
    let Some(bed) = boxes.iter().find(|b| {
        b.site() == site::BEDS
            && b.lo[0] <= x
            && b.hi[0] >= x
            && b.lo[2] <= z
            && b.hi[2] >= z
            && b.lo[UP] <= y + EPS
            && b.top() >= y - EPS
    }) else {
        return Ok(());
    };
    let room = (x - bed.lo[0]).min(bed.hi[0] - x).min(z - bed.lo[2]).min(bed.hi[2] - z);
    let radius = radius.min(room);
    if radius < least {
        return Ok(());
    }
    let pad = moss_pad(Vec3::new(x, bed.top(), z), radius);
    let finish = fit.finish(bed.mat);
    fit.add(host, pad, finish, FLAGS, DetailLayer::Planting)?;
    Ok(())
}

/// G5: the rocks' two more pieces and their moss pads.
fn rocks(fit: &mut Fit<'_>, all: &[Plant], boxes: &[ParkBox]) -> Result<()> {
    for rock in all.iter().filter(|p| p.kind == PlantKind::Rock) {
        for mass in &rock.masses {
            for p in rock_extras(mass) {
                piece(fit, &p)?;
            }
            // The rock's foot on the ground, and its base's reach.
            let (c, s) = (mass.centre, mass.semi);
            let ground = c.y - ROCK_RISE / ROCK_TALL * s.y;
            let reach = s.x.max(s.z);
            // The pad stops short of every other rock, so it runs under none.
            let room = all
                .iter()
                .filter(|p| p.kind == PlantKind::Rock)
                .flat_map(|p| &p.masses)
                .filter(|other| other.tag != mass.tag)
                .map(|other| {
                    let d = (other.centre.x - c.x).hypot(other.centre.z - c.z);
                    d - (1.0 + margin(PlantKind::Rock)) * other.semi.x.max(other.semi.z)
                })
                .fold(f64::INFINITY, f64::min);
            let radius = (MOSS_ROCK * reach).min(room);
            moss(fit, mass.tag, boxes, [c.x, ground, c.z], radius, ico_long() * reach)?;
        }
    }
    Ok(())
}

/// G5: the moss pads at the pines' feet.
fn pine_moss(fit: &mut Fit<'_>, all: &[Plant], boxes: &[ParkBox]) -> Result<()> {
    for trunk in boxes.iter().filter(|b| b.site() == site::PINE_TRUNKS) {
        let mid = trunk.centre();
        // The trunk's leaning foot, when its pine leans.
        let foot = all
            .iter()
            .filter(|p| p.kind == PlantKind::Pine)
            .filter_map(|p| p.trunk)
            .find(|t| t.axis == [mid[0], mid[2]])
            .map_or(Vec3::new(mid[0], trunk.lo[UP], mid[2]), |t| t.line[0]);
        let width = (trunk.hi[0] - trunk.lo[0]).min(trunk.hi[2] - trunk.lo[2]);
        moss(
            fit,
            trunk.tag,
            boxes,
            [foot.x, foot.y, foot.z],
            MOSS_PINE * width,
            width,
        )?;
    }
    Ok(())
}

/// The richer trees, and GUST's and NEEDLE's soil rings and understorey shrubs.
fn trees(fit: &mut Fit<'_>, all: &[Plant]) -> Result<()> {
    let tower = fit.inputs.place.tower;
    let rings = matches!(tower, TowerKey::Gust | TowerKey::Needle);
    let soil = fit.finish(Mat::Trunk);
    let mut rng = Lcg(SHRUB_SEED);
    let mut shrub = 0;
    for tree in all.iter().filter(|p| p.kind == PlantKind::Tree) {
        for mass in &tree.masses {
            for p in tree_extras(mass)? {
                piece(fit, &p)?;
            }
            let a = mass.semi.x;
            let foot = tree_foot(mass);
            if rings {
                let ring = soil_ring(foot, a);
                fit.add(mass.tag, ring, soil.clone(), FLAGS, DetailLayer::Planting)?;
            }
            if shrubbed(tower, mass) {
                let mat = if shrub % SHRUB_FLOWERS == 0 {
                    Mat::Azalea
                } else {
                    Mat::Green
                };
                understorey(fit, mass, foot, rng.rnd() * std::f64::consts::TAU, mat)?;
                shrub += 1;
            }
        }
    }
    Ok(())
}

/// Whether the tree `mass` on `tower` gains an understorey shrub: a tree of GUST's planted steps (`plantTerrace`'s).
pub(crate) fn shrubbed(tower: TowerKey, mass: &Mass) -> bool {
    tower == TowerKey::Gust && mass.tag.helper == Helper::PlantTerrace
}

/// The foot of the tree `mass`, study space: where the study's `tree()` stands it, and its soil ring and shrub with it.
pub(crate) fn tree_foot(mass: &Mass) -> Vec3 {
    mass.centre - Vec3::Y * (TREE_FOOT * mass.semi.x)
}

/// One understorey shrub of `mat` under the tree `mass`, `turn` radians round its trunk from the study's x, standing on
/// the floor at its tree's foot `foot`, which it declares.
fn understorey(fit: &mut Fit<'_>, mass: &Mass, foot: Vec3, turn: f64, mat: Mat) -> Result<()> {
    fit.floor(foot.y);
    let finish = fit.finish(mat);
    let layer = if mat == Mat::Azalea {
        DetailLayer::Bloom
    } else {
        DetailLayer::Shrub
    };
    for disc in understorey_discs(mass.semi.x, foot, turn) {
        fit.add(mass.tag, disc, finish.clone(), FLAGS, layer)?;
    }
    Ok(())
}

/// A moss pad standing on the ground at `ground` (its foot let into it by [`MOSS_SINK`]), `radius` to its corners: a
/// block turned an eighth of a turn (module doc).
pub(crate) fn moss_pad(ground: Vec3, radius: f64) -> Local {
    // The turned square's corners reach the radius.
    let side = radius * std::f64::consts::SQRT_2;
    Local::turned(
        ground + Vec3::Y * ((MOSS_T - MOSS_SINK) / 2.0),
        std::f64::consts::FRAC_PI_4,
        [side, side, MOSS_T + MOSS_SINK],
    )
}

/// The soil ring at the foot `foot` of a tree whose canopy is `canopy` in radius.
pub(crate) fn soil_ring(foot: Vec3, canopy: f64) -> Local {
    Local::disc(foot + Vec3::Y * (SOIL_T / 2.0), SOIL_RING * canopy, SOIL_T)
}

/// The understorey shrub of a tree whose canopy is `canopy` in radius, standing at its foot `foot`: [`shrub_discs`]
/// [`SHRUB_OUT`] of the canopy out, `turn` radians round the trunk from the study's x, [`SHRUB_R`] of the canopy in
/// radius and [`SHRUB_H`] of it high.
pub(crate) fn understorey_discs(canopy: f64, foot: Vec3, turn: f64) -> [Local; 3] {
    let at = foot + Vec3::new(turn.cos(), 0.0, turn.sin()) * (SHRUB_OUT * canopy);
    shrub_discs(at, [SHRUB_R, SHRUB_H], canopy)
}

/// A shrub of three stacked discs ([`SHRUB_DISCS`]) standing at `at`, `radius` across at its foot and `height` high,
/// each times `scale`. The products run in the order the terraces' shrubs always took them (a disc's share, then the
/// size, then the scale), so they keep their exact doubles.
pub(crate) fn shrub_discs(at: Vec3, [radius, height]: [f64; 2], scale: f64) -> [Local; 3] {
    let mut y = at.y;
    SHRUB_DISCS.map(|[wide, share]| {
        let tall = share * height * scale;
        let disc = Local::disc(Vec3::new(at.x, y + tall / 2.0, at.z), 2.0 * wide * radius * scale, tall);
        y += tall;
        disc
    })
}
