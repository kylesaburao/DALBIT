//! The shared planter (`game::fitout::pieces::planter`, the port of `Fitout.luau` `planter` and its `tree`), with the
//! house values read from Kit, at the house's HWA planter (`Plan.HWA_PLANTER` square less the lip's `RECESS` each side,
//! its tree `Detail.HWA_TREE_H` high from seed `Detail.HWA_TREE_SEED` plus one, as `init.luau` `hwaTree` builds it):
//! - its makeup: without a tree the kick, four walls, four lip members and the soil, all solid; with one, also a stem
//!   per level and a branch per joint on each stem and a foliage cube on every tip, the foliage and the segments whose
//!   foot is an avatar's height over the floor decor; no light; its rows' calls counting up from the source's. It
//!   fails when a part is lost or added against `planter` and `tree`, or a part's flags drift;
//! - its footprint: every part of the box inside the walls' outside grown by the lip's `RECESS` and under its top, the
//!   soil's top `PLANTER_GRASS_DROP` under it, and every part of the tree over the soil within its segments' and
//!   foliage's reach of its foot. It fails when a member overhangs the lip or the tree leaves its planter's soil;
//! - its turn: turning the frame turns every part about the origin and changes nothing else. It fails when a part is
//!   laid outside the frame's turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_planter` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use kit::Kit;
use seoul_core::finishes::FinishKey;
use seoul_facades::game::fitout::pieces::{Frame, PieceOut, PieceValues, PlanterFinish, PlanterTree, planter};
use seoul_facades::names::{Builder, Helper};
use seoul_facades::study::PieceTag;

/// `Kit.Plan.HWA_PLANTER`: the house planter's lip, square.
const HWA_PLANTER: [&str; 2] = ["Plan", "HWA_PLANTER"];
/// `Kit.Detail.HWA_TREE_H`: the house planter tree's height.
const TREE_H: [&str; 2] = ["Detail", "HWA_TREE_H"];
/// `Kit.Detail.HWA_TREE_SEED`: the house planter trees' seed, before each planter's index.
const TREE_SEED: [&str; 2] = ["Detail", "HWA_TREE_SEED"];
/// The box's parts: the kick, the walls' four members, the lip's four and the soil.
const BOX: usize = 10;
/// The finishes the planter takes (any palette keys).
const BODY: &str = "P:Walnut";
const LIP: &str = "P:BlackStone";
const SOIL: &str = "P:Concrete";
const BARK: &str = "P:Oak";
const LEAVES: &str = "P:Brass";
/// Positions agree to this.
const EPS: f64 = 1e-9;

/// The checkout's root.
fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The source tag the planter's rows take.
fn source() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call: 10,
    }
}

/// The house values, the house planter's walls' side and its first tree.
fn house() -> (PieceValues, f64, PlanterTree) {
    let kit = Kit::load(&repo()).unwrap();
    let (v, _) = PieceValues::read(&kit).unwrap();
    let side = kit.number(&HWA_PLANTER).unwrap() - 2.0 * v.recess;
    let tree = PlanterTree {
        height: kit.number(&TREE_H).unwrap(),
        seed: kit.number(&TREE_SEED).unwrap() as u32 + 1,
        bark: FinishKey::parse(BARK).unwrap(),
        foliage: FinishKey::parse(LEAVES).unwrap(),
    };
    (v, side, tree)
}

/// The planter `side` square in `frame`, with `tree`.
fn made(frame: &Frame, side: f64, tree: Option<&PlanterTree>, v: &PieceValues) -> PieceOut {
    let finish = PlanterFinish {
        body: FinishKey::parse(BODY).unwrap(),
        lip: FinishKey::parse(LIP).unwrap(),
        soil: FinishKey::parse(SOIL).unwrap(),
    };
    planter(frame, side, side, tree, &finish, v, source()).unwrap()
}

/// The frame at the plan's origin, unturned.
fn still() -> Frame {
    Frame {
        origin: Vec3::new(0.0, 0.0, 0.0),
        yaw: 0.0,
    }
}

#[test]
fn a_planter_without_a_tree_is_its_box_inside_its_lip() {
    let (v, side, _) = house();
    let p = &v.planter;
    let out = made(&still(), side, None, &v);
    assert_eq!(out.rows.len(), BOX);
    assert!(out.lights.is_empty());
    let reach = side / 2.0 + v.recess;
    for (k, r) in out.rows.iter().enumerate() {
        assert!(r.flags.collide && r.flags.shadow && !r.flags.seat, "row {k} solid");
        assert_eq!(r.part.tag.call, source().call + u32::try_from(k).unwrap());
        let (c, h) = (r.part.centre, r.part.size * 0.5);
        assert!(c.x.abs() + h.x <= reach + EPS, "row {k} in its length");
        assert!(c.y.abs() + h.y <= reach + EPS, "row {k} in its depth");
        assert!(
            c.z - h.z >= -EPS && c.z + h.z <= p.height + EPS,
            "row {k} in its height"
        );
    }
    let soil = &out.rows[BOX - 1].part;
    assert!((soil.centre.z + soil.size.z / 2.0 - (p.height - p.soil_drop)).abs() < EPS);
}

#[test]
fn a_planter_with_a_tree_has_its_stems_branches_and_foliage_over_its_soil() {
    let (v, side, tree) = house();
    let p = &v.planter;
    let out = made(&still(), side, Some(&tree), &v);
    let (stems, levels) = (p.stems as usize, p.levels as usize);
    // Per stem: a segment per level, a branch per joint, a foliage cube per tip (the branches' and the last level's).
    let foliage = stems * levels;
    let segments = stems * levels + stems * (levels - 1);
    assert_eq!(out.rows.len(), BOX + segments + foliage);
    assert!(out.lights.is_empty());
    let grown = &out.rows[BOX..];
    let leaves: Vec<_> = grown.iter().filter(|r| r.part.finish == tree.foliage).collect();
    assert_eq!(leaves.len(), foliage);
    for r in &leaves {
        assert!(!r.flags.collide && r.flags.shadow, "foliage is decor");
        assert!((r.part.size - Vec3::new(p.foliage, p.foliage, p.foliage)).length() < EPS);
    }
    let soil = p.height - p.soil_drop;
    // The farthest a part reaches from the tree's foot: its stems' and longest branch's lengths at the steepest lean,
    // half a section past each end and a foliage cube's half diagonal.
    let steepest = (p.lean + p.kink + p.branch).to_radians().cos();
    let reach = tree.height / steepest * (1.0 + p.branch_len) + p.trunk + p.foliage * 3f64.sqrt() / 2.0;
    let foot = Vec3::new(0.0, 0.0, soil);
    for (k, r) in grown.iter().enumerate() {
        let (c, half) = (r.part.centre, r.part.size.length() / 2.0);
        assert!(
            (c - foot).length() + half <= reach + EPS,
            "tree row {k} within its reach"
        );
        assert!(c.z + half >= soil, "tree row {k} over the soil");
        if r.part.finish == tree.bark {
            let low = c.z - half;
            if low < p.collide_below {
                continue;
            }
            assert!(!r.flags.collide, "tree row {k}: a segment above an avatar is decor");
        }
    }
    assert!(grown[0].flags.collide, "the first stem's foot collides");
}

#[test]
fn turning_a_planter_turns_its_parts_about_the_origin() {
    let (v, side, tree) = house();
    let origin = Vec3::new(40.0, -12.0, 3.0);
    let still = made(&Frame { origin, yaw: 0.0 }, side, Some(&tree), &v);
    let turned = made(&Frame { origin, yaw: 90.0 }, side, Some(&tree), &v);
    assert_eq!(still.rows.len(), turned.rows.len());
    for (a, b) in still.rows.iter().zip(&turned.rows) {
        let d = a.part.centre - origin;
        let quarter = origin + Vec3::new(-d.y, d.x, d.z);
        assert!(
            (b.part.centre - quarter).length() < EPS,
            "{:?} to {:?}",
            a.part.centre,
            b.part.centre
        );
        assert!((a.part.size - b.part.size).length() < EPS);
        assert_eq!(a.flags, b.flags);
        assert_eq!(a.part.shape, b.part.shape);
        assert_eq!(a.part.finish, b.part.finish);
        assert_eq!(a.part.tag, b.part.tag);
    }
}
