//! Placement against keep-outs and the assertion, closing the loop: what clear_linear and clear_panel keep and what
//! first_clear picks has no violations at the same tolerance, while the uncut piece does; a registry (keep-outs
//! prepared once) and the plain list it was built from give the same violations. Also the class filter, the owner
//! skip, round keep-outs (capsule, ball, cylinder), and the typed errors.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::gjk::Proximity;
use geom::solid::{Ball, Block, Capsule, Cylinder};
use geom::{Frame, Mat3, Solid, Vec2, Vec3};
use keepout::{KeepOut, KeepOutError, Registry, clash, clear_linear, clear_panel, first_clear, violations};
use planar::Panel;
use support::{FIXTURE, Lcg, STRUCTURE, block, class, clearance, keep_out, owner};

const TOL: f64 = 1e-3;
const MIN_LEN: f64 = 0.5;
const MIN_AREA: f64 = 0.25;
const CELL: f64 = 8.0;
const SEED: u64 = 6_205;
const CASES: usize = 1_000;
const KEEP_OUTS: usize = 6;

/// A beam along x at z = 5, 20 long, 1 square.
fn beam() -> Block {
    Block::member(Vec3::new(-10.0, 0.0, 5.0), Vec3::new(10.0, 0.0, 5.0), 1.0, 1.0).unwrap()
}

fn registry(keep_outs: Vec<KeepOut>) -> Registry {
    let lists: Vec<Vec<KeepOut>> = keep_outs.into_iter().map(|k| vec![k]).collect();
    Registry::from_lists(&lists, CELL).unwrap()
}

fn round_keep_out(key: &str, raw: Solid) -> KeepOut {
    KeepOut::inflated(owner(key), class(STRUCTURE), &raw, clearance()).unwrap()
}

#[test]
fn a_beam_is_cut_only_by_the_classes_asked_and_its_pieces_clear() {
    let reg = registry(vec![
        keep_out("col", STRUCTURE, Vec3::new(0.0, 0.0, 5.0), Vec3::new(2.0, 2.0, 4.0)),
        keep_out("lamp", FIXTURE, Vec3::new(6.0, 0.0, 5.0), Vec3::new(1.0, 1.0, 1.0)),
        keep_out("end", STRUCTURE, Vec3::new(-9.8, 0.0, 5.0), Vec3::new(0.2, 3.0, 3.0)),
    ]);
    let structure = [class(STRUCTURE)];
    let cut = clear_linear(&beam(), &reg, &structure, MIN_LEN, TOL).unwrap();
    assert_eq!(cut.against.len(), 2);
    assert_eq!(cut.cut.kept.len(), 2);
    assert_eq!(cut.cut.dropped.len(), 0);
    let ends: Vec<(f64, f64)> = cut.cut.kept.iter().map(|p| (p.from, p.to)).collect();
    assert!((ends[0].0 - (-9.8 + 0.1 + support::CLEAR)).abs() < 1e-9, "{ends:?}");
    assert!((ends[1].0 - (1.0 + support::CLEAR)).abs() < 1e-9);
    let both = [class(STRUCTURE), class(FIXTURE)];
    let cut_both = clear_linear(&beam(), &reg, &both, MIN_LEN, TOL).unwrap();
    assert_eq!(cut_both.cut.kept.len(), 3);
    let whole = Solid::Block(beam());
    assert_eq!(
        violations(&whole, &owner("beam"), &reg, &structure, TOL).unwrap().len(),
        2
    );
    for p in &cut.cut.kept {
        let piece = Solid::Block(p.block);
        assert!(
            violations(&piece, &owner("beam"), &reg, &structure, TOL)
                .unwrap()
                .is_empty()
        );
    }
}

#[test]
fn a_short_piece_is_dropped_and_reported() {
    let reg = registry(vec![keep_out(
        "col",
        STRUCTURE,
        Vec3::new(9.0, 0.0, 5.0),
        Vec3::new(1.0, 2.0, 2.0),
    )]);
    let cut = clear_linear(&beam(), &reg, &[class(STRUCTURE)], MIN_LEN, TOL).unwrap();
    assert_eq!(cut.cut.kept.len(), 1);
    assert_eq!(cut.cut.dropped.len(), 1);
    assert!(cut.cut.dropped[0].to - cut.cut.dropped[0].from < MIN_LEN);
}

#[test]
fn a_panel_is_cut_around_a_column_and_its_pieces_clear() {
    let square = [
        Vec2::new(-10.0, -10.0),
        Vec2::new(10.0, -10.0),
        Vec2::new(10.0, 10.0),
        Vec2::new(-10.0, 10.0),
    ];
    let panel = Panel::new(Frame::IDENTITY.moved_to(Vec3::new(0.0, 0.0, 5.0)), &square, 0.5).unwrap();
    let reg = registry(vec![
        keep_out("lamp", FIXTURE, Vec3::new(5.0, 5.0, 5.0), Vec3::new(1.0, 1.0, 1.0)),
        keep_out("col", STRUCTURE, Vec3::new(0.0, 0.0, 5.0), Vec3::new(2.0, 2.0, 20.0)),
    ]);
    let structure = [class(STRUCTURE)];
    let cut = clear_panel(&panel, &reg, &structure, MIN_AREA, TOL).unwrap();
    assert_eq!(cut.against.len(), 1);
    assert_eq!(cut.cut.footprints.len(), 1);
    let hit = cut.against[cut.cut.footprints[0].keepout];
    assert_eq!(hit.keep_out.owner(), &owner("col"));
    assert!(cut.cut.kept.len() >= 2);
    for piece in &cut.cut.kept {
        let solid = panel.piece_solid(&piece.polygon).unwrap();
        assert!(
            violations(&solid, &owner("deck"), &reg, &structure, TOL)
                .unwrap()
                .is_empty()
        );
    }
    let whole = panel.piece_solid(panel.polygon()).unwrap();
    assert_eq!(
        violations(&whole, &owner("deck"), &reg, &structure, TOL).unwrap().len(),
        1
    );
}

#[test]
fn first_clear_takes_the_first_candidate_clear_of_the_classes_asked() {
    let rod = Capsule::new(Vec3::new(0.0, 0.0, 0.0), Vec3::new(0.0, 0.0, 10.0), 0.5).unwrap();
    let reg = registry(vec![
        round_keep_out("rod", Solid::Capsule(rod)),
        keep_out("lamp", FIXTURE, Vec3::new(4.0, 0.0, 5.0), Vec3::new(1.0, 1.0, 1.0)),
    ]);
    let reach = 0.5 + support::CLEAR;
    let candidates = vec![
        block(Vec3::new(0.0, 0.0, 5.0), Vec3::new(1.0, 1.0, 1.0)),
        // In the capsule's bounding box but clear of the capsule: an exact test keeps it.
        block(Vec3::new(reach, reach, 5.0), Vec3::new(0.4, 0.4, 1.0)),
        block(Vec3::new(4.0, 0.0, 5.0), Vec3::new(1.0, 1.0, 1.0)),
    ];
    let structure = [class(STRUCTURE)];
    assert_eq!(first_clear(&candidates, &reg, &structure, TOL).unwrap(), Some(1));
    let picked = &candidates[1];
    assert!(
        violations(picked, &owner("seat"), &reg, &structure, TOL)
            .unwrap()
            .is_empty()
    );
    let both = [class(STRUCTURE), class(FIXTURE)];
    assert_eq!(first_clear(&candidates[..1], &reg, &both, TOL).unwrap(), None);
    assert_eq!(
        first_clear(&[candidates[0].clone(), candidates[2].clone()], &reg, &both, TOL).unwrap(),
        None
    );
    assert_eq!(
        first_clear(&[candidates[2].clone()], &reg, &structure, TOL).unwrap(),
        Some(0)
    );
}

#[test]
fn touching_within_the_tolerance_is_not_a_clash() {
    let a = block(Vec3::ZERO, Vec3::new(2.0, 2.0, 2.0));
    let flush = block(Vec3::new(2.0, 0.0, 0.0), Vec3::new(2.0, 2.0, 2.0));
    let shallow = block(Vec3::new(2.0 - TOL / 2.0, 0.0, 0.0), Vec3::new(2.0, 2.0, 2.0));
    let deep = block(Vec3::new(1.5, 0.0, 0.0), Vec3::new(2.0, 2.0, 2.0));
    assert!(!clash(&a, &flush, TOL).unwrap());
    assert!(!clash(&a, &shallow, TOL).unwrap());
    assert!(clash(&a, &deep, TOL).unwrap());
    let ball = Solid::Ball(Ball::new(Vec3::new(2.0, 0.0, 0.0), 1.0).unwrap());
    let near_ball = Solid::Ball(Ball::new(Vec3::new(2.0 - TOL / 2.0, 0.0, 0.0), 1.0).unwrap());
    assert!(!clash(&a, &ball, TOL).unwrap());
    assert!(!clash(&a, &near_ball, TOL).unwrap());
    let cylinder =
        Solid::Cylinder(Cylinder::new(Frame::IDENTITY.moved_to(Vec3::new(1.5, 0.0, 0.0)), 2.0, 0.5).unwrap());
    assert!(clash(&a, &cylinder, TOL).unwrap());
}

#[test]
fn violations_skip_the_solids_own_element_and_say_how_deep() {
    let reg = registry(vec![
        keep_out("self", STRUCTURE, Vec3::ZERO, Vec3::new(2.0, 2.0, 2.0)),
        keep_out("other", STRUCTURE, Vec3::new(1.0, 0.0, 0.0), Vec3::new(2.0, 2.0, 2.0)),
    ]);
    let solid = block(Vec3::ZERO, Vec3::new(1.0, 1.0, 1.0));
    let found = violations(&solid, &owner("self"), &reg, &[class(STRUCTURE)], TOL).unwrap();
    assert_eq!(found.len(), 1);
    assert_eq!(found[0].keep_out.owner(), &owner("other"));
    assert_eq!(found[0].keep_out.clearance().name(), support::CLEAR_NAME);
    match found[0].proximity {
        Proximity::Overlapping(p) => {
            assert!(p.exact);
            assert!((p.depth - (0.5 + support::CLEAR)).abs() < 1e-9, "{}", p.depth);
        }
        Proximity::Apart(_) => panic!("a violation that is apart"),
    }
}

#[test]
fn errors_are_typed() {
    let reg = registry(Vec::new());
    let solid = block(Vec3::ZERO, Vec3::new(1.0, 1.0, 1.0));
    let none: [keepout::KeepOutClass; 0] = [];
    let structure = [class(STRUCTURE)];
    assert!(matches!(
        first_clear(&[], &reg, &none, TOL),
        Err(KeepOutError::NoClasses { .. })
    ));
    assert!(matches!(
        first_clear(&[], &reg, &structure, -TOL),
        Err(KeepOutError::Geom(_))
    ));
    assert!(matches!(
        violations(&solid, &owner("x"), &reg, &none, TOL),
        Err(KeepOutError::NoClasses { .. })
    ));
    assert!(matches!(
        violations(&solid, &owner("x"), &reg, &structure, f64::NAN),
        Err(KeepOutError::Geom(_))
    ));
    assert!(matches!(
        clear_linear(&beam(), &reg, &none, MIN_LEN, TOL),
        Err(KeepOutError::NoClasses { .. })
    ));
    assert!(matches!(
        clear_linear(&beam(), &reg, &structure, -1.0, TOL),
        Err(KeepOutError::Geom(_))
    ));
    assert!(matches!(clash(&solid, &solid, -1.0), Err(KeepOutError::Geom(_))));
}

/// A random turned block or capsule keep-out near the x axis.
fn random_keep_out(rng: &mut Lcg, n: usize) -> KeepOut {
    let c = Vec3::new(rng.range(-9.0, 9.0), rng.range(-1.5, 1.5), rng.range(3.5, 6.5));
    let raw = if n % 3 == 2 {
        let d = Vec3::new(rng.range(-1.0, 1.0), rng.range(-1.0, 1.0), rng.range(-1.0, 1.0)) * 2.0;
        Solid::Capsule(Capsule::new(c - d, c + d, rng.range(0.1, 0.6)).unwrap())
    } else {
        let rotation = Mat3::rotation_z(rng.range(0.0, 6.3)) * Mat3::rotation_x(rng.range(0.0, 6.3));
        let size = Vec3::new(rng.range(0.2, 2.0), rng.range(0.2, 2.0), rng.range(0.2, 2.0));
        Solid::Block(Block::new(Frame { position: c, rotation }, size).unwrap())
    };
    KeepOut::inflated(owner(&format!("k{n}")), class(STRUCTURE), &raw, clearance()).unwrap()
}

#[test]
fn random_members_kept_pieces_never_violate() {
    let mut rng = Lcg(SEED);
    let structure = [class(STRUCTURE)];
    for case in 0..CASES {
        let list: Vec<KeepOut> = (0..KEEP_OUTS).map(|n| random_keep_out(&mut rng, n)).collect();
        let reg = registry(list.clone());
        let a = Vec3::new(-10.0, rng.range(-1.0, 1.0), rng.range(4.0, 6.0));
        let b = Vec3::new(10.0, rng.range(-1.0, 1.0), rng.range(4.0, 6.0));
        let member = Block::member(a, b, rng.range(0.2, 1.0), rng.range(0.2, 1.0)).unwrap();
        let whole = Solid::Block(member);
        let from_reg = violations(&whole, &owner("member"), &reg, &structure, TOL).unwrap();
        let from_list = violations(&whole, &owner("member"), list.as_slice(), &structure, TOL).unwrap();
        assert_eq!(from_reg.len(), from_list.len(), "case {case}");
        for (r, l) in from_reg.iter().zip(&from_list) {
            assert_eq!(
                (r.keep_out, r.index, r.proximity),
                (l.keep_out, l.index, l.proximity),
                "case {case}"
            );
        }
        let cut = clear_linear(&member, &reg, &structure, MIN_LEN, TOL).unwrap();
        for p in &cut.cut.kept {
            let found = violations(&Solid::Block(p.block), &owner("member"), &reg, &structure, TOL).unwrap();
            assert!(
                found.is_empty(),
                "case {case}: piece {:?} violates {:?}",
                (p.from, p.to),
                found
            );
        }
    }
}
