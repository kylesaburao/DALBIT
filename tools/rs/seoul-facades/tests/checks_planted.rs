//! The Towers checks (`seoul_facades::checks`): a planted clash per blocking check fires and its clean twin passes, on
//! synthetic rows, and each check id resolves in the tier table.
//!
//! Run: `cargo test -p seoul-facades --test checks_planted` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use checks::{Outcome, PASS_EXIT, TierTable};
use geom::{Vec2, Vec3};
use kit::Kit;
use seoul_core::facts::rig::{RigEnvelope, RigRole};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{Fixture, HousedRange, ZRange};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::checks::envelope::{RoofSeat, clear_stadium_envelope};
use seoul_facades::checks::grid::{Area, Level, Surface, Walk};
use seoul_facades::checks::lift_paths::{LiftStop, lift_paths};
use seoul_facades::checks::{
    TIER_TABLE, Values, check_id,
    coplanar::{COUNT_TEXTURED_SAME_FINISH, INVISIBLE, Looks, coplanar},
    guards::guards,
    junction::junction_roofed,
    report,
    study_map::study_map,
    walks::walks,
};
use seoul_facades::keep::peers::{PeerPages, Ring};
use seoul_facades::keep::{Inputs, Junction, reserve};
use seoul_facades::lower::{Family, Gap, MapOutcome, MapReport, PartRow};
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, check};
use seoul_facades::study::park::site;
use seoul_facades::study::{PieceTag, Tower};

fn repo() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn values() -> Values {
    Values::load(&Kit::load(&repo()).unwrap()).unwrap()
}

fn tag(call: u32) -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call,
    }
}

fn row(call: u32, centre: [f64; 3], size: [f64; 3]) -> PartRow {
    PartRow {
        shape: Shape::Box,
        centre: Vec3::new(centre[0], centre[1], centre[2]),
        size: Vec3::new(size[0], size[1], size[2]),
        angles: [0.0; 3],
        finish: FinishKey::parse("P:Hood").unwrap(),
        tag: tag(call),
    }
}

fn elem(tower: TowerKey, b: u32) -> ElementId {
    ElementId::new(tower, ElementKind::Slice, b, 0, 0)
}

fn square(c: Vec2, half: f64) -> Vec<Vec2> {
    vec![
        Vec2::new(c.x - half, c.y - half),
        Vec2::new(c.x + half, c.y - half),
        Vec2::new(c.x + half, c.y + half),
        Vec2::new(c.x - half, c.y + half),
    ]
}

fn passed(out: &[Outcome]) -> bool {
    !out.is_empty() && out.iter().all(|o| o.passed)
}

/// Every Towers check resolves in the tier table (listed, or the default; none retired), and a planted failure is a
/// failing outcome in the report.
#[test]
fn every_towers_check_has_a_tier_and_a_failure_is_reported() {
    let table = TierTable::load(&repo().join(TIER_TABLE)).unwrap();
    for id in [
        check::CLEAR_STADIUM_ENVELOPE,
        check::STUDY_MAP,
        check::JUNCTION_ROOFED,
        check::LIFT_PATHS,
        check::COPLANAR,
        check::WALKS,
        check::GUARDS,
    ] {
        assert!(table.tier_of(&check_id(id).unwrap()).is_ok(), "{id}");
    }
    let models = BTreeSet::from(["Workspace.A.LiftLobby".to_owned()]);
    let stop = |path| LiftStop {
        tower: TowerKey::Gust,
        stop: "Lobby",
        path,
    };
    let good = lift_paths(&[stop("Workspace.A.LiftLobby")], &models).unwrap();
    assert!(passed(&good));
    assert_eq!(report(&table, good).unwrap().exit_code(), PASS_EXIT);
    let bad = lift_paths(&[stop("Workspace.B.LiftLobby")], &models).unwrap();
    assert!(!bad[0].passed);
    let counts = report(&table, bad).unwrap().counts();
    assert_eq!(counts.blocking_fail + counts.warn, 1);
}

/// The stadium envelope's roof part: a row flush against a Roof row's side passes (where a piece cut against the
/// roof's keep-out ends); its twin a stud into the Roof row fails.
#[test]
fn clear_stadium_envelope_roof_part() {
    let set = values().coplanar_set;
    let roof = row(9, [100.0, 0.0, 50.0], [10.0, 10.0, 10.0]);
    let peers = PeerPages {
        roof: vec![seoul_facades::checks::row_solid(&roof).unwrap()],
        drum_top: 10.0,
        rings: Vec::new(),
        fixtures: Vec::new(),
        joint_heads: BTreeMap::new(),
    };
    let drum = square(Vec2::new(0.0, 0.0), 30.0);
    let keep = reserve(
        &peers,
        &Inputs {
            drum: &drum,
            ..Inputs::default()
        },
    )
    .unwrap();
    let none = BTreeSet::new();
    let seat = RoofSeat {
        elements: &none,
        band_top: 0.0,
    };
    let g = elem(TowerKey::Gust, 0);
    let run = |r: PartRow| {
        let rows = [r];
        clear_stadium_envelope(&[(g, &rows[..])], &keep, seat, set).unwrap()
    };
    let flush = run(row(0, [94.0, 0.0, 50.0], [2.0, 2.0, 2.0]));
    assert!(passed(&flush), "{flush:?}");
    assert!(!passed(&run(row(0, [95.0, 0.0, 50.0], [2.0, 2.0, 2.0]))));
}

/// The stadium envelope's rig part on synthetic solids: a row inside a ring's RING_CLEAR, near a fixture, or near an
/// envelope fails; its twin clear of them, but near enough to be measured, passes; a housed range counts only against another tower; a roof seat row
/// under the band is exempt.
#[test]
fn clear_stadium_envelope_rig_part() {
    let set = values().coplanar_set;
    let root = Vec2::new(0.0, 0.0);
    let peers = PeerPages {
        roof: Vec::new(),
        drum_top: 10.0,
        rings: vec![Ring {
            id: "ring".into(),
            centre: root,
            inner_r: 40.0,
            outer_r: 50.0,
            z_min: 100.0,
            z_max: 105.0,
            segments: 24,
        }],
        fixtures: vec![Fixture {
            id: "fixture".into(),
            position: Vec3::new(300.0, 0.0, 50.0),
            size: Vec3::new(2.0, 2.0, 2.0),
        }],
        joint_heads: BTreeMap::new(),
    };
    let drum = square(root, 30.0);
    let column = RigEnvelope {
        id: "column".into(),
        role: RigRole::Column,
        c: Vec3::new(-300.0, 0.0, 50.0),
        s: Vec3::new(10.0, 10.0, 100.0),
        yaw: 0.0,
        exposed: None,
    };
    let housed = [(
        TowerKey::Gust,
        HousedRange {
            column: "column".into(),
            ranges: vec![ZRange { z0: 50.0, z1: 100.0 }],
        },
    )];
    let inputs = Inputs {
        drum: &drum,
        envelopes: std::slice::from_ref(&column),
        housed: &housed,
        ..Inputs::default()
    };
    let keep = reserve(&peers, &inputs).unwrap();
    let none = BTreeSet::new();
    let seat = RoofSeat {
        elements: &none,
        band_top: 0.0,
    };
    let run = |e: ElementId, r: PartRow| {
        let rows = [r];
        clear_stadium_envelope(&[(e, &rows[..])], &keep, seat, set).unwrap()
    };
    let g = elem(TowerKey::Gust, 0);
    // Over the ring at 110 (5 over its top, under RING_CLEAR), and its twin at the ring's height in its middle (39
    // from its inner face).
    assert!(!passed(&run(g, row(0, [45.0, 0.0, 111.0], [2.0, 2.0, 2.0]))));
    let twin = run(g, row(0, [0.0, 0.0, 102.0], [2.0, 2.0, 2.0]));
    assert!(passed(&twin), "{twin:?}");
    // Beside the fixture's ball, and its twin.
    assert!(!passed(&run(g, row(1, [305.0, 0.0, 50.0], [2.0, 2.0, 2.0]))));
    assert!(passed(&run(g, row(1, [318.0, 0.0, 50.0], [2.0, 2.0, 2.0]))));
    // Beside the column under its housed range (any tower counts), and its twin.
    assert!(!passed(&run(g, row(2, [-290.0, 0.0, 20.0], [2.0, 2.0, 2.0]))));
    assert!(passed(&run(g, row(2, [-282.0, 0.0, 20.0], [2.0, 2.0, 2.0]))));
    // In the housed range: GUST's own row passes, NEEDLE's fails.
    assert!(passed(&run(g, row(3, [-290.0, 0.0, 70.0], [2.0, 2.0, 2.0]))));
    let n = elem(TowerKey::Needle, 0);
    assert!(!passed(&run(n, row(3, [-290.0, 0.0, 70.0], [2.0, 2.0, 2.0]))));
    // Inside the drum under its top fails; a roof seat row there under the band is exempt.
    let inside = row(4, [0.0, 0.0, 5.0], [2.0, 2.0, 2.0]);
    assert!(!passed(&run(g, inside.clone())));
    let seats = BTreeSet::from([g]);
    let rows = [inside];
    let exempt = clear_stadium_envelope(
        &[(g, &rows[..])],
        &keep,
        RoofSeat {
            elements: &seats,
            band_top: 8.0,
        },
        set,
    )
    .unwrap();
    assert!(passed(&exempt));
}

/// Study map: an empty tower maps; a report claiming a piece stage 1 never drew doesn't.
#[test]
fn study_map_counts_every_piece() {
    let t = Tower::default();
    let mut rep = MapReport::new(TowerKey::Gust);
    assert!(study_map(&t, &[], &rep).unwrap().passed);
    rep.add(Family::Box, MapOutcome::Rows, 1, 1, Gap::default(), tag(0));
    assert!(!study_map(&t, &[], &rep).unwrap().passed);
}

/// Junction: a roof over the whole footprint passes; a roof over half of it fails.
#[test]
fn junction_roofed_needs_the_whole_footprint_covered() {
    let tol = values().joint_tol;
    let j = Junction {
        outline: square(Vec2::new(0.0, 0.0), 10.0),
        z0: 2000.0,
        z1: 2092.0,
        growth: Vec::new(),
    };
    let g = elem(TowerKey::Gust, 2);
    let whole = [row(0, [0.0, 0.0, 2093.0], [24.0, 24.0, 2.0])];
    assert!(
        junction_roofed(&j, TowerKey::Gust, &[(g, &whole[..])], tol)
            .unwrap()
            .passed
    );
    let half = [row(0, [6.0, 0.0, 2093.0], [12.0, 24.0, 2.0])];
    assert!(
        !junction_roofed(&j, TowerKey::Gust, &[(g, &half[..])], tol)
            .unwrap()
            .passed
    );
    // Another tower's roof doesn't count.
    let other = [(elem(TowerKey::Needle, 0), &whole[..])];
    assert!(!junction_roofed(&j, TowerKey::Gust, &other, tol).unwrap().passed);
}

/// `towers.coplanar` over two boxes, the first in `fa`, the second in `fb`, whose top faces share a plane and overlap
/// when `flush` (else set a stud off on every axis), with `textured_same` for the switch.
fn coplanar_pair(fa: &str, fb: &str, flush: bool, textured_same: bool) -> Vec<Outcome> {
    let tol = values().coplanar_tol;
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let (a, b) = (elem(TowerKey::Gust, 0), elem(TowerKey::Gust, 1));
    let finished = |mut r: PartRow, f: &str| {
        r.finish = FinishKey::parse(f).unwrap();
        r
    };
    let lower = [finished(row(0, [0.0, 0.0, 0.0], [4.0, 4.0, 2.0]), fa)];
    let at = if flush { [1.0, 0.0, 0.0] } else { [1.0, 1.0, 1.0] };
    let other = [finished(row(1, at, [4.0, 4.0, 2.0]), fb)];
    coplanar(&[(a, &lower[..]), (b, &other[..])], tol, &look, textured_same).unwrap()
}

/// A failing line between the two elements.
fn fired(out: &[Outcome]) -> bool {
    out.iter().any(|o| !o.passed && o.partner.is_some())
}

/// Coplanar: two boxes of differing looks (SmoothPlastic black, walnut Wood) whose top faces share a plane and
/// overlap fail, whatever the switch; their twin set a stud off on every axis passes. Catches a check that stops
/// counting the pairs a player sees flicker.
#[test]
fn coplanar_overlapping_faces_of_differing_looks_fire() {
    for textured_same in [false, true] {
        assert!(fired(&coplanar_pair("P:Hood", "P:Walnut", true, textured_same)));
        assert!(passed(&coplanar_pair("P:Hood", "P:Walnut", false, textured_same)));
    }
}

/// Coplanar: one plain look's pair (SmoothPlastic) never counts, whatever the switch. Catches a check that fails a
/// pair no player can see.
#[test]
fn coplanar_one_plain_look_never_counts() {
    for textured_same in [false, true] {
        assert!(passed(&coplanar_pair("P:Hood", "P:Hood", true, textured_same)));
    }
}

/// Coplanar: one textured look's pair (Concrete) counts only with `COUNT_TEXTURED_SAME_FINISH`'s switch on, and the
/// switch is off. Catches the switch being ignored either way, or turned back on.
#[test]
fn coplanar_one_textured_look_counts_by_the_switch() {
    assert!(fired(&coplanar_pair("P:Concrete", "P:Concrete", true, true)));
    assert!(passed(&coplanar_pair("P:Concrete", "P:Concrete", true, false)));
    const { assert!(!COUNT_TEXTURED_SAME_FINISH) };
}

/// Coplanar: a pair with a fully transparent look (`P:Invisible`, Transparency [`INVISIBLE`]) never counts, in either
/// order and whatever the switch, while a part-transparent glass (`P:Glass`) against another look still does. Catches
/// a check that fails a pair no player can see, or one that drops every see-through pair.
#[test]
fn coplanar_an_invisible_look_never_counts() {
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    assert!(
        looks
            .look(&FinishKey::parse("P:Invisible").unwrap())
            .unwrap()
            .transparency
            >= INVISIBLE
    );
    for textured_same in [false, true] {
        assert!(passed(&coplanar_pair("P:Invisible", "P:Walnut", true, textured_same)));
        assert!(passed(&coplanar_pair("P:Walnut", "P:Invisible", true, textured_same)));
        assert!(fired(&coplanar_pair("P:Glass", "P:Walnut", true, textured_same)));
    }
}

/// Coplanar: two boxes of differing looks touching back to back, the upper's foot on the lower's top over the whole of
/// it, never count, whichever is listed first; the same two with their tops in one plane do. Catches a predicate that
/// pairs faces up to sign, failing a foot standing on what it stands on (the director's ruling on brief 64 item 28).
#[test]
fn coplanar_back_to_back_faces_never_count() {
    let tol = values().coplanar_tol;
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let (a, b) = (elem(TowerKey::Gust, 0), elem(TowerKey::Gust, 1));
    let finished = |mut r: PartRow, f: &str| {
        r.finish = FinishKey::parse(f).unwrap();
        r
    };
    let base = [finished(row(0, [0.0, 0.0, 0.0], [4.0, 4.0, 2.0]), "P:Hood")];
    for (z, seen) in [(2.0, false), (0.0, true)] {
        let post = [finished(row(1, [0.0, 0.0, z], [2.0, 2.0, 2.0]), "P:Walnut")];
        for rows in [[(a, &base[..]), (b, &post[..])], [(b, &post[..]), (a, &base[..])]] {
            let out = coplanar(&rows, tol, &look, COUNT_TEXTURED_SAME_FINISH).unwrap();
            assert_eq!(fired(&out), seen, "the post's centre at z {z}");
        }
    }
}

/// `towers.coplanar` over a lawn-sized box (`P:Hood`, tagged as SKY GATE park's bed when `lawn`) and a smaller box
/// (`P:Walnut`) inside its plan whose foot (`up` false) or top (`up` true) lies in the big box's.
fn bed_pair(lawn: bool, up: bool) -> Vec<Outcome> {
    let tol = values().coplanar_tol;
    let kit = Kit::load(&repo()).unwrap();
    let looks = Looks::load(&repo(), &kit).unwrap();
    let look = |key: &FinishKey| looks.look(key);
    let (a, b) = (elem(TowerKey::SkyGate, 0), elem(TowerKey::SkyGate, 1));
    let mut bed = row(0, [0.0, 0.0, 0.0], [4.0, 4.0, 2.0]);
    if lawn {
        bed.tag = PieceTag {
            builder: Builder::Park,
            helper: Helper::Inline,
            site: site::BEDS,
            call: 0,
        };
    }
    let mut plant = row(1, [0.0, 0.0, if up { 0.5 } else { -0.5 }], [2.0, 2.0, 1.0]);
    plant.finish = FinishKey::parse("P:Walnut").unwrap();
    coplanar(
        &[(a, &[bed][..]), (b, &[plant][..])],
        tol,
        &look,
        COUNT_TEXTURED_SAME_FINISH,
    )
    .unwrap()
}

/// Coplanar: a part's foot in a lawn's underside is buried and doesn't count (ruling 2 on brief 64 item 28), while
/// its top in the lawn's top and its foot in the underside of a part that is no lawn do. Catches a buried rule that
/// hides a face a player sees, or one that doesn't hold.
#[test]
fn coplanar_a_foot_in_a_lawns_underside_is_buried() {
    assert!(passed(&bed_pair(true, false)));
    assert!(fired(&bed_pair(true, true)));
    assert!(fired(&bed_pair(false, false)));
}

/// A walk 12 wide from its start to a target at its far end.
fn corridor(obstacles: Vec<Vec<Vec2>>) -> Area {
    Area {
        walks: vec![Walk {
            name: "colonnade".into(),
            outline: vec![
                Vec2::new(0.0, 0.0),
                Vec2::new(60.0, 0.0),
                Vec2::new(60.0, 12.0),
                Vec2::new(0.0, 12.0),
            ],
            level: Level::Flat(12.0),
            width: 12.0,
        }],
        surfaces: vec![Surface {
            outline: square(Vec2::new(30.0, 6.0), 50.0),
            level: 0.0,
        }],
        obstacles,
        start: Vec2::new(6.0, 6.0),
        targets: vec![("far end".into(), Vec2::new(54.0, 6.0))],
    }
}

/// Walks: the clear corridor reaches its target; a planter narrowing it under its width doesn't.
#[test]
fn walks_reach_their_targets_at_width() {
    let v = values();
    let e = elem(TowerKey::Gust, 0);
    assert!(walks(&corridor(Vec::new()), &e, &v).unwrap().passed);
    let planter = square(Vec2::new(30.0, 3.0), 2.0);
    assert!(!walks(&corridor(vec![planter]), &e, &v).unwrap().passed);
}

/// Guards: the corridor 12 over the street with a guard along every edge passes; without its north guard it fails.
#[test]
fn guards_stand_at_every_drop() {
    let v = values();
    let e = elem(TowerKey::Gust, 0);
    let top = 12.0 + v.guard_h;
    let rail = |call, c: [f64; 2], s: [f64; 2]| row(call, [c[0], c[1], (12.0 + top) / 2.0], [s[0], s[1], top - 12.0]);
    let south = rail(0, [30.0, 0.0], [61.0, 0.6]);
    let north = rail(1, [30.0, 12.0], [61.0, 0.6]);
    let west = rail(2, [0.0, 6.0], [0.6, 13.0]);
    let east = rail(3, [60.0, 6.0], [0.6, 13.0]);
    let all = [south.clone(), north, west.clone(), east.clone()];
    assert!(guards(&corridor(Vec::new()), &[(e, &all[..])], &e, &v).unwrap().passed);
    let open = [south, west, east];
    assert!(!guards(&corridor(Vec::new()), &[(e, &open[..])], &e, &v).unwrap().passed);
}
