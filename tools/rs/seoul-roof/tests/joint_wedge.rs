//! The joint module's rib wedges, station caps and mitres on hand-built run frames, the bar as the plan holds it, and
//! the pad choice against keep-outs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::{Milli, Vec3};
use keepout::{Clearance, KeepOut};
use seoul_core::consts::RoofDims;
use seoul_core::rows::names::FINISH_PALETTE;
use seoul_core::rows::{Finish, Flags, Part, Ref, Shape as RowShape};
use seoul_roof::joint::clear::PadClear;
use seoul_roof::joint::corner::caps;
use seoul_roof::joint::corner::corner;
use seoul_roof::joint::mitre::{Shape, closers, first_way, pad_ways};
use seoul_roof::joint::turn::{TurnPiece, backs};
use seoul_roof::joint::wedge::{FillStop, Piece, RunFrame, fill_wedge, mitre, piece_bar, station_caps, written};
use seoul_roof::joint::{Bar, Fill, Section};
use seoul_roof::names::keepout::{CONTACT, LATTICE, NODE, class};
use seoul_roof::names::rows::family::FIRST;
use seoul_roof::ribs::RibKey;
use seoul_roof::ribs::parts::rib_id;
use support::{UP, dir, near, rib, rules};

/// The design's parity tolerance (`docs/detail-notes/62/rust-roof.md` section 9: values within 1e-9).
const PARITY: f64 = 1e-9;
/// A chord's length in these tests.
const LEN: f64 = 10.0;

/// A run frame from `o` along plan direction `t`, rolled by `roll` degrees about it.
fn frame(o: Vec3, t: Vec3, roll: f64) -> RunFrame {
    let (s, c) = roll.to_radians().sin_cos();
    let flat_b = t.cross(UP);
    let up = UP * c - flat_b * s;
    RunFrame {
        o,
        t,
        up,
        b: t.cross(up),
        length: LEN,
    }
}

fn identity(s: &Shape) -> seoul_roof::joint::Result<Bar> {
    Ok(s.bar())
}

#[test]
fn fill_wedge_across_and_up() {
    let sec = rib();
    let f = frame(Vec3::ZERO, dir(0.0), 0.0);
    let fill = sec.w / 2.0;
    let across = FillStop {
        s: 2.0,
        across: true,
        far: sec.w / 2.0,
        fill,
    };
    let w = fill_wedge(&f, sec, &across, true);
    assert!(
        near(w.ey, f.b * -1.0, PARITY),
        "the leg runs from the lagging side across"
    );
    assert!(near(w.c, Vec3::new(2.0 + fill / 2.0, 0.0, -sec.h / 2.0), PARITY));
    assert_eq!(w.size, [sec.h, fill, sec.w]);
    assert!(near(w.ex, w.ey.cross(f.t * -1.0), PARITY));
    let up = FillStop {
        across: false,
        far: sec.h,
        ..across
    };
    let w = fill_wedge(&f, sec, &up, false);
    assert!(near(w.ey, UP, PARITY), "the leg runs up from the underside");
    assert!(near(w.c, Vec3::new(2.0 - fill / 2.0, 0.0, -sec.h / 2.0), PARITY));
    assert_eq!(w.size, [sec.w, fill, sec.h]);
}

#[test]
fn caps_on_a_snapped_turn_stand_at_the_mean() {
    let (sec, r) = (rib(), rules());
    let f1 = frame(Vec3::new(-LEN, 0.0, 0.0), dir(0.0), 0.0);
    let f2 = frame(Vec3::ZERO, dir(0.0), 0.0);
    let p1 = Piece {
        f: f1,
        lo: 0.0,
        hi: LEN - 0.3,
    };
    let p2 = Piece {
        f: f2,
        lo: 0.1,
        hi: LEN,
    };
    let got = station_caps(Some(p1), Some(p2), sec, &r, identity).unwrap();
    assert!(got.caps.is_empty() && got.no_room == 0);
    let (a, b) = (got.pieces.0.unwrap(), got.pieces.1.unwrap());
    assert!((LEN - a.hi - b.lo).abs() <= PARITY, "both ends stand the mean back");
    assert!((b.lo - (0.3 + 0.1) / 2.0).abs() <= PARITY);
    let none = station_caps(None, Some(p2), sec, &r, identity).unwrap();
    assert_eq!(none.pieces, (None, Some(p2)));
}

/// A turn of 50 degrees in plan whose first piece is rolled 50 degrees about its run, the two centre lines crossing at
/// the origin, each piece drawn back through I.
fn rolled_turn(sec: Section) -> (Piece, Piece) {
    // The two centre lines cross at the origin: each frame's top centre stands half the depth over it along its up.
    let lift = |f: RunFrame, s: f64| RunFrame {
        o: f.o - f.t * s + f.up * (sec.h / 2.0),
        ..f
    };
    let (f1, f2) = (
        lift(frame(Vec3::ZERO, dir(25.0), 50.0), LEN),
        lift(frame(Vec3::ZERO, dir(-25.0), 0.0), 0.0),
    );
    let side = |f: &RunFrame| TurnPiece {
        t: f.t,
        axes: [f.b, f.up],
    };
    let (b1, b2) = backs(&side(&f1), LEN, &side(&f2), LEN, sec).unwrap();
    let p1 = Piece {
        f: f1,
        lo: 0.0,
        hi: LEN - b1,
    };
    let p2 = Piece { f: f2, lo: b2, hi: LEN };
    (p1, p2)
}

#[test]
fn pads_close_a_rolled_turn() {
    let (sec, r) = (rib(), rules());
    let (p1, p2) = rolled_turn(sec);
    let got = station_caps(Some(p1), Some(p2), sec, &r, identity).unwrap();
    let (a, b) = (got.pieces.0.unwrap(), got.pieces.1.unwrap());
    let (mw, nw) = (piece_bar(&a, sec), piece_bar(&b, sec));
    let held: Vec<Bar> = got.caps.iter().map(Shape::bar).collect();
    let (m, n) = (piece_bar(&p1, sec), piece_bar(&p2, sec));
    let laid = closers(&m, &n, &r, Some((&mw, &nw)), &held, first_way).unwrap();
    assert!(laid.len() > 1, "the rolled turn takes a pad beside its mitre wedge");
    let mut fills: Vec<Fill> = held.iter().map(|b| Fill::block(*b)).collect();
    fills.extend(laid.iter().map(|s| Fill::wedge(s.bar())));
    for (x, y) in [(&mw, &nw), (&nw, &mw)] {
        if let Some(g) = corner(x, y, r.tol, r.section).unwrap() {
            assert!(g.gap(&fills).unwrap() <= r.tol, "the closers close the gate's gap");
        }
    }
    let owner = rib_id(RibKey {
        lobe: 0,
        family: FIRST,
        index: 0,
    })
    .unwrap();
    let (node, lattice) = (class(NODE).unwrap(), class(LATTICE).unwrap());
    let classes = [node.clone()];
    let mut parts = vec![mw, nw];
    parts.extend(held.iter().copied());
    let empty: Vec<KeepOut> = Vec::new();
    let clear = PadClear::new(
        empty.as_slice(),
        &classes,
        r.tol,
        owner.clone(),
        lattice.clone(),
        &parts,
    )
    .unwrap();
    let chosen = closers(&m, &n, &r, Some((&mw, &nw)), &held, |c, l| clear.choose(c, l)).unwrap();
    assert_eq!(
        chosen.len(),
        laid.len(),
        "nothing in the way: each pad takes a clear way"
    );
    let pad = laid[1];
    let contact = Clearance::new(CONTACT, 0.0).unwrap();
    let source = vec![KeepOut::inflated(owner.clone(), node, &pad.block_solid().unwrap(), contact).unwrap()];
    let blocked = PadClear::new(source.as_slice(), &classes, r.tol, owner, lattice, &parts).unwrap();
    let moved = closers(&m, &n, &r, Some((&mw, &nw)), &held, |c, l| blocked.choose(c, l)).unwrap();
    assert_ne!(
        moved.get(1),
        Some(&pad),
        "a node in the first way moves the pad to a later way or leaves it out"
    );
}

#[test]
fn caps_draw_a_poking_end_back() {
    let (sec, r) = (rib(), rules());
    let (p1, p2) = rolled_turn(sec);
    let m = piece_bar(&p1, sec);
    let n = piece_bar(&p2, sec);
    let (c1, c2) = caps(&m, &n, r.tol, r.section).unwrap();
    assert!(
        c1 > 0.0,
        "through I, the rolled piece reaching further across pokes past the other's outer face"
    );
    assert_eq!(c2, 0.0);
    let got = station_caps(Some(p1), Some(p2), sec, &r, identity).unwrap();
    assert_eq!(
        got.caps.len() + got.no_room,
        usize::from(c1 > 0.0) + usize::from(c2 > 0.0)
    );
    let (a, b) = (got.pieces.0.unwrap(), got.pieces.1.unwrap());
    for (cap, (was, now)) in got.caps.iter().zip([(p1.hi, a.hi), (p2.lo, b.lo)]) {
        assert!(
            (cap.size[0] - (was - now).abs()).abs() <= PARITY,
            "the cap fills the length drawn back"
        );
    }
    let again = caps(&piece_bar(&a, sec), &piece_bar(&b, sec), r.tol, r.section).unwrap();
    assert_eq!(again, (0.0, 0.0), "drawn back, neither end pokes");
    let laid = mitre(
        (Some(p1), Some(p2)),
        (Some(a), Some(b)),
        &got.caps,
        sec,
        &r,
        identity,
        first_way,
    )
    .unwrap();
    let held: Vec<Bar> = got.caps.iter().map(Shape::bar).collect();
    let direct = closers(
        &m,
        &n,
        &r,
        Some((&piece_bar(&a, sec), &piece_bar(&b, sec))),
        &held,
        first_way,
    )
    .unwrap();
    assert_eq!(laid, direct);
}

#[test]
fn written_is_the_row_on_the_lattice() {
    let sec = rib();
    let f = frame(Vec3::new(1.0, 2.0, 3.0), dir(0.0), 0.0);
    let pc = Piece { f, lo: 0.0, hi: LEN };
    let exact = piece_bar(&pc, sec);
    let held = written(&seoul_roof::joint::wedge::piece_shape(&pc, sec)).unwrap();
    assert!(near(held.c, exact.c, PARITY));
    for (a, b) in held.axes.iter().zip(exact.axes) {
        assert!(near(*a, b, PARITY));
    }
    let m = |v: f64| Milli::from_f64(v).unwrap();
    let part = Part {
        shape: RowShape::Box,
        centre: [m(exact.c.x), m(exact.c.y), m(exact.c.z)],
        size: [m(LEN), m(sec.w), m(sec.h)],
        angles: [m(0.0); 3],
        finish: Finish::parse(&format!("{FINISH_PALETTE}{}", RoofDims::OAK)).unwrap(),
        meta: 0,
        flags: Flags::default(),
        model: Ref::None,
    };
    let read = Bar::from_part(&part).unwrap();
    assert!(near(read.c, exact.c, PARITY));
    assert_eq!(read.size, held.size);
    for (a, b) in read.axes.iter().zip(exact.axes) {
        assert!(near(*a, b, PARITY), "the row read back runs as the piece");
    }
    let wedge_part = Part {
        shape: RowShape::Wedge,
        ..part
    };
    assert!(Bar::from_part(&wedge_part).is_err());
}

#[test]
fn pad_clear_takes_the_first_way_clear() {
    let (sec, r) = (rib(), rules());
    let f = frame(Vec3::new(-LEN / 2.0, 0.0, sec.h / 2.0), dir(0.0), 0.0);
    let b = piece_bar(&Piece { f, lo: 0.0, hi: LEN }, sec);
    let p = Vec3::new(1.0, 0.0, sec.h / 2.0 + sec.w / 4.0);
    let ways = pad_ways(&b, p, r.pad_size, r.tol).unwrap();
    let owner = rib_id(RibKey {
        lobe: 0,
        family: FIRST,
        index: 0,
    })
    .unwrap();
    let node = class(NODE).unwrap();
    let lattice = class(LATTICE).unwrap();
    let contact = Clearance::new(CONTACT, 0.0).unwrap();
    let block = ways[0].bar().block().unwrap();
    let source = vec![KeepOut::inflated(owner.clone(), node.clone(), &block, contact).unwrap()];
    let classes = [node];
    let chooser = PadClear::new(source.as_slice(), &classes, r.tol, owner, lattice, &[b]).unwrap();
    assert_eq!(
        chooser.choose(&ways, &[]).unwrap(),
        Some(1),
        "way 0 meets a node, way 1 runs clear"
    );
    assert_eq!(chooser.choose(&ways[..1], &[]).unwrap(), None);
    assert_eq!(
        chooser.choose(&ways[1..2], &[ways[1]]).unwrap(),
        None,
        "a laid closer is the turn's own part"
    );
}
