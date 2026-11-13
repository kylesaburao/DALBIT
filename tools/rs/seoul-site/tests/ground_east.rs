//! Package S10's ground east (`primaries::frame::east`, `fills::lawn::ground`) on the real repo's [`SiteView`] (S3's
//! shared test view) on the Stage B footprints (S7's `facades::footprint_of`: b6's hull and `gradeParts` with the hall,
//! cut outside the drum's line), with no Site build: the run east follows NEEDLE's footprint by `g_plate_east`'s rule;
//! the Site's own ground and DistrictPlan's run east tile it, meeting with no gap; the plate clears every grade part,
//! column and opening by `JOINT`, stands inside the grounds from the plate's underside to its top, and closes every
//! point of its own ground outside them from below (`site.cut_closed_below`'s rule: within a joint and a half of a
//! base); NEEDLE's fin feet stand on it. On the Stage A footprints the district's run east is the whole run, so the
//! Site lays none.
//!
//! `cargo test -p seoul-site --test ground_east -- --nocapture` prints the run and the slabs' count.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/site_view.rs"]
mod site_view;

use geom::Vec2;
use kit::Kit;
use poly::Box2;
use poly::convex::plan_distance;
use poly::locate::in_poly;
use poly::spans::frange;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::{ElementId, Frames};
use seoul_site::consts::base::D_WALK;
use seoul_site::consts::base::kit_reads::{BRASS_LINE_PATH, COPLANAR_SET_PATH};
use seoul_site::consts::checks::{BOUNDS_EPS, COVER_STEP, CUT_TOL_JOINTS};
use seoul_site::facts::{Footprint, PlanRect};
use seoul_site::fills::lawn::ground::{F_GROUND, ground, keep_off};
use seoul_site::fills::out::Out;
use seoul_site::fills::plaza::slab::{Rules, Slab};
use seoul_site::fills::walk;
use seoul_site::inputs::towers_facts;
use seoul_site::names::rows::family;
use seoul_site::names::{ids, kinds};
use seoul_site::primaries::footprint::facades::footprint_of;
use seoul_site::primaries::frame::east::own_ground;
use seoul_site::primaries::view::SiteView;
use site_view::{repo, site_view, view_inputs_on};

/// A point of the plate's own outline on its far side from a foot: this much past the foot's own outline, in joints
/// (inside the joint the plate keeps, within the closure's tolerance).
const FOOT_PROBE_JOINTS: f64 = 1.25;
/// Slack on a float comparison of derived plan values.
const EPS: f64 = 1e-9;

/// The Stage B footprints (S7's `facades::footprint_of`), in `TOWER_NAMES` order.
fn facts_footprints() -> Vec<Footprint> {
    let facts = towers_facts::from_repo(&repo()).unwrap();
    let ctx = Frames::load(&repo()).unwrap();
    TowerKey::ALL
        .into_iter()
        .map(|t| footprint_of(facts.tower(t).unwrap(), &ctx).unwrap())
        .collect()
}

fn view() -> SiteView {
    SiteView::assemble(view_inputs_on(&repo(), facts_footprints())).unwrap()
}

fn rules_of(s: &SiteView) -> Rules {
    let kit = Kit::load(&repo()).unwrap();
    Rules::new(
        &s.facts.district,
        kit.number(&COPLANAR_SET_PATH).unwrap(),
        kit.number(&BRASS_LINE_PATH).unwrap(),
    )
}

fn box_of(s: &Slab) -> Box2 {
    let r = &s.rect;
    Box2::new(
        r.centre.x - r.hu,
        r.centre.y - r.hv,
        r.centre.x + r.hu,
        r.centre.y + r.hv,
    )
}

fn holds(r: &PlanRect, p: Vec2, tol: f64) -> bool {
    r[0] - tol <= p.x && p.x <= r[2] + tol && r[1] - tol <= p.y && p.y <= r[3] + tol
}

fn area(r: &PlanRect) -> f64 {
    (r[2] - r[0]) * (r[3] - r[1])
}

/// Whether `p` is within `tol` of a slab of `slabs`.
fn on_ground(slabs: &[Slab], p: Vec2, tol: f64) -> bool {
    slabs.iter().any(|s| {
        let b = box_of(s);
        holds(&[b.x0, b.y0, b.x1, b.y1], p, tol)
    })
}

#[test]
fn the_run_follows_needles_footprint_and_the_site_tiles_what_the_district_leaves() {
    let s = view();
    let d = &s.facts.district;
    let e = s.frame().east.expect("a run east");
    let needle = facts_footprints()
        .into_iter()
        .find(|f| f.tower == TowerKey::Needle)
        .unwrap();
    let reach = d.setback + d.east_lawn;
    let max = |k: fn(&Vec2) -> f64| needle.points.iter().map(k).fold(f64::NEG_INFINITY, f64::max);
    let min = |k: fn(&Vec2) -> f64| needle.points.iter().map(k).fold(f64::INFINITY, f64::min);
    println!("run east {e:?}, district's {:?}", d.plates_east);
    assert_eq!(
        e[2],
        max(|p| p.x) + reach,
        "east to NEEDLE's east edge plus SETBACK and east_lawn"
    );
    assert_eq!(e[1], (min(|p| p.y) - reach).max(s.frame().bounds[1]));
    assert_eq!(e[3], (max(|p| p.y) + reach).min(s.frame().bounds[3]));
    let district = d.plates_east.expect("DistrictPlan's run east");
    let own = own_ground(&e, Some(&district));
    println!("own ground {own:?}");
    assert!(!own.is_empty());
    // The own ground and the district's span tile the run: disjoint, inside it, their areas summing to it.
    let inside = |r: &PlanRect| r[0] >= e[0] && r[1] >= e[1] && r[2] <= e[2] && r[3] <= e[3];
    assert!(inside(&district));
    let mut all = own.clone();
    all.push(district);
    for (i, a) in all.iter().enumerate() {
        assert!(inside(a), "{a:?} outside the run");
        for b in &all[i + 1..] {
            let w = a[2].min(b[2]) - a[0].max(b[0]);
            let h = a[3].min(b[3]) - a[1].max(b[1]);
            assert!(w <= EPS || h <= EPS, "{a:?} overlaps {b:?}");
        }
    }
    let sum: f64 = all.iter().map(area).sum();
    assert!((sum - area(&e)).abs() < area(&e) * EPS, "{sum} against {}", area(&e));
}

#[test]
fn the_plate_clears_the_cut_and_closes_its_ground_from_below() {
    let s = view();
    let d = &s.facts.district;
    let joint = d.joint;
    let slabs = ground(&s, &rules_of(&s));
    println!("ground slabs {}", slabs.len());
    assert!(!slabs.is_empty());
    let keep = keep_off(&s);
    for sl in &slabs {
        assert_eq!(
            (sl.z0, sl.z1),
            (d.road_z - d.ground_t, d.road_z),
            "the plate's underside to its top"
        );
        assert_eq!((sl.finish, sl.family, sl.base), (F_GROUND, family::LAWN, true));
        let b = box_of(sl);
        let poly = b.corners();
        for q in &poly {
            assert!(s.inside(*q, -BOUNDS_EPS), "{b:?} off the grounds");
        }
        for k in &keep {
            assert!(plan_distance(&poly, k) >= joint - EPS, "{b:?} within a joint of {k:?}");
        }
    }
    // Every point of the own ground on the cover step's grid, outside what the plate leaves open, lies over the plate
    // within a joint and a half (`site.cut_closed_below`'s rule).
    let e = s.frame().east.unwrap();
    let tol = joint * CUT_TOL_JOINTS;
    let half = COVER_STEP / 2.0;
    let mut open = Vec::new();
    for r in own_ground(&e, d.plates_east.as_ref()) {
        for x in frange(r[0] + half, r[2] - half, COVER_STEP) {
            for y in frange(r[1] + half, r[3] - half, COVER_STEP) {
                let p = Vec2::new(x, y);
                if keep.iter().any(|k| in_poly(p, k)) || on_ground(&slabs, p, tol) {
                    continue;
                }
                open.push(p);
            }
        }
    }
    assert!(
        open.is_empty(),
        "{} open points, e.g. {:?}",
        open.len(),
        &open[..open.len().min(8)]
    );
    // No gap at the seam: every point of the district's span's south, east and north edges, on the cover step's grid,
    // clear of the cut by a joint and a half, lies on the plate's edge (no tolerance).
    let district = d.plates_east.unwrap();
    let [x0, y0, x1, y1] = district;
    let seam = frange(y0 + half, y1, COVER_STEP)
        .into_iter()
        .map(|y| Vec2::new(x1, y))
        .chain(
            frange(x0 + half, x1, COVER_STEP)
                .into_iter()
                .flat_map(|x| [Vec2::new(x, y0), Vec2::new(x, y1)]),
        );
    for p in seam {
        let cut = keep.iter().any(|k| plan_distance(&[p], k) <= tol);
        assert!(cut || on_ground(&slabs, p, 0.0), "the seam open at {p:?}");
    }
}

#[test]
fn needles_fin_feet_stand_on_the_ground() {
    let s = view();
    let d = &s.facts.district;
    let joint = d.joint;
    let slabs = ground(&s, &rules_of(&s));
    let keep = keep_off(&s);
    let district = d.plates_east.unwrap();
    let parts = &facts_footprints()
        .into_iter()
        .find(|f| f.tower == TowerKey::Needle)
        .unwrap()
        .parts;
    // The feet: the grade parts reaching past the district's run east.
    let feet: Vec<&Vec<Vec2>> = parts.iter().filter(|p| p.iter().any(|q| q.x > district[2])).collect();
    println!("NEEDLE's parts past x {}: {}", district[2], feet.len());
    assert!(!feet.is_empty());
    let step = FOOT_PROBE_JOINTS * joint;
    let tol = joint * CUT_TOL_JOINTS;
    for f in &feet {
        let n = f.len();
        for i in 0..n {
            let (a, b) = (f[i], f[(i + 1) % n]);
            let m = Vec2::new((a.x + b.x) / 2.0, (a.y + b.y) / 2.0);
            let t = Vec2::new(b.x - a.x, b.y - a.y);
            let len = (t.x * t.x + t.y * t.y).sqrt();
            // Counter-clockwise: the outward normal is the edge turned clockwise.
            let p = Vec2::new(m.x + t.y / len * step, m.y - t.x / len * step);
            if keep.iter().any(|k| in_poly(p, k)) || p.x <= district[2] {
                continue;
            }
            assert!(on_ground(&slabs, p, tol), "no ground beside {f:?} at {p:?}");
        }
    }
}

#[test]
fn on_the_stage_a_footprints_the_district_lays_the_whole_run() {
    let s = site_view(&repo());
    let e = s.frame().east.unwrap();
    assert!(own_ground(&e, s.facts.district.plates_east.as_ref()).is_empty());
    assert!(ground(&s, &rules_of(&s)).is_empty());
}

#[test]
fn the_lawn_covers_the_own_ground_outside_the_hull() {
    use seoul_site::fills::lawn::strips;
    let s = view();
    let d = &s.facts.district;
    let rules = rules_of(&s);
    let turf = strips::lawn(&s, &rules).unwrap();
    let e = s.frame().east.unwrap();
    for t in turf.iter().filter(|t| holds(&e, t.rect.centre, 0.0)) {
        for q in box_of(t).corners() {
            assert!(s.inside(q, -BOUNDS_EPS), "turf {:?} off the grounds", box_of(t));
        }
    }
    // The walks round each tower (they lie over the turf's stepped ends beside a tower's slanted sides).
    let mut walks = Vec::new();
    for (fi, t) in s.towers.iter().enumerate() {
        let id = ElementId::of(ids::SECTION, kinds::WALK, t.key()).unwrap();
        let mut o = Out::new(id);
        walk::walks(&mut o, &s, &rules.paving, fi, D_WALK).unwrap();
        walks.extend(o.tops().map(|t| t.rect));
    }
    let tol = d.joint * CUT_TOL_JOINTS;
    let on_walk = |p: Vec2| {
        walks.iter().any(|[cx, cy, hu, hv, yaw]| {
            let (sn, cs) = yaw.to_radians().sin_cos();
            let (dx, dy) = (p.x - cx, p.y - cy);
            (dx * cs + dy * sn).abs() <= hu + tol && (-dx * sn + dy * cs).abs() <= hv + tol
        })
    };
    // Every point of the own ground on the cover step's grid is under turf or a walk within a joint and a half, or
    // inside a tower's hull (the grade parts and the tower's apron between them).
    let half = COVER_STEP / 2.0;
    let mut bare = Vec::new();
    for r in own_ground(&e, d.plates_east.as_ref()) {
        for x in frange(r[0] + half, r[2] - half, COVER_STEP) {
            for y in frange(r[1] + half, r[3] - half, COVER_STEP) {
                let p = Vec2::new(x, y);
                if !on_ground(&turf, p, tol) && !on_walk(p) && !s.foundations.iter().any(|f| in_poly(p, f)) {
                    bare.push(p);
                }
            }
        }
    }
    assert!(
        bare.is_empty(),
        "{} points bare, e.g. {:?}",
        bare.len(),
        &bare[..bare.len().min(8)]
    );
}
