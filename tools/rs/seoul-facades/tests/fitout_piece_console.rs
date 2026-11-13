//! The shared console with its moon jar (`game::fitout::pieces::console`, the port of `Circulation.luau` `hallConsole`
//! and `moonJar`), with the house values read from Kit, at the house's lobby consoles (`Plan.LOBBY_CONSOLE_D` deep and
//! `Detail.CONSOLE_Z` high; on the upper lobbies as long as `Plan.FIRE_DOOR_MAIN` is wide, on the main lobby from a
//! stud in from `Plan.LOBBY`'s west wall to a stud short of the fire door, as `Circulation.lobbyPieces` sets them):
//! - its makeup: the kick, two end panels, the backing body, a slat per nearest whole slat pitch and the top, all
//!   solid; then the jar's foot ring, ball, neck, lip and mouth, decor, the mouth in its own finish; no light; its
//!   rows' calls counting up from the source's. It fails when a part is lost or added against the house constructors,
//!   a slat count drifts from its rule, or the jar's shapes or flags drift;
//! - its footprint: every part of the console inside its length and depth and under its top, and the jar on the top,
//!   inside the footprint. It fails when a part overhangs the console or the jar floats or sinks;
//! - its turn: turning the frame turns every part about the origin and changes nothing else. It fails when a part is
//!   laid outside the frame's turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_console` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use geom::Vec3;
use kit::{Kit, Value};
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_facades::game::fitout::pieces::{ConsoleFinish, Frame, PieceOut, PieceValues, console};
use seoul_facades::names::{Builder, Helper};
use seoul_facades::study::PieceTag;

/// `Kit.Plan.LOBBY_CONSOLE_D`: the house console's depth.
const CONSOLE_D: [&str; 2] = ["Plan", "LOBBY_CONSOLE_D"];
/// `Kit.Detail.CONSOLE_Z`: its top's height.
const CONSOLE_Z: [&str; 2] = ["Detail", "CONSOLE_Z"];
/// `Kit.Plan.FIRE_DOOR_MAIN`: the fire door's span, which sets the consoles' lengths.
const FIRE_DOOR: [&str; 2] = ["Plan", "FIRE_DOOR_MAIN"];
/// `Kit.Plan.LOBBY`: the lift lobby's rect, whose west wall the main console starts a stud in from.
const LOBBY: [&str; 2] = ["Plan", "LOBBY"];
/// The stud the main lobby's console keeps in from its wall and the fire door (`Circulation.lobbyPieces`, as
/// `render_plan` sets it).
const STUD: f64 = 1.0;
/// The console's parts besides its slats: the kick, two end panels, the backing and the top.
const CARCASS: usize = 5;
/// The jar's parts: foot, ball, neck, lip and mouth.
const JAR: usize = 5;
/// The finishes the console takes (any palette keys).
const KICK: &str = "P:BlackStone";
const TIMBER: &str = "P:Walnut";
const BACKING: &str = "P:Oak";
const TOP: &str = "P:Concrete";
const JAR_KEY: &str = "P:Ceramic";
const MOUTH: &str = "P:Charcoal";
/// Positions agree to this.
const EPS: f64 = 1e-9;

/// The checkout's root.
fn repo() -> std::path::PathBuf {
    std::path::PathBuf::from(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

/// The source tag the console's rows take.
fn source() -> PieceTag {
    PieceTag {
        builder: Builder::Gust,
        helper: Helper::Inline,
        site: 1,
        call: 10,
    }
}

/// The numbers of the list at `path`.
fn numbers(kit: &Kit, path: &[&str]) -> Vec<f64> {
    kit.list(path)
        .unwrap()
        .iter()
        .map(|x| match x {
            Value::Number(n) => *n,
            _ => panic!("a list of numbers"),
        })
        .collect()
}

/// The house values, the house consoles' lengths (upper and main lobbies), their depth and height.
fn house() -> (PieceValues, [f64; 2], f64, f64) {
    let kit = Kit::load(&repo()).unwrap();
    let (v, _) = PieceValues::read(&kit).unwrap();
    let door = numbers(&kit, &FIRE_DOOR);
    let lobby = numbers(&kit, &LOBBY);
    let lengths = [door[1] - door[0], (door[0] - STUD) - (lobby[0] + STUD)];
    (
        v,
        lengths,
        kit.number(&CONSOLE_D).unwrap(),
        kit.number(&CONSOLE_Z).unwrap(),
    )
}

/// The console `length` by `depth`, its top at `height`, in `frame`.
fn made(frame: &Frame, size: [f64; 3], v: &PieceValues) -> PieceOut {
    let key = |k: &str| FinishKey::parse(k).unwrap();
    let finish = ConsoleFinish {
        kick: key(KICK),
        timber: key(TIMBER),
        backing: key(BACKING),
        top: key(TOP),
        jar: key(JAR_KEY),
        mouth: key(MOUTH),
    };
    console(frame, size[0], size[1], size[2], &finish, v, source()).unwrap()
}

/// A part's reach across the plan from its centre: a box's half sizes; an upright Cyl's radius both ways (its axis is
/// its first size); a Ball's radius.
fn plan_half(shape: Shape, size: Vec3) -> (f64, f64) {
    match shape {
        Shape::Cyl => (size.y / 2.0, size.y / 2.0),
        _ => (size.x / 2.0, size.y / 2.0),
    }
}

/// A part's reach up and down from its centre: an upright Cyl's half length; otherwise its half height.
fn up_half(shape: Shape, size: Vec3) -> f64 {
    match shape {
        Shape::Cyl => size.x / 2.0,
        _ => size.z / 2.0,
    }
}

#[test]
fn a_console_has_its_carcass_slats_and_jar_inside_its_footprint() {
    let (v, lengths, depth, height) = house();
    let c = &v.console;
    let frame = Frame {
        origin: Vec3::new(0.0, 0.0, 0.0),
        yaw: 0.0,
    };
    for length in lengths {
        let out = made(&frame, [length, depth, height], &v);
        let span = length - 2.0 * v.recess - 2.0 * c.slat_d;
        let slats = (span / c.slat_pitch).round().max(1.0) as usize;
        let carcass = CARCASS + slats;
        assert_eq!(out.rows.len(), carcass + JAR, "a {length} console");
        assert!(out.lights.is_empty());
        for (k, r) in out.rows.iter().enumerate() {
            assert_eq!(r.part.tag.call, source().call + u32::try_from(k).unwrap());
            let (hx, hy) = plan_half(r.part.shape, r.part.size);
            let hz = up_half(r.part.shape, r.part.size);
            let c0 = r.part.centre;
            assert!(c0.x.abs() + hx <= length / 2.0 + EPS, "row {k} in its length");
            assert!(c0.y.abs() + hy <= depth / 2.0 + EPS, "row {k} in its depth");
            if k < carcass {
                assert_eq!(r.part.shape, Shape::Box);
                assert!(r.flags.collide && r.flags.shadow, "row {k} solid");
                assert!(c0.z - hz >= -EPS && c0.z + hz <= height + EPS, "row {k} in its height");
            } else {
                assert!(!r.flags.collide && r.flags.shadow, "row {k}: the jar is decor");
                assert!(c0.z - hz >= height - EPS, "row {k}: the jar stands on the top");
                assert!(
                    (c0.x).abs() < EPS && (c0.y - c.clad_d / 2.0).abs() < EPS,
                    "row {k} on the jar's axis"
                );
            }
        }
        let jar = &out.rows[carcass..];
        let shapes: Vec<_> = jar.iter().map(|r| r.part.shape).collect();
        assert_eq!(shapes, [Shape::Cyl, Shape::Ball, Shape::Cyl, Shape::Cyl, Shape::Cyl]);
        let foot = &jar[0].part;
        assert!(
            (foot.centre.z - foot.size.x / 2.0 - height).abs() < EPS,
            "the foot on the top"
        );
        assert!((jar[1].part.size.x - c.jar_d).abs() < EPS, "the ball the jar's across");
        let mouth = &jar[JAR - 1].part;
        assert_eq!(mouth.finish, FinishKey::parse(MOUTH).unwrap());
        assert!(
            (mouth.size.x - v.coplanar_set).abs() < EPS,
            "the mouth COPLANAR_SET deep"
        );
    }
}

#[test]
fn turning_a_console_turns_its_parts_about_the_origin() {
    let (v, lengths, depth, height) = house();
    let origin = Vec3::new(40.0, -12.0, 3.0);
    let size = [lengths[0], depth, height];
    let still = made(&Frame { origin, yaw: 0.0 }, size, &v);
    let turned = made(&Frame { origin, yaw: 90.0 }, size, &v);
    assert_eq!(still.rows.len(), turned.rows.len());
    for (a, b) in still.rows.iter().zip(&turned.rows) {
        let d = a.part.centre - origin;
        let quarter = origin + Vec3::new(-d.y, d.x, d.z);
        assert!(
            (b.part.centre - quarter).length() < EPS,
            "{:?} to {:?}",
            a.part.centre,
            b.part.centre
        );
        assert!((a.part.size - b.part.size).length() < EPS);
        assert_eq!(a.flags, b.flags);
        assert_eq!(a.part.shape, b.part.shape);
        assert_eq!(a.part.finish, b.part.finish);
        assert_eq!(a.part.tag, b.part.tag);
    }
}
