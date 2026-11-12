//! `towers.interface-parity` (the plan's section 9) for the law-built classes ([`LAW`]; the copied ones are
//! `interface_copied`'s): the interface band's rows equal today's Python Towers rows of those classes, read at run
//! time from the committed Towers pages (`studio/context/SeoulPlanTowers*.luau` through
//! `seoul_core::decode::read_section`), so a regenerated page (b2's towerfix2) is checked as it stands, never a frozen
//! copy. The band is built from the repo's own forms, joints and stone specs (`interface_support`).
//!
//! The manifest is [`LAW`]: a page row is of a class when its Meta component is the class's name and its Meta
//! placement's first part is the tower's key; a `cap_stone` row is a pilaster's cap only where it stands on one of the
//! tower's page pilasters (its plan box the pilaster's, its foot the pilaster's top, within `Kit.Detail.JOINT_TOL`).
//! A built pilaster is compared joined with the built cap standing on it, one row from its foot to the cap's top, as
//! towerfix2's page writes the pair ([`joined`]); a built cap standing on no pilaster is compared as a cap.
//! Per tower and class the counts are equal and the rows match one to one: shape and finish exact, none decor (both
//! collide), the plan corners and the foot and top within `Kit.Detail.JOINT_TOL` (`cargo test -p seoul-facades --test
//! interface_parity -- --nocapture` prints the counts).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod interface_support;

use geom::Vec2;
use kit::Kit;
use seoul_core::consts::kit_refs::JOINT_TOL_PATH;
use seoul_core::decode::read_section;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::names::FLAG_DECOR;
use seoul_core::rows::{Part, Shape};
use seoul_facades::game::GameRow;
use seoul_facades::ground::interface::plumb::PlumbBox;
use seoul_facades::ground::interface::{Class, Inputs, InterfaceKit, LAW, interface};
use seoul_towers::towers::ALL;

/// The folder of the committed pages.
const PAGES: &str = "studio/context";
/// The section whose pages hold today's rows.
const SECTION: &str = "Towers";
/// A Meta placement's separator (`Needle.Lobby`).
const PLACEMENT_SEP: char = '.';
/// Halves a size.
const HALF: f64 = 2.0;

/// A page row as a plumb box, or `None` for a wedge or a row turned off plumb (pitch or roll not 0).
fn plumb(p: &Part) -> Option<PlumbBox> {
    let [cx, cy, cz] = p.centre_f64();
    let [sx, sy, sz] = p.size_f64();
    let [yaw, pitch, roll] = p.angles_f64();
    (p.shape == Shape::Box && pitch == 0.0 && roll == 0.0).then(|| PlumbBox {
        centre: Vec2::new(cx, cy),
        along: sx,
        across: sy,
        z0: cz - sz / HALF,
        z1: cz + sz / HALF,
        yaw,
    })
}

/// A page row of a matched class as a plumb box, which it must be.
fn page_box(p: &Part) -> PlumbBox {
    plumb(p).unwrap_or_else(|| panic!("a page row of the band not a plumb box: {p:?}"))
}

/// A built row as a plumb box.
fn built_box(r: &GameRow) -> PlumbBox {
    let part = &r.part;
    let [yaw, pitch, roll] = part.angles;
    assert!(pitch == 0.0 && roll == 0.0, "a built row turned off plumb: {part:?}");
    PlumbBox {
        centre: part.centre.plan(),
        along: part.size.x,
        across: part.size.y,
        z0: part.centre.z - part.size.z / HALF,
        z1: part.centre.z + part.size.z / HALF,
        yaw,
    }
}

/// The worst distance between two boxes: their plan corners matched each to its nearest, and their feet and tops.
fn gap(a: &PlumbBox, b: &PlumbBox) -> f64 {
    let corners = b.corners();
    let plan = a
        .corners()
        .iter()
        .map(|p| corners.iter().map(|q| (*p - *q).length()).fold(f64::INFINITY, f64::min))
        .fold(0.0, f64::max);
    plan.max((a.z0 - b.z0).abs()).max((a.z1 - b.z1).abs())
}

/// Each built pilaster as the page writes it, joined with the built cap standing on it (one row from the pilaster's foot
/// to the cap's top: towerfix2's page writes the pair as one), and the built caps that stand on no pilaster.
fn joined<'r>(
    pilasters: &'r [GameRow],
    caps: &'r [GameRow],
    tol: f64,
) -> (Vec<(&'r GameRow, PlumbBox)>, Vec<&'r GameRow>) {
    let mut left: Vec<&GameRow> = caps.iter().collect();
    let rows = pilasters
        .iter()
        .map(|p| {
            let b = built_box(p);
            let on = left.iter().position(|c| {
                let cap = built_box(c);
                gap(
                    &PlumbBox {
                        z0: b.z1,
                        z1: cap.z1,
                        ..b
                    },
                    &cap,
                ) <= tol
            });
            let top = on.map_or(b.z1, |k| built_box(left.swap_remove(k)).z1);
            (p, PlumbBox { z1: top, ..b })
        })
        .collect();
    (rows, left)
}

/// The tower a page row's Meta placement names.
fn placed(placement: &str) -> Option<TowerKey> {
    TowerKey::from_key(placement.split(PLACEMENT_SEP).next().unwrap_or_default())
}

#[test]
#[ignore = "interface-parity is next pass (the director's ruling E): its oracle, the Python Towers pages, was replaced by the Rust pages at brief 64's turn"]
fn the_band_equals_todays_rows_of_its_classes() {
    let built = interface_support::build();
    let repo = interface_support::repo();
    let kit = Kit::load(&repo).unwrap();
    let tol = kit.number(&JOINT_TOL_PATH).unwrap();
    let ik = InterfaceKit::from_kit(&kit).unwrap();
    let page = read_section(&repo.join(PAGES), SECTION).unwrap();
    let rows = &page.rows;
    let of_class = |t: TowerKey, class: Class| -> Vec<&Part> {
        rows.parts
            .iter()
            .filter(|p| {
                let Some(m) = (p.meta as usize).checked_sub(1).and_then(|i| rows.meta.get(i)) else {
                    return false;
                };
                m.component == class.as_str() && placed(&m.placement) == Some(t)
            })
            .collect()
    };
    for t in ALL {
        let inputs = Inputs {
            frames: &built.cx.frame,
            form: &built.forms[&t],
            joint: &built.joints[&t],
            spec: &built.specs[&t],
            values: &built.cx.spec_values[&t].value,
            kit: ik,
        };
        let out = interface(t, &inputs).unwrap();
        let pilasters: Vec<PlumbBox> = of_class(t, Class::Pilaster).into_iter().map(page_box).collect();
        let built_of = |class: Class| -> &[GameRow] { out.rows.rows.get(&class.element(t)).map_or(&[], Vec::as_slice) };
        let (joined, caps_left) = joined(built_of(Class::Pilaster), built_of(Class::PilasterCap), tol);
        for class in LAW {
            let mut want: Vec<&Part> = of_class(t, class);
            if class == Class::PilasterCap {
                want.retain(|p| {
                    plumb(p).is_some_and(|cap| {
                        pilasters.iter().any(|q| {
                            gap(
                                &PlumbBox {
                                    z0: q.z1,
                                    z1: cap.z1,
                                    ..*q
                                },
                                &cap,
                            ) <= tol
                        })
                    })
                });
            }
            let got: Vec<(&GameRow, PlumbBox)> = match class {
                Class::Pilaster => joined.clone(),
                Class::PilasterCap => caps_left.iter().map(|r| (*r, built_box(r))).collect(),
                _ => built_of(class).iter().map(|r| (r, built_box(r))).collect(),
            };
            assert_eq!(got.len(), want.len(), "{t:?} {class}: built rows against page rows");
            let mut free: Vec<&Part> = want;
            for (row, b) in got.iter().copied() {
                let (k, worst) = free
                    .iter()
                    .enumerate()
                    .map(|(k, p)| (k, gap(&b, &page_box(p))))
                    .min_by(|x, y| x.1.total_cmp(&y.1))
                    .unwrap_or_else(|| panic!("{t:?} {class}: no page row left for {b:?}"));
                let p = free.swap_remove(k);
                assert!(worst <= tol, "{t:?} {class}: {b:?} is {worst} from its page row {p:?}");
                assert_eq!(p.shape, Shape::Box, "{t:?} {class}: page shape");
                assert_eq!(row.part.shape, Shape::Box, "{t:?} {class}: built shape");
                assert_eq!(p.finish.as_str(), row.part.finish.to_string(), "{t:?} {class}: finish");
                assert!(
                    !p.flags.as_str().contains(FLAG_DECOR),
                    "{t:?} {class}: a decor page row"
                );
                assert!(row.flags.collide && !row.flags.seat, "{t:?} {class}: built flags");
            }
            println!("{} {class}: {} rows match", t.key(), got.len());
        }
        assert!(!out.band.is_empty(), "{t:?}: no keep-out solids");
    }
}
