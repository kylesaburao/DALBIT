//! The hall detail's offline tests: `Kit.Hall.PaveT` is the table's paving; each detail class makes its count; every
//! detail part meets its host and clears every other row and every other class's part; every rod's head plate meets
//! what the rod hangs from; and the detail places against the hall's placed rows with no face stepped.
//!
//! Run: `cargo test -p seoul-facades hall::detail` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::PathBuf;

use geom::Vec3;
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;

use super::{Bounds, DetailClass, DetailPart, HallDetailValues, RANKING, built, detail_parts, details, split};
use crate::game::hall::classes::RANKING as HALL_RANKING;
use crate::game::hall::detail::joints::Grid;
use crate::game::hall::keys::ClassId;
use crate::game::hall::table::{HallTable, table};
use crate::game::hall::{Source, parts_and_lights, seats_of};
use crate::game::junction::frame as junction_frame;
use crate::game::junction::keys::ClassId as JClass;
use crate::game::junction::table as junction_table;
use crate::game::layers::{self, DetailLayer};
use crate::game::park::solids::Local;
use crate::lower::{Coplanar, PartRow, Placed, Placement};
use crate::names::{Builder, Helper, StudyTower};
use crate::study::PieceTag;
use crate::study::gust::sites::junction as sites;
use crate::study::site::SiteData;

/// The table's paving thickness and the junction's top, the roof slab's underside.
const FLOOR_T: &str = "FLOOR_T";
const JT: &str = "JT";
/// What each class makes: its count, and why a player sees it.
const COUNTS: [(DetailClass, usize); 8] = [
    // The paving's flags, underfoot across the hall's walks.
    (DetailClass::PaveJoint, 302),
    // The courses as stones a flag long, underfoot on every path.
    (DetailClass::CourseJoint, 203),
    // The kerb's stones carried into the border, at the glass on every walk round the hall.
    (DetailClass::BorderJoint, 140),
    // A stone kerb face on every bed side a walker passes, in place of a grass side.
    (DetailClass::BedEdging, 176),
    // At hand and foot on the bridges, balconies and stair.
    (DetailClass::GuardShoe, 58),
    // Under the bridges' and balconies' deck edges and the stair's landings, seen from the park and the stair.
    (DetailClass::RodFoot, 28),
    // Where each rod meets the ceiling, seen looking up from the bridges.
    (DetailClass::RodHead, 28),
    // Underfoot on every step of the stair.
    (DetailClass::Nosing, 31),
];
/// J's up axis.
const UP: usize = 1;
/// The least a level part's up axis has of plan up (a level part's up axis is plan up).
const HALF_TURN: f64 = 0.5;

fn repo() -> PathBuf {
    PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn kit() -> Kit {
    Kit::load(&repo()).unwrap()
}

fn coplanar() -> Coplanar {
    Coplanar::read(&kit()).unwrap().0
}

fn values() -> HallDetailValues {
    HallDetailValues::read(&kit()).unwrap().0
}

fn t() -> &'static HallTable {
    table().unwrap()
}

fn all() -> Vec<DetailPart> {
    details(t(), &values(), coplanar()).unwrap()
}

fn gust_place() -> Placement {
    let site = &SiteData::load().unwrap().sites[StudyTower::Gust.as_str()];
    Placement {
        tower: TowerKey::Gust,
        centre: site.c,
        yaw_deg: site.yaw,
    }
}

fn tag(call: usize) -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: sites::JUNCTION,
        call: u32::try_from(call).unwrap(),
    }
}

/// A part's eight corners.
fn corners(l: &Local) -> [Vec3; 8] {
    std::array::from_fn(|i| {
        (0..3).fold(l.centre, |p, k| {
            let side = if i >> k & 1 == 1 { 1.0 } else { -1.0 };
            p + l.axes[k] * (side * l.size[k] / 2.0)
        })
    })
}

/// How far two parts (a Cylinder as its square prism) overlap along their least separating axis: negative when apart.
fn overlap(a: &Local, b: &Local) -> f64 {
    let (ca, cb) = (corners(a), corners(b));
    let mut axes: Vec<Vec3> = a.axes.iter().chain(&b.axes).copied().collect();
    for x in a.axes {
        for y in b.axes {
            let c = x.cross(y);
            if c.length() > 1e-6 {
                axes.push(c * (1.0 / c.length()));
            }
        }
    }
    let span = |pts: &[Vec3; 8], n: Vec3| {
        pts.iter()
            .map(|p| p.dot(n))
            .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), d| (lo.min(d), hi.max(d)))
    };
    axes.into_iter()
        .map(|n| {
            let ((a0, a1), (b0, b1)) = (span(&ca, n), span(&cb, n));
            a1.min(b1) - a0.max(b0)
        })
        .fold(f64::INFINITY, f64::min)
}

/// Catches a paving thickness kept in two places that drift: `Kit.Hall.PaveT` is the table's `K.FLOOR_T`.
#[test]
fn kit_hall_pave_t_is_the_tables_floor_t() {
    assert!((values().pave_t - t().k(FLOOR_T).unwrap()).abs() < f64::EPSILON);
}

/// Catches a detail class that makes more or fewer parts than counted, or a class's layer its placing doesn't rank: each
/// class makes its count, and its layer is in the ranking it is placed by (the hall's with the rows, else the detail's).
#[test]
fn each_class_makes_its_count() {
    let parts = all();
    let mut by: BTreeMap<DetailClass, usize> = BTreeMap::new();
    for p in &parts {
        *by.entry(p.class).or_default() += 1;
    }
    let want: BTreeMap<DetailClass, usize> = COUNTS.into_iter().collect();
    assert_eq!(by, want, "{by:?}");
    for c in DetailClass::ALL {
        let ranking: &[DetailLayer] = if c.with_the_rows() { &HALL_RANKING } else { &RANKING };
        assert!(ranking.contains(&c.layer()), "{c}");
    }
}

/// The facade table's built rows as parts, J's frame (a round one as its square prism).
fn junction_rows() -> Vec<Local> {
    junction_table::table()
        .unwrap()
        .built()
        .map(|p| {
            let [along, up, across] = junction_frame::axes(p).map(|a| Vec3::new(a[0], a[1], a[2]));
            let [x, y, z] = p.centre;
            Local {
                shape: Shape::Box,
                centre: Vec3::new(x, y, z),
                axes: [along, up, across],
                size: p.size,
            }
        })
        .collect()
}

/// Catches a detail standing off what it fixes to, or in another row: every part meets its first host (touching or
/// set into it), and overlaps no other built row, Seat, planting part or row of the facade's, and no part of another
/// class, past the coplanar tolerance.
#[test]
fn every_detail_meets_its_host_and_clears_every_other_row() {
    let t = t();
    let tol = coplanar().tol;
    let rows = built(t);
    let parts = all();
    let seat_t = kit().number(&["Detail", "SEAT_T"]).unwrap();
    let (hall, _) = parts_and_lights(t, &gust_place(), TowerKey::Gust, tag(0), seat_t, tol).unwrap();
    let mut others: Vec<Local> = hall
        .iter()
        .filter(|p| !matches!(p.source, Source::Piece(_)))
        .map(|p| p.local)
        .collect();
    others.extend(junction_rows());
    for p in &parts {
        let host = &rows.iter().find(|(r, _)| *r == p.hosts[0]).unwrap().1;
        assert!(
            overlap(&p.local, host) >= -tol,
            "{} off its host {:?}: {:?}",
            p.class,
            t.pieces[p.hosts[0]],
            p.local
        );
        let pb = Bounds::of(&p.local);
        for (row, l) in &rows {
            if p.hosts.contains(row) || !pb.meets(&Bounds::of(l), tol) {
                continue;
            }
            let o = overlap(&p.local, l);
            assert!(o <= tol, "{} in {:?} by {o}: {:?}", p.class, t.pieces[*row], p.local);
        }
        let hosts: Vec<&Local> = p
            .hosts
            .iter()
            .map(|h| &rows.iter().find(|(r, _)| r == h).unwrap().1)
            .collect();
        for o in &others {
            // A planting part the table's own row it details already holds (a moss pad over a bed edge stone) is the
            // planting's meet with that row, not the detail's.
            if !pb.meets(&Bounds::of(o), tol) || hosts.iter().any(|h| overlap(h, o) > tol) {
                continue;
            }
            let d = overlap(&p.local, o);
            assert!(
                d <= tol,
                "{} in a Seat, plant or facade row by {d}: {:?} {o:?}",
                p.class,
                p.local
            );
        }
        for q in parts.iter().filter(|q| q.class != p.class) {
            if !pb.meets(&Bounds::of(&q.local), tol) {
                continue;
            }
            let o = overlap(&p.local, &q.local);
            assert!(
                o <= tol,
                "{} in {} by {o}: {:?} {:?}",
                p.class,
                q.class,
                p.local,
                q.local
            );
        }
    }
}

/// Catches a rod head plate hung in the air or cut into the ceiling: each head plate's top meets the underside of a
/// ceiling member of the facade (a rafter, trimmer or beam) or a cross beam of the hall, under it, or lies at the
/// junction's top, the roof slab's underside (a study row, not in either table); and it enters none of those members.
#[test]
fn every_rod_head_meets_what_its_rod_hangs_from() {
    let t = t();
    let tol = coplanar().tol;
    let jt = junction_table::table().unwrap();
    let mut ceilings: Vec<Bounds> = jt
        .built()
        .filter(|p| matches!(p.class, JClass::Rafter | JClass::Trimmer | JClass::Beam))
        .map(|p| {
            let turned = (p.yaw / 90.0).round() as i64 % 2 != 0;
            let [sx, sy, sz] = p.size;
            let (sx, sz) = if turned { (sz, sx) } else { (sx, sz) };
            let [cx, cy, cz] = p.centre;
            Bounds {
                lo: [cx - sx / 2.0, cy - sy / 2.0, cz - sz / 2.0],
                hi: [cx + sx / 2.0, cy + sy / 2.0, cz + sz / 2.0],
            }
        })
        .collect();
    ceilings.extend(
        built(t)
            .iter()
            .filter(|(r, _)| t.pieces[*r].class == ClassId::CrossBeam)
            .map(|(_, l)| Bounds::of(l)),
    );
    let roof = t.k(JT).unwrap();
    let heads: Vec<DetailPart> = all().into_iter().filter(|p| p.class == DetailClass::RodHead).collect();
    assert!(!heads.is_empty());
    for p in heads {
        let b = Bounds::of(&p.local);
        let under = ceilings
            .iter()
            .any(|c| (c.lo[UP] - b.hi[UP]).abs() <= tol && c.overlaps_plan(&b, tol));
        assert!(under || (b.hi[UP] - roof).abs() <= tol, "{b:?}");
        assert!(ceilings.iter().all(|c| !c.overlaps(&b, tol)), "{b:?}");
    }
}

/// Catches a detail face that shares a plane with another finish once placed, or a part the limits refuse: the hall's
/// parts and the beds' edging placed by the hall's ranking, then the rest of the detail against them as fixed rows by
/// the detail's, with no clash, no detail face stepped and every part a row at the fit-out's minimum.
#[test]
fn the_detail_places_against_the_halls_rows_unmoved() {
    let t = t();
    let (coplanar, place) = (coplanar(), gust_place());
    let seat_t = kit().number(&["Detail", "SEAT_T"]).unwrap();
    let (mut parts, _) = parts_and_lights(t, &place, TowerKey::Gust, tag(0), seat_t, coplanar.tol).unwrap();
    let (with_rows, detail) = split(detail_parts(t, &place, TowerKey::Gust, &values(), coplanar).unwrap());
    let first = parts.len();
    parts.extend(with_rows);
    let mut placed: Vec<Placed> = parts
        .iter()
        .enumerate()
        .map(|(k, p)| Placed {
            element: p.element,
            solid: p.solid,
            finish: p.finish.clone(),
            tag: tag(k),
        })
        .collect();
    let hall_layers: Vec<DetailLayer> = parts.iter().map(|p| p.layer).collect();
    let seats = seats_of(t, &place).unwrap();
    layers::place_ranked(
        &mut placed,
        &hall_layers,
        &[],
        coplanar,
        &seats,
        &HALL_RANKING,
        coplanar.set,
    )
    .unwrap();
    for (p, d) in placed.iter().zip(&parts).skip(first) {
        assert_eq!(p.solid, d.solid, "{:?} stepped", d.source);
    }
    // The beds' tops, which share a plane with the edging's tops under their edge stones, stay where the table has
    // them: only a bed's side steps behind its edging.
    let top = |s: &crate::lower::solid::Solid| {
        (0..3)
            .find(|&k| s.axes[k].z.abs() > HALF_TURN)
            .map(|k| s.centre.z + s.size[k] * s.axes[k].z.signum() / 2.0)
    };
    let mut beds = 0;
    for (p, d) in placed.iter().zip(&parts).take(first) {
        if let Source::Piece(row) = d.source
            && matches!(t.pieces[row].class, ClassId::Moss | ClassId::CornerBed | ClassId::Lawn)
        {
            let (now, was) = (top(&p.solid).unwrap(), top(&d.solid).unwrap());
            assert!(
                (now - was).abs() <= coplanar.tol,
                "{:?}'s top moved {}",
                t.pieces[row],
                now - was
            );
            beds += 1;
        }
    }
    assert!(beds > 0);
    let rows: Vec<PartRow> = placed
        .iter()
        .map(|p| PartRow::of_min(&p.solid, &p.finish, p.tag, coplanar.set).unwrap())
        .collect();
    let fixed: Vec<&PartRow> = rows.iter().collect();
    let mut laid: Vec<Placed> = detail
        .iter()
        .enumerate()
        .map(|(k, p)| Placed {
            element: p.element,
            solid: p.solid,
            finish: p.finish.clone(),
            tag: tag(k),
        })
        .collect();
    let layers: Vec<DetailLayer> = detail.iter().map(|p| p.layer).collect();
    let done = layers::place_ranked(&mut laid, &layers, &fixed, coplanar, &seats, &RANKING, coplanar.set);
    if let Err(crate::lower::LowerError::Unmapped { tag, why }) = &done {
        panic!(
            "{:?} {:?}: {why}",
            detail[tag.call as usize].source, detail[tag.call as usize].local
        );
    }
    done.unwrap();
    for (p, d) in laid.iter().zip(&detail) {
        assert_eq!(p.solid, d.solid, "{:?} stepped", d.source);
        assert!(
            PartRow::of_min(&p.solid, &p.finish, p.tag, coplanar.set).is_ok(),
            "{:?}",
            d.source
        );
    }
}

/// Catches a paving grid that leaves a sliver flag beside a course or drifts off the courses: every course's line is a
/// grid line, and every flag between two grid lines, along x and z, is between half and one and a half of the pitch.
#[test]
fn the_paving_grid_is_the_courses_grid() {
    let t = t();
    let tol = coplanar().tol;
    let v = values();
    let ctx = super::Ctx {
        t,
        v: &v,
        coplanar: coplanar(),
        built: built(t),
    };
    let grid = Grid::of(&ctx).unwrap();
    let bounds: Vec<Bounds> = ctx.built.iter().map(|(_, l)| Bounds::of(l)).collect();
    for axis in [0, 2] {
        let lo = bounds.iter().map(|b| b.lo[axis]).fold(f64::INFINITY, f64::min);
        let hi = bounds.iter().map(|b| b.hi[axis]).fold(f64::NEG_INFINITY, f64::max);
        let lines = grid.lines(axis, lo, hi);
        assert!(!grid.courses[axis].is_empty());
        for c in &grid.courses[axis] {
            assert!(
                lines.iter().any(|l| (l - c).abs() <= tol),
                "course line {c} off the grid"
            );
        }
        let pitch = grid.pitch[axis];
        for pair in lines.windows(2) {
            let flag = pair[1] - pair[0];
            assert!(
                flag >= pitch / 2.0 - tol && flag <= pitch * 1.5 + tol,
                "{pair:?} against {pitch}"
            );
        }
    }
}
