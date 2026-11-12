//! `towers.interface-parity` (the plan's section 9): the interface band's rows equal today's Python Towers rows of
//! those classes, read at run time from the committed Towers pages (`studio/context/SeoulPlanTowers*.luau` through
//! `seoul_core::decode::read_section`), so a regenerated page (b2's towerfix2) is checked as it stands, never a frozen
//! copy. The band is built from the repo's own forms, joints and stone specs (`interface_support`).
//!
//! The manifest is [`Class`]: a page row is of a class when its Meta component is the class's name and its Meta
//! placement's first part is the tower's key; a `cap_stone` row is a pilaster's cap only where it stands on one of the
//! tower's page pilasters (its plan box the pilaster's, its foot the pilaster's top, within `Kit.Detail.JOINT_TOL`).
//! Per tower and built class the counts are equal and the rows match one to one: shape and finish exact, none decor (both collide), the
//! plan corners and the foot and top within `Kit.Detail.JOINT_TOL`. Each class in [`UNPORTED`] builds no rows; its
//! page counts are printed (`cargo test -p seoul-facades --test interface_parity -- --nocapture`).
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
use seoul_facades::ground::interface::{Class, Inputs, InterfaceKit, UNPORTED, interface};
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

/// The tower a page row's Meta placement names.
fn placed(placement: &str) -> Option<TowerKey> {
    TowerKey::from_key(placement.split(PLACEMENT_SEP).next().unwrap_or_default())
}

#[test]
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
    let mut unported = Vec::new();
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
        for class in Class::ALL.iter().copied() {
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
            let got: &[GameRow] = out.rows.rows.get(&class.element(t)).map_or(&[], Vec::as_slice);
            if UNPORTED.contains(&class) {
                assert!(got.is_empty(), "{t:?} {class}: built though listed unported");
                unported.push(format!("{} {class}: {} page rows, not built", t.key(), want.len()));
                continue;
            }
            assert_eq!(got.len(), want.len(), "{t:?} {class}: built rows against page rows");
            let mut free: Vec<&Part> = want;
            for row in got {
                let b = built_box(row);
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
    for line in unported {
        println!("{line}");
    }
}
