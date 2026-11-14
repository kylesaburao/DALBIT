//! The four drawn kinds' offline tests: every placement of a pine, a maple, a low maple and a bamboo clump makes
//! exactly the parts its `plantKinds` row counts, stays inside its drawn crowns (grown by `planting`'s margin) across
//! the ground and between its foot and its height, collides only in its trunk or culms, and a clump's culms stand where
//! the page's seeded draws put them. Every body of every placement, of every kind, stands on its foot.
//!
//! Run: `cargo test -p seoul-facades hall::plants` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};

use geom::frame::RowAngles;
use geom::gjk::distance;
use geom::solid::{Ball, Block, Cylinder, Wedge};
use geom::{Frame, Mat3, Solid, Vec3};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;

use super::bamboo::{CROWN_RADIUS, CULMS, DRAW_SPAN, draws};
use super::maple::CLUMPS;
use super::pine::PADS;
use crate::game::hall::detail::HallDetailValues;
use crate::game::hall::keys::PlantKind as HallPlantKind;
use crate::game::hall::planting::placement;
use crate::game::hall::table::{HallTable, Plant, table};
use crate::game::hall::tests::{gust_place, kit, seat_t};
use crate::game::hall::{DOWN, HallInputs, NO_SUB, Source, hall_of, parts_and_lights};
use crate::game::junction::{ELEMENT_KIND, ELEMENT_T, Switch, frame};
use crate::game::park::solids::Local;
use crate::game::planting::plants::PlantKind;
use crate::game::planting::shapes::margin;
use crate::lower::{Coplanar, PartRow};
use crate::names::{Builder, ElementId, Helper};
use crate::study::gust::sites::junction as sites;
use crate::study::{PieceTag, Tower};

/// The four kinds these modules build.
const KINDS: [HallPlantKind; 4] = [
    HallPlantKind::Pine,
    HallPlantKind::Maple,
    HallPlantKind::LowMaple,
    HallPlantKind::Bamboo,
];

/// The page's culm feet across the ground (x, z) for the first and the last bamboo placement, from its own script
/// (html lines 410 and 415 at a5971150b) run under node over `HALL.plants`: the placement's row and its three feet.
const DRAWN_FEET: [(usize, [[f64; 2]; 3]); 2] = [
    (
        0,
        [
            [-141.690_125_984_397_53, -147.892_116_164_721_56],
            [-140.793_220_000_785_6, -147.859_744_498_066_62],
            [-142.144_781_179_425_1, -148.030_619_463_630_02],
        ],
    ),
    (
        229,
        [
            [-19.732_118_116_775_155, -146.483_962_030_161_93],
            [-21.067_092_130_416_633, -146.504_018_609_051_4],
            [-19.344_068_157_383_8, -146.825_306_134_124_1],
        ],
    ),
];

/// How near a culm's foot stands to the page's: the page draws in the same doubles, so only round-off apart.
const SAME: f64 = 1e-9;

fn t() -> &'static HallTable {
    table().unwrap()
}

fn coplanar() -> Coplanar {
    let repo = std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

fn tol() -> f64 {
    coplanar().tol
}

fn tag() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: sites::JUNCTION,
        call: 0,
    }
}

/// Each placement of the four kinds, with its row.
fn placements() -> impl Iterator<Item = (usize, &'static Plant)> {
    t().plants.iter().enumerate().filter(|(_, p)| KINDS.contains(&p.kind))
}

/// How far across the ground from its foot a placement's drawing reaches: its farthest drawn crown, grown by its
/// kind's margin.
fn reach(plant: &Plant) -> f64 {
    let r = plant.r;
    match plant.kind {
        HallPlantKind::Pine => PADS
            .iter()
            .map(|p| p.off[0].hypot(p.off[1]) + (1.0 + margin(PlantKind::Pine)) * p.radius * r)
            .fold(0.0, f64::max),
        HallPlantKind::Maple | HallPlantKind::LowMaple => CLUMPS
            .iter()
            .map(|c| c.off[0].hypot(c.off[1]) * r + (1.0 + margin(PlantKind::Maple)) * c.radius * r)
            .fold(0.0, f64::max),
        _ => (DRAW_SPAN / 2.0).hypot(DRAW_SPAN / 2.0) + (1.0 + margin(PlantKind::Bamboo)) * CROWN_RADIUS,
    }
}

/// A part's farthest reach across the ground from `foot`, and its lowest and highest points.
fn extent(part: &Local, foot: Vec3) -> (f64, f64, f64) {
    let across = |p: Vec3| (p.x - foot.x).hypot(p.z - foot.z);
    let half = part.size.map(|s| s / 2.0);
    match part.shape {
        Shape::Cyl | Shape::Ring => {
            let (u, radius) = (part.axes[0], half[1]);
            let ends = [part.centre + u * half[0], part.centre - u * half[0]];
            let side = radius * (1.0 - u.y * u.y).max(0.0).sqrt();
            let far = ends.iter().map(|e| across(*e) + radius).fold(0.0, f64::max);
            let low = ends.iter().map(|e| e.y - side).fold(f64::INFINITY, f64::min);
            let high = ends.iter().map(|e| e.y + side).fold(f64::NEG_INFINITY, f64::max);
            (far, low, high)
        }
        Shape::Ball => (
            across(part.centre) + half[0],
            part.centre.y - half[0],
            part.centre.y + half[0],
        ),
        _ => {
            let mut corners = Vec::new();
            for a in [-1.0, 1.0] {
                for b in [-1.0, 1.0] {
                    for c in [-1.0, 1.0] {
                        corners.push(
                            part.centre
                                + part.axes[0] * (a * half[0])
                                + part.axes[1] * (b * half[1])
                                + part.axes[2] * (c * half[2]),
                        );
                    }
                }
            }
            let far = corners.iter().map(|p| across(*p)).fold(0.0, f64::max);
            let low = corners.iter().map(|p| p.y).fold(f64::INFINITY, f64::min);
            let high = corners.iter().map(|p| p.y).fold(f64::NEG_INFINITY, f64::max);
            (far, low, high)
        }
    }
}

/// Catches a kind that builds more or fewer parts than the accepted table counts: every placement of the four kinds
/// makes exactly its row's `parts`.
#[test]
fn every_placement_makes_its_rows_parts() {
    let (t, coplanar) = (t(), coplanar());
    let mut seen = 0;
    for (row, plant) in placements() {
        let made = placement(t, row, plant, tag(), coplanar).unwrap();
        assert_eq!(
            made.len(),
            t.plant_kind(plant.kind).unwrap().parts,
            "{} at row {row}",
            plant.kind
        );
        seen += 1;
    }
    assert!(seen > 0);
}

/// Catches a part flung off its plant or through the ground or the height rule: every part stays inside its drawn
/// crowns grown by its kind's margin across the ground, and between the foot and the placement's height.
#[test]
fn every_part_stays_inside_its_drawing_and_height() {
    let (t, tol) = (t(), tol());
    for (row, plant) in placements() {
        let [x, y, z] = plant.at;
        let foot = Vec3::new(x, y, z);
        let bound = reach(plant);
        for p in placement(t, row, plant, tag(), coplanar()).unwrap() {
            let (far, low, high) = extent(&p.local, foot);
            assert!(
                far <= bound + tol,
                "{} at row {row}: {far} across, {bound} drawn",
                plant.kind
            );
            assert!(low >= y - tol, "{} at row {row}: {low} under its foot {y}", plant.kind);
            assert!(
                high <= y + plant.h + tol,
                "{} at row {row}: {high} over {}",
                plant.kind,
                y + plant.h
            );
        }
    }
}

/// Catches a canopy players walk into: only the trunks and culms collide, three a pine, one a maple, one a culm.
#[test]
fn only_trunks_and_culms_collide() {
    let (t, coplanar) = (t(), coplanar());
    for (row, plant) in placements() {
        let want = match plant.kind {
            HallPlantKind::Pine => 3,
            HallPlantKind::Bamboo => CULMS,
            _ => 1,
        };
        let made = placement(t, row, plant, tag(), coplanar).unwrap();
        assert_eq!(
            made.iter().filter(|p| p.collide).count(),
            want,
            "{} at row {row}",
            plant.kind
        );
    }
}

/// Catches draws out of the page's order: the first and last bamboo clumps' culms stand on the feet the page's own
/// script draws, and the generator before the first clump is the page's seed.
#[test]
fn a_clumps_culms_stand_where_the_page_draws_them() {
    let (t, coplanar) = (t(), coplanar());
    for (row, feet) in DRAWN_FEET {
        let plant = &t.plants[row];
        assert_eq!(plant.kind, HallPlantKind::Bamboo);
        let made = placement(t, row, plant, tag(), coplanar).unwrap();
        let culms: Vec<&Local> = made.iter().filter(|p| p.collide).map(|p| &p.local).collect();
        assert_eq!(culms.len(), feet.len());
        for (culm, [fx, fz]) in culms.iter().zip(feet) {
            assert!(
                (culm.centre.x - fx).abs() < SAME && (culm.centre.z - fz).abs() < SAME,
                "row {row}"
            );
        }
    }
    assert_eq!(draws(t, 0), crate::study::rng::Lcg(super::bamboo::SEED));
}

/// A part as its exact solid: a Ball round, a Cylinder its Roblox cylinder, a box or a wedge its own.
fn solid(part: &Local) -> Solid {
    let [u, v, w] = part.axes;
    let frame = Frame {
        position: part.centre,
        rotation: Mat3::from_columns(u, v, w),
    };
    exact(part.shape, frame, part.size)
}

/// A placed row as its exact solid, as [`solid`] reads a part.
fn row_solid(row: &PartRow) -> Solid {
    let [yaw, pitch, roll] = row.angles;
    let frame = Frame::from_row(row.centre, RowAngles { yaw, pitch, roll });
    exact(row.shape, frame, [row.size.x, row.size.y, row.size.z])
}

/// The exact solid of `shape` in `frame`, `size` (a Cylinder along the frame's first axis).
fn exact(shape: Shape, frame: Frame, size: [f64; 3]) -> Solid {
    let [x, y, z] = size;
    match shape {
        Shape::Ball => Solid::Ball(Ball::new(frame.position, x / 2.0).unwrap()),
        Shape::Cyl | Shape::Ring => Solid::Cylinder(Cylinder::new(frame, x, y.min(z) / 2.0).unwrap()),
        Shape::Box => Solid::Block(Block::new(frame, Vec3::new(x, y, z)).unwrap()),
        Shape::Wedge => Solid::Wedge(Wedge::new(frame, Vec3::new(x, y, z)).unwrap()),
    }
}

/// The bodies `parts` make: each a set of parts, indices into `parts`, joined by parts that touch or overlap within
/// `tol`.
fn bodies(parts: &[Solid], tol: f64) -> Vec<Vec<usize>> {
    let mut body: Vec<usize> = (0..parts.len()).collect();
    for a in 0..parts.len() {
        for b in a + 1..parts.len() {
            if distance(&parts[a], &parts[b]).unwrap() <= tol {
                let (from, to) = (body[b], body[a]);
                for k in &mut body {
                    if *k == from {
                        *k = to;
                    }
                }
            }
        }
    }
    let mut out: Vec<Vec<usize>> = Vec::new();
    for (part, &k) in body.iter().enumerate() {
        match out.iter_mut().find(|b| body[b[0]] == k) {
            Some(b) => b.push(part),
            None => out.push(vec![part]),
        }
    }
    out
}

/// The bodies of `parts` (as [`bodies`] finds them, within `tol`) as their part counts and lowest points over the foot
/// level `foot` along `up`, when one stands more than `tol` over it; `None` when every body reaches it.
fn off_foot(parts: &[Solid], foot: f64, up: Vec3, tol: f64) -> Option<Vec<(usize, f64)>> {
    let found = bodies(parts, tol);
    let low = |b: &Vec<usize>| {
        b.iter()
            .map(|&k| parts[k].support(-up).dot(up))
            .fold(f64::INFINITY, f64::min)
    };
    found
        .iter()
        .any(|b| low(b) > foot + tol)
        .then(|| found.iter().map(|b| (b.len(), low(b) - foot)).collect())
}

/// Catches a floating crown or pad: in every placement of every kind, each body its parts make (parts touching or
/// overlapping within the coplanar tolerance) reaches down to the foot's level. A plant is one body or, where it keeps
/// a shrub beside it (a zelkova's understorey), one body per thing standing on the ground.
#[test]
fn every_body_of_a_placement_stands_on_its_foot() {
    let (t, coplanar) = (t(), coplanar());
    let mut kinds = BTreeSet::new();
    let mut apart = Vec::new();
    for (row, plant) in t.plants.iter().enumerate() {
        let parts: Vec<Solid> = placement(t, row, plant, tag(), coplanar)
            .unwrap()
            .iter()
            .map(|p| solid(&p.local))
            .collect();
        if parts.is_empty() {
            continue;
        }
        kinds.insert(plant.kind);
        if let Some(lows) = off_foot(&parts, plant.at[1], Vec3::Y, coplanar.tol) {
            apart.push(format!(
                "{} at row {row}: bodies (parts, lowest over the foot) {lows:?}",
                plant.kind
            ));
        }
    }
    assert!(!kinds.is_empty());
    assert_eq!(apart, Vec::<String>::new(), "the placements with a body off their foot");
}

/// Catches a body the hall's placing parts: in the hall's placed rows (`hall` with its switch on, past the warm prism,
/// against none of a tower's earlier rows), every body of every placement of every kind reaches its foot's level, as
/// [`every_body_of_a_placement_stands_on_its_foot`] has it for the parts as made. A face's step that leaves the part it
/// carries behind (an azalea's middle disc stepping its top back from its cap, where its box as the checks read it
/// meets a hedge shrub's disc top in one plane) floats that part here while the parts as made pass. The rows map to
/// the parts by place: each element's rows begin with its parts, in their order (`parts_and_lights`).
#[test]
fn every_body_of_a_placed_placement_stands_on_its_foot() {
    let (t, coplanar, place) = (t(), coplanar(), gust_place());
    let kit = kit();
    let element_of = |_: &PieceTag| ElementId::new(TowerKey::Gust, ELEMENT_KIND, NO_SUB, NO_SUB, ELEMENT_T);
    let inputs = HallInputs {
        switch: Switch::On,
        t: &Tower::new(),
        place: &place,
        element_of: &element_of,
        fixed: &[],
        coplanar,
        seat_t: seat_t(),
        detail: HallDetailValues::read(&kit).unwrap().0,
        bays: Switch::Off,
    };
    let out = hall_of(TowerKey::Gust, tag(), &inputs).unwrap();
    let (parts, _) = parts_and_lights(t, &place, TowerKey::Gust, tag(), seat_t(), coplanar).unwrap();
    let mut at: BTreeMap<ElementId, usize> = BTreeMap::new();
    let mut placed: BTreeMap<usize, Vec<Solid>> = BTreeMap::new();
    for part in &parts {
        let k = at.entry(part.element).or_default();
        let row = &out.rows[&part.element][*k].part;
        *k += 1;
        assert_eq!(
            (row.shape, &row.finish),
            (part.solid.shape, &part.finish),
            "{:?}: its row",
            part.source
        );
        if let Source::Plant(r, _) = part.source {
            placed.entry(r).or_default().push(row_solid(row));
        }
    }
    let up = -frame::vector(&place, DOWN);
    let mut kinds = BTreeSet::new();
    let mut apart = Vec::new();
    for (row, solids) in &placed {
        let plant = &t.plants[*row];
        kinds.insert(plant.kind);
        let foot = frame::point(&place, plant.at).dot(up);
        if let Some(lows) = off_foot(solids, foot, up, coplanar.tol) {
            apart.push(format!(
                "{} at row {row}: placed bodies (parts, lowest over the foot) {lows:?}",
                plant.kind
            ));
        }
    }
    assert!(!kinds.is_empty());
    assert_eq!(
        apart,
        Vec::<String>::new(),
        "the placed placements with a body off their foot"
    );
}
