//! The lowering's coplanar set-back (`lower::set_back`) on synthetic parts: a glass panel's end on a slab's soffit steps
//! off it, an oak strip set flush in concrete keeps its face while the concrete steps back, three finishes in one plane
//! end in three planes, and parts of one finish never move; after it no pair of different finish shares a face plane
//! by `towers.coplanar`'s predicate. Against rows already made (`set_back_against`), a part steps past every fixed face
//! of another finish that stands behind the shared plane, alone or as the last of a chain, and a single fixed plane
//! still costs one set.
//!
//! Run: `cargo test -p seoul-facades --test lower_set_back` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::path::Path;

use geom::Vec3;
use kit::Kit;
use planar::{coplanar_overlap, sliver_area};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::finishes::FinishKey;
use seoul_facades::checks::row_solid;
use seoul_facades::lower::set_back::{set_back, set_back_against};
use seoul_facades::lower::solid::cuboid;
use seoul_facades::lower::{Coplanar, PartRow, Placed};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper};
use seoul_facades::study::PieceTag;

fn coplanar() -> Coplanar {
    let repo = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
    Coplanar::read(&Kit::load(&repo).unwrap()).unwrap().0
}

/// A box part centred at `c` with sizes `s` along x, y and z, in finish `f`.
fn part(call: u32, c: [f64; 3], s: [f64; 3], f: &str) -> Placed {
    Placed {
        element: ElementId::new(TowerKey::Needle, ElementKind::Slice, 0, 0, 0),
        solid: cuboid(Vec3::new(c[0], c[1], c[2]), Vec3::X, Vec3::Y, s),
        finish: FinishKey::parse(f).unwrap(),
        tag: PieceTag {
            builder: Builder::Needle,
            helper: Helper::Inline,
            site: 1,
            call,
        },
    }
}

/// The pairs of different finish among `parts` that `towers.coplanar`'s predicate finds.
fn different_pairs(parts: &[Placed], v: Coplanar) -> usize {
    let polys: Vec<_> = parts
        .iter()
        .map(|p| {
            let row = PartRow::of(&p.solid, &p.finish, p.tag).unwrap();
            row_solid(&row).unwrap().polyhedron().unwrap()
        })
        .collect();
    let mut n = 0;
    for i in 0..parts.len() {
        for j in i + 1..parts.len() {
            if parts[i].finish != parts[j].finish
                && coplanar_overlap(&polys[i], &polys[j], v.tol, sliver_area(v.tol))
                    .unwrap()
                    .is_some()
            {
                n += 1;
            }
        }
    }
    n
}

/// The z of a part's top and bottom.
fn z_range(p: &Placed) -> [f64; 2] {
    let h = p.solid.size[2] / 2.0;
    [p.solid.centre.z - h, p.solid.centre.z + h]
}

const CONCRETE: &str = "K:SeoulTowers.TowerConcrete";
const GLASS: &str = "K:SeoulTowers.TowerGlass";
const OAK: &str = "K:SeoulTowers.TowerOak";
const STEEL: &str = "K:SeoulTowers.TowerSteel";
const CLOSE: f64 = 1e-9;

/// A glass panel standing in a slab, its bottom end on the slab's soffit: the panel (its full height behind the plane)
/// steps up off the soffit by COPLANAR_SET and the slab stays. Catches the lowering leaving a glass panel's end face in
/// a slab's soffit (NEEDLE's 1,181 pairs).
#[test]
fn a_glass_panel_end_steps_off_a_slab_soffit() {
    let v = coplanar();
    let mut parts = vec![
        part(0, [0.0, 0.0, 0.5], [10.0, 10.0, 1.0], CONCRETE),
        part(1, [0.0, 0.0, 6.0], [4.0, 0.5, 12.0], GLASS),
    ];
    assert_eq!(different_pairs(&parts, v), 1);
    assert_eq!(set_back(&mut parts, v).unwrap(), 1);
    assert_eq!(z_range(&parts[0]), [0.0, 1.0]);
    let [lo, hi] = z_range(&parts[1]);
    assert!((lo - v.set).abs() < CLOSE && (hi - 12.0).abs() < CLOSE, "{lo} {hi}");
    assert_eq!(different_pairs(&parts, v), 0);
}

/// An oak strip set flush in a concrete top: the concrete (deeper behind the plane) steps down and the strip keeps its
/// face, proud by COPLANAR_SET. Catches the precedence hiding the thin piece inside the one it lies on.
#[test]
fn a_flush_strip_keeps_its_face_and_the_mass_steps_back() {
    let v = coplanar();
    let mut parts = vec![
        part(0, [0.0, 0.0, 1.0], [10.0, 10.0, 2.0], CONCRETE),
        part(1, [0.0, 0.0, 1.9], [1.0, 4.0, 0.2], OAK),
    ];
    set_back(&mut parts, v).unwrap();
    assert!((z_range(&parts[1])[1] - 2.0).abs() < CLOSE);
    assert!((z_range(&parts[0])[1] - (2.0 - v.set)).abs() < CLOSE);
    assert_eq!(different_pairs(&parts, v), 0);
}

/// Three finishes overlapping in one top plane end in three planes, one set apart. Catches two yielding faces stepping
/// back into one plane together.
#[test]
fn three_finishes_in_one_plane_end_in_three() {
    let v = coplanar();
    let mut parts = vec![
        part(0, [0.0, 0.0, 1.0], [10.0, 10.0, 2.0], CONCRETE),
        part(1, [0.0, 0.0, 1.5], [4.0, 4.0, 1.0], GLASS),
        part(2, [0.0, 0.0, 1.9], [1.0, 1.0, 0.2], OAK),
    ];
    assert_eq!(different_pairs(&parts, v), 3);
    set_back(&mut parts, v).unwrap();
    let tops: Vec<f64> = parts.iter().map(|p| z_range(p)[1]).collect();
    assert!((tops[2] - 2.0).abs() < CLOSE);
    assert!((tops[1] - (2.0 - v.set)).abs() < CLOSE);
    assert!((tops[0] - (2.0 - 2.0 * v.set)).abs() < CLOSE);
    assert_eq!(different_pairs(&parts, v), 0);
}

/// Two parts of one finish sharing a face plane don't move. Catches the set-back changing what the check doesn't count.
#[test]
fn one_finish_never_moves() {
    let v = coplanar();
    let mut parts = vec![
        part(0, [0.0, 0.0, 1.0], [10.0, 10.0, 2.0], CONCRETE),
        part(1, [3.0, 0.0, 1.0], [10.0, 10.0, 2.0], CONCRETE),
    ];
    let before = parts.clone();
    assert_eq!(set_back(&mut parts, v).unwrap(), 0);
    assert_eq!(parts, before);
}

/// The rows of `fixed`, as `set_back_against` takes them.
fn rows(fixed: &[Placed]) -> Vec<PartRow> {
    fixed
        .iter()
        .map(|p| PartRow::of(&p.solid, &p.finish, p.tag).unwrap())
        .collect()
}

/// `parts` set back against `fixed`, with the count of faces that stepped.
fn against(parts: &mut [Placed], fixed: &[Placed], v: Coplanar) -> usize {
    let rows = rows(fixed);
    let refs: Vec<&PartRow> = rows.iter().collect();
    set_back_against(parts, &refs, v).unwrap()
}

/// A fixed concrete slab with its top at z = 2, and a fixed glass strip set in it whose top stands one set below,
/// the glass having stepped off the slab's top in an earlier lowering.
fn stepped_stack(v: Coplanar) -> Vec<Placed> {
    let glass_top = 2.0 - v.set;
    vec![
        part(10, [0.0, 0.0, 1.0], [10.0, 10.0, 2.0], CONCRETE),
        part(11, [0.0, 0.0, glass_top - 0.5], [4.0, 4.0, 1.0], GLASS),
    ]
}

/// An oak strip flush in a fixed slab's top, over a fixed glass strip one set below it: the oak steps past both, two
/// sets back. Catches a face stepping one set into the plane of a fixed face of another finish that had stepped already.
#[test]
fn a_face_steps_past_a_fixed_face_already_one_set_back() {
    let v = coplanar();
    let fixed = stepped_stack(v);
    let mut parts = vec![part(0, [0.0, 0.0, 1.9], [1.0, 1.0, 0.2], OAK)];
    let all = |parts: &[Placed]| [parts, &fixed[..]].concat();
    assert_eq!(different_pairs(&all(&parts), v), 1);
    assert_eq!(against(&mut parts, &fixed, v), 1);
    assert!((z_range(&parts[0])[1] - (2.0 - 2.0 * v.set)).abs() < CLOSE);
    assert_eq!(different_pairs(&all(&parts), v), 0);
}

/// An oak strip flush in a fixed slab's top with nothing behind the plane: it steps exactly one set. Catches the slot
/// walk changing the common case, whose output stays as it is.
#[test]
fn a_face_on_one_fixed_plane_steps_one_set() {
    let v = coplanar();
    let fixed = vec![part(10, [0.0, 0.0, 1.0], [10.0, 10.0, 2.0], CONCRETE)];
    let mut parts = vec![part(0, [0.0, 0.0, 1.9], [1.0, 1.0, 0.2], OAK)];
    assert_eq!(against(&mut parts, &fixed, v), 1);
    let [lo, hi] = z_range(&parts[0]);
    assert!(
        (lo - 1.8).abs() < CLOSE && (hi - (2.0 - v.set)).abs() < CLOSE,
        "{lo} {hi}"
    );
    assert_eq!(different_pairs(&[parts, fixed].concat(), v), 0);
}

/// A steel block flush in the slab's top yields to an oak strip lying in it, and the oak is pushed past the fixed
/// stack: the steel ends a set behind the oak, three sets back. Catches a chained face stepping one past where the face
/// it yields to started rather than where it landed.
#[test]
fn a_chained_face_ends_behind_a_face_pushed_past_a_fixed_stack() {
    let v = coplanar();
    let fixed = stepped_stack(v);
    let mut parts = vec![
        part(0, [0.0, 0.0, 1.9], [1.0, 1.0, 0.2], OAK),
        part(1, [0.0, 0.0, 1.75], [2.0, 2.0, 0.5], STEEL),
    ];
    let all = |parts: &[Placed]| [parts, &fixed[..]].concat();
    assert_eq!(different_pairs(&all(&parts), v), 3);
    against(&mut parts, &fixed, v);
    assert!((z_range(&parts[0])[1] - (2.0 - 2.0 * v.set)).abs() < CLOSE);
    assert!((z_range(&parts[1])[1] - (2.0 - 3.0 * v.set)).abs() < CLOSE);
    assert_eq!(different_pairs(&all(&parts), v), 0);
}
