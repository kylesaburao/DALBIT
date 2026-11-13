//! The planter (`Fitout.luau` `planter`): a walled box of soil on a kick under a proud lip, with or without a tree
//! (`Fitout.luau` `tree`) standing in its soil. A trough is a long planter.

use std::f64::consts::TAU;

use cache::FingerprintBuilder;
use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;

use super::{DECOR, Frame, HALF, Layer, PieceOut, PieceValues, SOLID};
use crate::Result;
use crate::study::PieceTag;
use crate::study::rng::Lcg;

/// `Kit.Detail.PLANTER_WALL`.
const WALL: [&str; 2] = ["Detail", "PLANTER_WALL"];
/// `Kit.Detail.HWA_PLANTER_H`.
const HEIGHT: [&str; 2] = ["Detail", "HWA_PLANTER_H"];
/// `Kit.Detail.PLANTER_GRASS_DROP`.
const SOIL_DROP: [&str; 2] = ["Detail", "PLANTER_GRASS_DROP"];
/// `Kit.Detail.PLANTER_TREE_TRUNK`.
const TRUNK: [&str; 2] = ["Detail", "PLANTER_TREE_TRUNK"];
/// `Kit.Detail.PLANTER_TREE_STEMS`.
const STEMS: [&str; 2] = ["Detail", "PLANTER_TREE_STEMS"];
/// `Kit.Detail.PLANTER_TREE_LEVELS`.
const LEVELS: [&str; 2] = ["Detail", "PLANTER_TREE_LEVELS"];
/// `Kit.Detail.PLANTER_TREE_TAPER`.
const TAPER: [&str; 2] = ["Detail", "PLANTER_TREE_TAPER"];
/// `Kit.Detail.UMBRA_TREE_LEAN`.
const LEAN: [&str; 2] = ["Detail", "UMBRA_TREE_LEAN"];
/// `Kit.Detail.UMBRA_TREE_KINK`.
const KINK: [&str; 2] = ["Detail", "UMBRA_TREE_KINK"];
/// `Kit.Detail.UMBRA_TREE_BRANCH`.
const BRANCH: [&str; 2] = ["Detail", "UMBRA_TREE_BRANCH"];
/// `Kit.Detail.UMBRA_TREE_BRANCH_LEN`.
const BRANCH_LEN: [&str; 2] = ["Detail", "UMBRA_TREE_BRANCH_LEN"];
/// `Kit.Detail.UMBRA_FOLIAGE`.
const FOLIAGE: [&str; 2] = ["Detail", "UMBRA_FOLIAGE"];
/// `Kit.Plan.AVATAR_H`.
const AVATAR_H: [&str; 2] = ["Plan", "AVATAR_H"];

/// The planter's values, studs (and the tree's counts and degrees), as the house's HWA planters take them (`init.luau`
/// `hwaTree`).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct PlanterValues {
    /// `Detail.PLANTER_WALL`: the walls' thickness.
    pub wall: f64,
    /// `Detail.HWA_PLANTER_H`: the box's height to the lip's top.
    pub height: f64,
    /// `Detail.PLANTER_GRASS_DROP`: the soil's drop under the top.
    pub soil_drop: f64,
    /// `Detail.PLANTER_TREE_TRUNK`: a stem's section at its foot.
    pub trunk: f64,
    /// `Detail.PLANTER_TREE_STEMS`: the stems from the foot.
    pub stems: f64,
    /// `Detail.PLANTER_TREE_LEVELS`: the segments per stem.
    pub levels: f64,
    /// `Detail.PLANTER_TREE_TAPER`: a level's section over the one below (and a branch's over its stem's).
    pub taper: f64,
    /// `Detail.UMBRA_TREE_LEAN`: a stem's lean from upright, degrees.
    pub lean: f64,
    /// `Detail.UMBRA_TREE_KINK`: the most a segment's lean and heading turn at random, degrees.
    pub kink: f64,
    /// `Detail.UMBRA_TREE_BRANCH`: a branch's lean beyond its stem's, degrees.
    pub branch: f64,
    /// `Detail.UMBRA_TREE_BRANCH_LEN`: a branch's length over its stem segment's.
    pub branch_len: f64,
    /// `Detail.UMBRA_FOLIAGE`: a foliage cube's side.
    pub foliage: f64,
    /// `Plan.AVATAR_H`: a segment whose foot is under this over the floor collides; the rest are decor.
    pub collide_below: f64,
}

impl PlanterValues {
    /// Reads them from `kit`, adding their text's fingerprints to `print`.
    pub(super) fn read(
        kit: &Kit,
        mut print: FingerprintBuilder,
    ) -> std::result::Result<(Self, FingerprintBuilder), kit::KitError> {
        let paths = [
            WALL, HEIGHT, SOIL_DROP, TRUNK, STEMS, LEVELS, TAPER, LEAN, KINK, BRANCH, BRANCH_LEN, FOLIAGE, AVATAR_H,
        ];
        for path in &paths {
            print = print.fingerprint(&kit.fingerprint(path)?);
        }
        let values = Self {
            wall: kit.number(&WALL)?,
            height: kit.number(&HEIGHT)?,
            soil_drop: kit.number(&SOIL_DROP)?,
            trunk: kit.number(&TRUNK)?,
            stems: kit.number(&STEMS)?,
            levels: kit.number(&LEVELS)?,
            taper: kit.number(&TAPER)?,
            lean: kit.number(&LEAN)?,
            kink: kit.number(&KINK)?,
            branch: kit.number(&BRANCH)?,
            branch_len: kit.number(&BRANCH_LEN)?,
            foliage: kit.number(&FOLIAGE)?,
            collide_below: kit.number(&AVATAR_H)?,
        };
        Ok((values, print))
    }
}

/// The planter's finishes.
#[derive(Clone, Debug, PartialEq)]
pub struct PlanterFinish {
    /// The kick and the walls.
    pub body: FinishKey,
    /// The lip.
    pub lip: FinishKey,
    /// The soil.
    pub soil: FinishKey,
}

/// A planter's tree (the caller's part of `Fitout.tree`'s spec; the rest is [`PlanterValues`]).
#[derive(Clone, Debug, PartialEq)]
pub struct PlanterTree {
    /// Its stems' rise over the soil.
    pub height: f64,
    /// The seed its kinks are drawn from (the study's generator, [`Lcg`]).
    pub seed: u32,
    /// The stems and branches.
    pub bark: FinishKey,
    /// The foliage cubes.
    pub foliage: FinishKey,
}

/// A planter (`Fitout.luau` `planter`), its walls' outside `length` along local x and `depth` along local y centred on
/// the frame's origin, [`PlanterValues::height`] high: a kick [`PieceValues::kick_h`] high set back
/// [`PieceValues::kick_d`]; walls [`PlanterValues::wall`] thick from their shared corners (`Kit.trimRect`: the walls
/// along local x run the whole length, the end walls stand between them) up to the lip; the lip
/// [`PieceValues::ledge_t`] high, [`PieceValues::recess`] proud of the walls all round and as much wider; and the soil
/// inside, [`PlanterValues::soil_drop`] under the top. With `tree`, a tree stands in the soil at the centre
/// ([`tree`]). Its footprint is the walls' outside grown by [`PieceValues::recess`].
pub fn planter(
    frame: &Frame,
    length: f64,
    depth: f64,
    tree: Option<&PlanterTree>,
    finish: &PlanterFinish,
    v: &PieceValues,
    source: PieceTag,
) -> Result<PieceOut> {
    let p = &v.planter;
    let mut lay = Layer::new(frame, source, v);
    let (hx, hy) = (length * HALF, depth * HALF);
    let zk = v.kick_h;
    let z_top = p.height;
    let z_lip = z_top - v.ledge_t;
    let k = v.kick_d;
    lay.add(
        Vec3::new(-hx + k, -hy + k, 0.0),
        Vec3::new(hx - k, hy - k, zk),
        &finish.body,
        SOLID,
    )?;
    trim_rect(&mut lay, [hx, hy], p.wall, [zk, z_lip], &finish.body)?;
    let r = v.recess;
    trim_rect(&mut lay, [hx + r, hy + r], p.wall + r, [z_lip, z_top], &finish.lip)?;
    let w = p.wall;
    let z_soil = z_top - p.soil_drop;
    lay.add(
        Vec3::new(-hx + w, -hy + w, zk),
        Vec3::new(hx - w, hy - w, z_soil),
        &finish.soil,
        SOLID,
    )?;
    if let Some(t) = tree {
        grow(&mut lay, t, p, z_soil)?;
    }
    Ok(lay.finish())
}

/// A closed ring of members `w` wide round the inside of the local rect `half` (half its sides, centred on the
/// origin), from `z[0]` to `z[1]` (`Kit.trimRect`): in its order the near side, the +x end, the far side and the -x
/// end; the sides along local x run its whole length and the ends stand between them.
fn trim_rect(lay: &mut Layer<'_>, half: [f64; 2], w: f64, z: [f64; 2], finish: &FinishKey) -> Result<()> {
    let [hx, hy] = half;
    let members = [
        (-hx, hx, -hy, -hy + w),
        (hx - w, hx, -hy + w, hy - w),
        (-hx, hx, hy - w, hy),
        (-hx, -hx + w, -hy + w, hy - w),
    ];
    for (x0, x1, y0, y1) in members {
        lay.add(Vec3::new(x0, y0, z[0]), Vec3::new(x1, y1, z[1]), finish, SOLID)?;
    }
    Ok(())
}

/// A tree (`Fitout.luau` `tree`) standing on the soil at `z_soil` at the origin, from square segments: its stems
/// spread evenly round the compass, each of [`PlanterValues::levels`] straight segments leaning
/// [`PlanterValues::lean`] and turned at random by up to [`PlanterValues::kink`]; from each joint a branch
/// [`PlanterValues::branch_len`] of its segment leaves to alternate sides, leaning [`PlanterValues::branch`] more; each
/// level [`PlanterValues::taper`] the section of the one below, and a branch the same of its stem's. A foliage cube
/// [`PlanterValues::foliage`] across (decor) stands on every tip. A segment whose foot is
/// [`PlanterValues::collide_below`] or more over the floor is decor. Each segment runs half its section past both ends
/// so the joints close at the kinks.
fn grow(lay: &mut Layer<'_>, t: &PlanterTree, p: &PlanterValues, z_soil: f64) -> Result<()> {
    let mut rng = Lcg(t.seed);
    let mut jitter = |deg: f64| (deg * (2.0 * rng.rnd() - 1.0)).to_radians();
    let tree = Tree { t, p };
    let stems = p.stems as u32;
    let levels = p.levels as u32;
    let rise = t.height / p.levels;
    for s in 0..stems {
        let heading = TAU * f64::from(s) / p.stems + jitter(p.kink);
        let (mut a, mut w, mut side) = (Vec3::new(0.0, 0.0, z_soil), p.trunk, 1.0);
        for k in 1..=levels {
            let tilt = p.lean.to_radians() + jitter(p.kink);
            let h = heading + jitter(p.kink);
            let len = rise / tilt.cos();
            if k > 1 {
                let branch = Segment {
                    tilt: tilt + p.branch.to_radians(),
                    heading: h + side * TAU / 4.0,
                    len: p.branch_len * len,
                    w: w * p.taper,
                    tip: true,
                };
                tree.lay(lay, a, branch)?;
                side = -side;
            }
            let stem = Segment {
                tilt,
                heading: h,
                len,
                w,
                tip: k == levels,
            };
            a = tree.lay(lay, a, stem)?;
            w *= p.taper;
        }
    }
    Ok(())
}

/// A tree's spec and values.
struct Tree<'t> {
    t: &'t PlanterTree,
    p: &'t PlanterValues,
}

/// A segment: its tilt from upright and its heading round from local x (radians), its length, its section, and
/// whether it is a tip (foliage on its end).
#[derive(Clone, Copy)]
struct Segment {
    tilt: f64,
    heading: f64,
    len: f64,
    w: f64,
    tip: bool,
}

impl Tree<'_> {
    /// Lays segment `g` from local `a` (`Fitout.tree`'s `piece`), with its foliage cube when it is a tip; returns its
    /// end.
    fn lay(&self, lay: &mut Layer<'_>, a: Vec3, g: Segment) -> Result<Vec3> {
        let (st, ct) = g.tilt.sin_cos();
        let (sh, ch) = g.heading.sin_cos();
        let d = Vec3::new(st * ch, st * sh, ct);
        let b = a + d * g.len;
        let foot = a.z - d.z * g.w * HALF;
        let flags = if foot >= self.p.collide_below { DECOR } else { SOLID };
        lay.solid(
            Shape::Box,
            (a + b) * HALF,
            along(d),
            [g.len + g.w, g.w, g.w],
            &self.t.bark,
            flags,
        )?;
        if g.tip {
            let f = Vec3::new(self.p.foliage, self.p.foliage, self.p.foliage) * HALF;
            lay.add(b - f, b + f, &self.t.foliage, DECOR)?;
        }
        Ok(b)
    }
}

/// Square axes with `u` along the unit `d` and `v` level (`Kit.segment`'s, whose up is world up), `w = u x v`; for an
/// upright `d`, `v` is local y.
pub(super) fn along(d: Vec3) -> [Vec3; 3] {
    let v = Vec3::Z.cross(d).normalise().unwrap_or(Vec3::Y);
    [d, v, d.cross(v)]
}
