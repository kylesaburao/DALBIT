//! The primaries (package S3) on the real repo (`support/site_view.rs`): the ground's run east equals DistrictPlan's
//! east plates (`g_plate_east`, the page's 2 places); each head's box, eaves and door equal the page's Service rows
//! (the walls with the opening span the box, the roof spans the box grown by the eaves, the threshold stands on the
//! door's face and gap); the north promenade keeps exactly SETBACK off the north tower when it moved; the plate's cuts
//! are PlateCuts then Below's openings outside them; and each primary reserves its keep-outs. Prints the frame
//! (`cargo test -p seoul-site --test primaries -- --nocapture`).
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/site_view.rs"]
mod site_view;

use geom::{Milli, Vec2};
use poly::convex::overlap;
use poly::locate::dist_poly_poly;
use seoul_core::pyround;
use seoul_site::consts::base::{D_PAVILION_H, D_ROOF, D_SIGN_T, D_WALL};
use seoul_site::facts::PlanRect;
use seoul_site::inputs::district::plates::{east_edge, plates};
use seoul_site::inputs::read::repo_tree;
use seoul_site::names::ids::{self, PAGE_DISTRICT};
use seoul_site::names::rows::{family, house_source, role};
use seoul_site::oracle::{OracleKey, OracleRow, PageOracle};
use seoul_site::primaries::frame::doors::{along_y, door_gap, face_range, face_side};
use seoul_site::primaries::frame::east::plate_east;
use seoul_site::primaries::view::{SiteView, grow_rect, owner_band, rect_poly};
use seoul_site::primaries::{columns, drum, frame, head, opening, plate};

/// DistrictPlan's places.
const DISTRICT_DIGITS: i32 = 2;
/// The Site page's places (`seoul_plan.DIGITS`).
const PAGE_DIGITS: i32 = 3;
/// How far a keep-out's box may stand off its owner's outline grown by its clearance (float error only).
const BOX_EPS: f64 = 1e-9;
/// The north promenade path's name (`seoul_landscape.py:703`).
const PROMENADE: &str = "promenade";

fn round(r: &PlanRect, digits: i32) -> PlanRect {
    r.map(|v| pyround(v, digits))
}

/// A row's plan rect and z range.
fn plan(r: &OracleRow) -> (PlanRect, f64, f64) {
    let c = r.centre.map(Milli::to_f64);
    let s = r.size.map(Milli::to_f64);
    (
        [
            c[0] - s[0] / 2.0,
            c[1] - s[1] / 2.0,
            c[0] + s[0] / 2.0,
            c[1] + s[1] / 2.0,
        ],
        c[2] - s[2] / 2.0,
        c[2] + s[2] / 2.0,
    )
}

fn span(rs: impl Iterator<Item = PlanRect>) -> PlanRect {
    rs.fold(
        [f64::INFINITY, f64::INFINITY, f64::NEG_INFINITY, f64::NEG_INFINITY],
        |s, r| [s[0].min(r[0]), s[1].min(r[1]), s[2].max(r[2]), s[3].max(r[3])],
    )
}

/// The page's lattice step.
fn page_step() -> f64 {
    10f64.powi(-PAGE_DIGITS)
}

/// Within a step and a half of the page's lattice: a page margin is a difference of two rounded values (a step), set
/// against our unrounded one (half a step).
fn near(a: f64, b: f64) -> bool {
    (a - b).abs() <= 1.5 * page_step()
}

fn view() -> SiteView {
    site_view::site_view(&site_view::repo())
}

#[test]
fn the_frame_prints_and_the_run_east_is_the_plates() {
    let repo = site_view::repo();
    let v = view();
    let f = v.frame();
    println!(
        "frame: bounds {:?}, east {:?}, reach {}, walk_w {}",
        f.bounds, f.east, f.reach, f.walk_w
    );
    println!(
        "frame: north walk {} link x {} run {:?}",
        f.north_walk, f.north_link_x, f.north_run
    );
    println!("frame: roads {:?}", f.roads);
    println!(
        "frame: boulevard {:?}, forecourt {:?}, slot {:?}",
        f.boulevard, f.forecourt, f.slot
    );
    println!("frame: exit lands {:?}", f.exit_lands);
    println!("frame: heads {:?}", f.heads);
    println!(
        "view: shafts {:?}, doors {:?}, sides {:?}, east_x {}",
        v.shafts, v.doors, v.sides, v.east_x
    );
    let tree = repo_tree(&repo, PAGE_DISTRICT).unwrap();
    let all = plates(&tree.table).unwrap();
    let edge = east_edge(&all).unwrap();
    let page = span(all.iter().copied().filter(|p| p[0] >= edge));
    let ours = plate_east(&v.facts.district, &v.facts.footprints).unwrap();
    assert_eq!(
        round(&ours, DISTRICT_DIGITS),
        page,
        "g_plate_east against GROUND.plates' east rows"
    );
    let e = f.east.unwrap();
    assert_eq!(e[0], ours[0]);
    assert!(e[1] >= ours[1] && e[3] <= ours[3] && e[1] >= f.bounds[1] && e[3] <= f.bounds[3]);
}

#[test]
fn the_heads_are_the_service_rows() {
    let v = view();
    let o = PageOracle::load(&site_view::repo()).unwrap();
    assert_eq!(v.heads.len(), ids::HEADS.len(), "every head built");
    let road_z = v.facts.district.road_z;
    for h in &v.heads {
        let name = h.opening_name.name;
        let k = OracleKey {
            source_id: house_source(role::SERVICE_HEAD),
            component: role::SERVICE_HEAD.to_owned(),
            placement: name.to_owned(),
            family: family::SERVICE.to_owned(),
        };
        let rows: Vec<_> = o.rows(&k).iter().map(plan).collect();
        let find = |z0: f64, z1: f64| {
            rows.iter()
                .filter(move |(_, a, b)| near(*a, z0) && near(*b, z1))
                .map(|(r, _, _)| *r)
        };
        // The page's head: its walls span its box, its ceiling light spans its opening (within the box), its roof
        // spans the box grown by the eaves, its threshold stands on the door's gap.
        let page_box = span(find(road_z, D_PAVILION_H));
        let page_opening = find(D_PAVILION_H - D_SIGN_T, D_PAVILION_H).next().unwrap();
        let page_roof = find(D_PAVILION_H, D_PAVILION_H + D_ROOF).next().unwrap();
        let ours_opening = [
            h.opening[0].max(h.rect[0]),
            h.opening[1].max(h.rect[1]),
            h.opening[2].min(h.rect[2]),
            h.opening[3].min(h.rect[3]),
        ];
        let margin = |b: &PlanRect, i: &PlanRect| [i[0] - b[0], i[1] - b[1], b[2] - i[2], b[3] - i[3]];
        let walls = margin(&h.rect, &ours_opening);
        // A side's wall is the page's, or the page has none there because another owner takes it whole (its build
        // cuts each wall clear of the owners).
        let page_walls = margin(&page_box, &page_opening);
        let [x0, y0, x1, y1] = h.rect;
        let [ox0, oy0, ox1, oy1] = h.opening;
        let strips = [
            [x0, y0, ox0, y1],
            [x0, y0, x1, oy0],
            [ox1, y0, x1, y1],
            [x0, oy1, x1, y1],
        ];
        for k in 0..4 {
            let taken = v.owners().iter().any(|o| overlap(&rect_poly(&strips[k]), &o.poly, 0.0));
            assert!(
                near(page_walls[k], walls[k]) || (page_walls[k] <= 0.0 && taken),
                "{name}: side {k}: page wall {}, ours {}",
                page_walls[k],
                walls[k]
            );
        }
        let eaves = margin(&page_roof, &page_box);
        let want: Vec<f64> = (0..4u8)
            .map(|k| if h.eaves.contains(&k) { D_WALL } else { 0.0 })
            .collect();
        assert!(
            eaves.iter().zip(&want).all(|(a, b)| near(*a, *b)),
            "{name}: page eaves {eaves:?}, ours {:?}",
            h.eaves
        );
        assert!(h.door_placed && h.walls.contains(&face_side(h.door)), "{name}: door");
        let [g0, g1] = door_gap(&h.opening, h.door, h.span);
        let [lo, _] = face_range(&h.opening, h.door);
        let [plo, _] = face_range(&page_opening, h.door);
        let sill = find(road_z, 0.0).any(|r| {
            let along = if along_y(h.door) { [r[1], r[3]] } else { [r[0], r[2]] };
            near(along[0] - plo, g0 - lo) && near(along[1] - plo, g1 - lo)
        });
        assert!(
            sill,
            "{name}: no threshold on {:?} {g0}..{g1} (from the opening's side)",
            h.door
        );
        let moved = [0, 1, 2, 3].map(|k| page_opening[k] - ours_opening[k]);
        println!(
            "head {name}: box {:?} walls {:?} eaves {:?} door {:?} {:?}; the page's opening less Below's {moved:?}",
            round(&h.rect, PAGE_DIGITS),
            h.walls,
            h.eaves,
            h.door,
            h.span
        );
    }
}

#[test]
fn the_north_promenade_keeps_the_setback() {
    let v = view();
    let f = v.frame();
    let sky = &v
        .facts
        .footprints
        .iter()
        .find(|p| p.tower == v.sides.north)
        .unwrap()
        .points;
    let line = [
        Vec2::new(f.north_run[0], f.north_walk),
        Vec2::new(f.north_run[1], f.north_walk),
    ];
    let gap = dist_poly_poly(sky, &line);
    let setback = v.facts.district.setback;
    let mirrored = 2.0 * v.root.y - (seoul_site::primaries::frame::roads::lowest_leg(&v.facts.block) + f.reach);
    println!("north: line {} (mirrored {mirrored}), gap {gap}", f.north_walk);
    // The page's promenade (a primary path along the line) runs over the run at the line's y.
    let o = PageOracle::load(&site_view::repo()).unwrap();
    let promenade = o.select(|k| k.component == role::PATH && k.placement == PROMENADE);
    let ys: Vec<f64> = promenade.iter().map(|r| r.centre[1].to_f64()).collect();
    assert!(!ys.is_empty(), "no promenade rows");
    let line = pyround(f.north_walk, PAGE_DIGITS);
    assert!(
        ys.iter().any(|y| near(*y, line)),
        "promenade rows at {ys:?}, line {line}"
    );
    let xs = promenade.iter().map(|r| plan(r).0);
    let run = span(xs);
    println!(
        "north: promenade rows span x {}..{}, run {:?}",
        run[0], run[2], f.north_run
    );
    assert!(gap >= setback, "gap {gap} under SETBACK {setback}");
    if f.north_walk > mirrored {
        // The least such float: the one below it falls short.
        let y = f.north_walk.next_down();
        let below = dist_poly_poly(sky, &[Vec2::new(f.north_run[0], y), Vec2::new(f.north_run[1], y)]);
        assert!(below < setback, "the float below the line is clear too ({below})");
    }
}

#[test]
fn the_plate_and_the_keep_outs() {
    let v = view();
    let i = &v.facts;
    let cuts = plate::cuts(
        &i.block,
        &seoul_site::inputs::openings::from_repo(&site_view::repo()).unwrap(),
    );
    assert_eq!(&cuts[..i.block.plate_cuts.len()], i.block.plate_cuts.as_slice());
    assert_eq!(i.plate, cuts);
    println!("plate: {} cuts ({} PlateCuts)", cuts.len(), i.block.plate_cuts.len());
    let d = &i.district;
    // The drum stands upright: root plus or minus its radius and JOINT in plan, the plate's band plus or minus JOINT.
    let k = drum::keep_outs(&drum::id().unwrap(), &i.archive, d).unwrap();
    assert_eq!(k.len(), 1);
    let (z0, z1) = owner_band(d);
    let r = i.archive.drum_r + d.joint;
    let root = i.archive.root;
    assert_box(
        &k[0],
        [root.x - r, root.y - r, root.x + r, root.y + r],
        (z0 - d.joint, z1 + d.joint),
    );
    let k = columns::keep_outs(&columns::id().unwrap(), &i.archive.columns, d).unwrap();
    assert!(k.len() >= i.archive.columns.len());
    for (o, got) in ids::OPENINGS.into_iter().zip(&i.openings) {
        let k = opening::keep_outs(&opening::id(o).unwrap(), got.as_ref(), d).unwrap();
        assert_eq!(k.len(), usize::from(got.is_some()), "{}", o.name);
    }
    for (h, got) in ids::HEADS.into_iter().zip(&i.heads) {
        let k = head::keep_outs(&head::id(h).unwrap(), got.as_ref(), d).unwrap();
        assert_eq!(k.len(), usize::from(got.is_some()), "{}", h.name);
        if let Some(g) = got {
            assert_box(&k[0], grow_rect(&g.rect, d.joint), (z0 - d.joint, z1 + d.joint));
        }
    }
    let k = frame::keep_outs(&frame::id().unwrap(), &v.district_boxes, d).unwrap();
    assert_eq!(k.len(), v.district_boxes.len());
    let k = plate::keep_outs(&plate::id().unwrap(), &cuts, d).unwrap();
    assert_eq!(k.len(), cuts.len());
    assert!(v.owners().iter().all(|o| o.poly.len() >= 3) && !rect_poly(&v.ramp).is_empty());
}

/// The keep-out's box is the plan rect `r` and z range `z`.
fn assert_box(k: &keepout::KeepOut, r: PlanRect, z: (f64, f64)) {
    let b = k.aabb().unwrap();
    let (lo, hi) = (b.min(), b.max());
    let got = [lo.x, lo.y, hi.x, hi.y, lo.z, hi.z];
    let want = [r[0], r[1], r[2], r[3], z.0, z.1];
    assert!(
        got.iter().zip(&want).all(|(a, b)| (a - b).abs() <= BOX_EPS),
        "{}: box {got:?}, want {want:?}",
        k.owner()
    );
}
