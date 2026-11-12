//! The lowering's frame rule, its box rule through the row transform, the coincident-box merge, the blobs' game
//! objects, the seal grid's and the park core's replacement, the map report's totals and its errors, on a synthetic tower.
//!
//! Run: `cargo test -p seoul-facades --test lower_report` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use seoul_core::ElementId as RowsElement;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::geometry::corners;
use seoul_core::rows::{ElementWriter, Ref};
use seoul_facades::lower::{Coplanar, Family, GameObject, LowerError, MapOutcome, Placement, blob_object, lower};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat};
use seoul_facades::study::park::site;
use seoul_facades::study::{PieceTag, Prim, Tagged, Tower, Tri};

/// The set-back's Kit values (`lower::set_back`).
fn coplanar() -> Coplanar {
    let repo = std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&kit::Kit::load(&repo).unwrap()).unwrap().0
}

/// The three towers' turns (the plan's section 7).
const TURNS: [(TowerKey, f64); 3] = [
    (TowerKey::Gust, 29.072),
    (TowerKey::Needle, 270.0),
    (TowerKey::SkyGate, -209.037),
];

fn tag(builder: Builder, helper: Helper, call: u32) -> PieceTag {
    PieceTag {
        builder,
        helper,
        site: 1,
        call,
    }
}

fn place(tower: TowerKey, yaw: f64) -> Placement {
    Placement {
        tower,
        centre: [1460.116, 231.491],
        yaw_deg: yaw,
    }
}

/// The plan angle of a plan point about the placement's centre, degrees in (-180, 180].
fn angle(p: &Placement, q: Vec3) -> f64 {
    (q.y - p.centre[1]).atan2(q.x - p.centre[0]).to_degrees()
}

/// The difference of two angles, wrapped into (-180, 180].
fn wrap(a: f64) -> f64 {
    let r = a.rem_euclid(360.0);
    if r > 180.0 { r - 360.0 } else { r }
}

#[test]
fn study_z_lands_at_yaw_less_90_and_x_at_yaw() {
    for (tower, yaw) in TURNS {
        let p = place(tower, yaw);
        let z = p.point([0.0, 500.0, 100.0]);
        let x = p.point([100.0, 500.0, 0.0]);
        assert!(wrap(angle(&p, z) - (yaw - 90.0)).abs() < 1e-9, "{tower:?} +z");
        assert!(wrap(angle(&p, x) - yaw).abs() < 1e-9, "{tower:?} +x");
        assert!((z.z - 500.0).abs() < 1e-12, "the study's y is up");
    }
}

/// A three.js matrix: translation, then a turn about y by `a`, then a scale.
fn matrix(t: [f64; 3], a: f64, s: [f64; 3]) -> [f64; 16] {
    let (sn, c) = a.sin_cos();
    [
        c * s[0],
        0.0,
        -sn * s[0],
        0.0, //
        0.0,
        s[1],
        0.0,
        0.0, //
        sn * s[2],
        0.0,
        c * s[2],
        0.0, //
        t[0],
        t[1],
        t[2],
        1.0,
    ]
}

fn finish(_: Mat) -> FinishKey {
    FinishKey::parse("P:Hood").unwrap()
}

fn element(t: &PieceTag) -> ElementId {
    ElementId::new(TowerKey::Gust, ElementKind::Slice, t.call, 0, 0)
}

#[test]
fn a_box_ships_with_the_study_cubes_corners() {
    for (tower, yaw) in TURNS {
        let p = place(tower, yaw);
        let m = matrix([30.0, 700.0, -12.0], 0.4, [8.0, 110.0, 2.5]);
        let mut t = Tower::new();
        t.boxes.entry(Mat::Bronze).push(Tagged {
            piece: m,
            tag: tag(Builder::Gust, Helper::Inline, 0),
        });
        t.count = 1;
        let out = lower(&t, &[], &p, &finish, &element, &[], coplanar()).unwrap();
        let row = &out.rows.values().next().unwrap()[0];
        let mut w = ElementWriter::new(RowsElement::of("towers", "test", "box").unwrap());
        row.write(&mut w, 0, "", Ref::None).unwrap();
        let got = corners(&w.finish().parts[0]);
        for (ix, sx) in [-0.5, 0.5].into_iter().enumerate() {
            for (iy, sy) in [-0.5, 0.5].into_iter().enumerate() {
                for (iz, sz) in [-0.5, 0.5].into_iter().enumerate() {
                    let local = [sx, sy, sz];
                    let study: Vec<f64> = (0..3)
                        .map(|r| (0..3).map(|c| m[c * 4 + r] * local[c]).sum::<f64>() + m[12 + r])
                        .collect();
                    let want = p.point([study[0], study[1], study[2]]);
                    let near = got.iter().map(|g| (*g - want).length()).fold(f64::INFINITY, f64::min);
                    assert!(near < 0.01, "{tower:?} corner {ix}{iy}{iz} misses by {near}");
                }
            }
        }
    }
}

#[test]
fn coincident_boxes_merge_and_the_report_totals_match_stage_1() {
    let p = place(TowerKey::Needle, 270.0);
    let m = matrix([100.0, 300.0, 50.0], 0.0, [6.0, 110.0, 6.0]);
    let mut near = m;
    near[12] += 5e-5;
    let mut t = Tower::new();
    for (k, (mat, mm)) in [
        (Mat::Stone, m),
        (Mat::Stone, near),
        (Mat::Oak, m),
        (Mat::Stone, matrix([0.0; 3], 0.0, [1.0; 3])),
    ]
    .into_iter()
    .enumerate()
    {
        t.boxes.entry(mat).push(Tagged {
            piece: mm,
            tag: tag(Builder::Needle, Helper::Inline, k as u32),
        });
    }
    t.blobs.entry(Mat::Green).push(Tagged {
        piece: [0.0, 10.0, 0.0, 6.0, 6.9, 6.0],
        tag: tag(Builder::Needle, Helper::Tree, 9),
    });
    t.count = 5;
    let quad = Prim::Quad {
        mat: Mat::GlassBox,
        tag: tag(Builder::Needle, Helper::Inline, 7),
        p: [
            [30.0, 900.0, 18.0],
            [30.0, 900.0, 40.0],
            [30.0, 1010.0, 26.0],
            [30.0, 1010.0, 18.0],
        ],
    };
    let tri = Tagged {
        piece: Tri {
            p: [[0.0; 3]; 3],
            n: [0.0; 3],
            uv: None,
        },
        tag: tag(Builder::Needle, Helper::Inline, 7),
    };
    t.tris.entry(Mat::GlassBox).extend([tri, tri]);
    let out = lower(&t, std::slice::from_ref(&quad), &p, &finish, &element, &[], coplanar()).unwrap();
    let r = &out.report;
    assert_eq!(r.merged.len(), 1);
    assert_eq!(
        (
            r.merged[0].kept.call,
            r.merged[0].dropped.iter().map(|d| d.call).collect::<Vec<_>>()
        ),
        (0, vec![1])
    );
    assert_eq!(
        (
            r.families[&Family::CoincidentBox].pieces,
            r.families[&Family::CoincidentBox].parts
        ),
        (2, 1)
    );
    assert_eq!(
        (r.families[&Family::Box].pieces, r.families[&Family::Box].parts),
        (2, 2)
    );
    assert_eq!(
        r.families[&Family::TreeBlob].outcome,
        MapOutcome::Replaced(GameObject::Tree)
    );
    assert_eq!(r.families[&Family::Quad].parts, 2);
    assert_eq!(r.pieces(), t.boxes.total() + t.blobs.total() + 1);
    assert_eq!(r.parts(), out.rows.values().map(Vec::len).sum::<usize>());
    assert_eq!(r.parts(), 3 + 2);

    // A triangle stage 1 drew that no primitive accounts for is a totals error.
    t.tris.entry(Mat::GlassBox).push(tri);
    assert!(matches!(
        lower(&t, std::slice::from_ref(&quad), &p, &finish, &element, &[], coplanar()),
        Err(LowerError::Count { .. })
    ));
}

#[test]
fn blobs_take_their_game_objects_and_an_unknown_blob_is_an_error() {
    let park = tag(Builder::Park, Helper::Inline, 0);
    assert_eq!(blob_object(Mat::Pine, &park).unwrap().0, GameObject::SkyGardenPlant);
    let gate = tag(Builder::Gate, Helper::Inline, 0);
    assert_eq!(blob_object(Mat::Canopy, &gate).unwrap().0, GameObject::Umbrella);
    let terrace = tag(Builder::Gust, Helper::PlantTerrace, 0);
    assert_eq!(blob_object(Mat::Green, &terrace).unwrap().0, GameObject::Tree);
    assert!(matches!(
        blob_object(Mat::Stone, &gate),
        Err(LowerError::Unmapped { .. })
    ));
}

#[test]
fn the_seals_white_grid_is_replaced_and_its_red_block_ships() {
    let p = place(TowerKey::Gust, 29.072);
    let block = tag(Builder::Gust, Helper::Seal, 0);
    let grid = tag(Builder::Gust, Helper::Seal, 1);
    let mut t = Tower::new();
    t.boxes.entry(Mat::Seal).push(Tagged {
        piece: matrix([0.0, 300.0, 0.0], 0.0, [80.0, 80.0, 2.0]),
        tag: block,
    });
    t.boxes.entry(Mat::White).push(Tagged {
        piece: matrix([0.0, 300.0, 1.5], 0.0, [60.0, 4.0, 1.0]),
        tag: grid,
    });
    t.count = 2;
    let out = lower(&t, &[], &p, &finish, &element, &[], coplanar()).unwrap();
    assert!(!out.rows.contains_key(&element(&grid)), "the grid ships no rows");
    assert_eq!(out.rows[&element(&block)].len(), 1, "the red block ships as one part");
    let line = &out.report.families[&Family::SealGrid];
    assert_eq!(line.outcome, MapOutcome::Replaced(GameObject::Seal));
    assert_eq!((line.pieces, line.parts), (1, 0));
    assert_eq!(out.report.families[&Family::Box].pieces, 1);
}

#[test]
fn the_parks_core_block_is_replaced_and_an_unknown_core_is_an_error() {
    let p = place(TowerKey::SkyGate, -209.037);
    let core = tag(Builder::Park, Helper::Inline, 0);
    let deck = tag(Builder::Park, Helper::Inline, 1);
    let mut t = Tower::new();
    t.boxes.entry(Mat::Stone).push(Tagged {
        piece: matrix([0.0, 300.0, 0.0], 0.0, [16.0, 20.0, 12.0]),
        tag: core,
    });
    t.boxes.entry(Mat::Pave).push(Tagged {
        piece: matrix([30.0, 300.0, 0.0], 0.0, [20.0, 1.0, 20.0]),
        tag: deck,
    });
    t.count = 2;
    let out = lower(&t, &[], &p, &finish, &element, &[core], coplanar()).unwrap();
    assert!(!out.rows.contains_key(&element(&core)), "the core block ships no rows");
    assert_eq!(out.rows[&element(&deck)].len(), 1, "the deck ships as one part");
    let line = &out.report.families[&Family::CoreBlock];
    assert_eq!(line.outcome, MapOutcome::Replaced(GameObject::CoreShell));
    assert_eq!((line.pieces, line.parts), (1, 0));
    // A park piece the game builds properly is replaced by its own object, a box or a primitive alike.
    for (at, object, family) in [
        (site::PINE_TRUNKS, GameObject::PineTrunk, Family::PineTrunk),
        (site::CULMS, GameObject::Culm, Family::Culm),
        (site::STONES, GameObject::SteppingStone, Family::SteppingStone),
        (site::POSTS, GameObject::Jeongja, Family::JeongjaPiece),
    ] {
        let piece = PieceTag { site: at, ..core };
        let mut t = Tower::new();
        t.boxes.entry(Mat::Oak).push(Tagged {
            piece: matrix([0.0, 300.0, 0.0], 0.0, [1.0, 9.0, 1.0]),
            tag: piece,
        });
        t.count = 1;
        let out = lower(&t, &[], &p, &finish, &element, &[piece], coplanar()).unwrap();
        assert!(out.rows.is_empty(), "{object:?} ships no lowered rows");
        let line = &out.report.families[&family];
        assert_eq!(line.outcome, MapOutcome::Replaced(object));
        assert_eq!((line.pieces, line.parts), (1, 0));
    }
    let unknown = tag(Builder::Park, Helper::Inline, 2);
    assert!(matches!(
        lower(&t, &[], &p, &finish, &element, &[unknown], coplanar()),
        Err(LowerError::Unmapped { .. })
    ));
}

#[test]
fn a_part_outside_the_limits_is_an_error() {
    let p = place(TowerKey::Gust, 29.072);
    for (s, thin) in [([0.1, 10.0, 10.0], true), ([3000.0, 10.0, 10.0], false)] {
        let mut t = Tower::new();
        t.boxes.entry(Mat::Stone).push(Tagged {
            piece: matrix([0.0; 3], 0.0, s),
            tag: tag(Builder::Gust, Helper::Inline, 0),
        });
        t.count = 1;
        let got = lower(&t, &[], &p, &finish, &element, &[], coplanar());
        if thin {
            assert!(matches!(got, Err(LowerError::Thin { .. })));
        } else {
            assert!(matches!(got, Err(LowerError::Long { .. })));
        }
    }
}

#[test]
fn a_sheared_box_is_an_error() {
    let mut m = matrix([0.0; 3], 0.0, [4.0, 4.0, 4.0]);
    m[4] = 1.0;
    let mut t = Tower::new();
    t.boxes.entry(Mat::Stone).push(Tagged {
        piece: m,
        tag: tag(Builder::Gust, Helper::Inline, 0),
    });
    t.count = 1;
    let got = lower(
        &t,
        &[],
        &place(TowerKey::Gust, 29.072),
        &finish,
        &element,
        &[],
        coplanar(),
    );
    assert!(matches!(got, Err(LowerError::Shear { .. })));
}
