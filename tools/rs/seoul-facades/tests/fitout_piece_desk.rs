//! The shared desk with its props (`game::fitout::pieces::desk`, the port of the house's host desk: `init.luau`'s
//! `Fitout.block` and `Fitout.wordmark`, and `Hall.luau` `deskProps`), with the house values read from Kit, at the
//! house's host desk (`Plan.HOST_DESK`, its top at `Plan.COUNTER_Z`):
//! - its makeup: the desk, its kick, the brass line, the wordmark plate (at its named row) and the wash's carrier;
//!   then the tablet's foot, stem and tilted tablet, the pen pot and its leaning pens, the mint bowl and its mints,
//!   the bell's base, dome and knob, and the menu holder with its menus; the desk and kick solid, the line and plate
//!   decor, the carrier and props decor without shadow; one `WordmarkWash` light on the carrier. It fails when a part,
//!   flag or the light is lost or added against the house constructors;
//! - its footprint: every part inside the desk's length, its depth from its back to the wash's carrier, and from the
//!   floor to its tallest prop, and every prop over the top. It fails when a part overhangs the desk or a prop sinks
//!   into it;
//! - its turn: turning the frame turns every part and the light about the origin and changes nothing else. It fails
//!   when a part or the light is laid outside the frame's turn.
//!
//! Run: `cargo test -p seoul-facades --test fitout_piece_desk` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod fitout_piece_support;

use fitout_piece_support::{EPS, HALF, Kinds, LOCAL, QUARTER, inside, kit, moved, source, turned_a_quarter};
use geom::Vec3;
use kit::Value;
use seoul_core::finishes::FinishKey;
use seoul_core::rows::Shape;
use seoul_core::rows::names::LIGHT_KIT;
use seoul_facades::game::fitout::pieces::{DESK_PLATE, DeskFinish, Frame, PieceOut, PieceValues, desk};

/// `Kit.Plan.HOST_DESK`: the house desk's plan rect.
const HOST_DESK: [&str; 2] = ["Plan", "HOST_DESK"];
/// `Kit.Plan.COUNTER_Z`: its top's height.
const COUNTER_Z: [&str; 2] = ["Plan", "COUNTER_Z"];
/// The wash light's Kit kind.
const WASH_KIND: &str = "WordmarkWash";
/// The desk's own parts: the desk, its kick, the brass line, the wordmark plate and the wash's carrier.
const BODY: usize = 5;
/// The wash's carrier's row.
const CARRIER: usize = BODY - 1;
/// The props' fixed parts: the tablet's foot, stem and tablet; the pen pot; the mint bowl; the bell's three; the
/// holder.
const PROPS: usize = 3 + 1 + 1 + 3 + 1;
/// The tablet's row: its foot and stem come first.
const TABLET: usize = BODY + 2;
/// The props' discs besides the pens and mints: the pen pot, the mint bowl and the bell's three.
const DISCS: usize = 5;
/// The finishes the desk takes (any palette keys, one per role).
const KEYS: [&str; 10] = [
    "P:BlackStone",
    "P:Brass",
    "P:Charcoal",
    "P:Invisible",
    "P:Water",
    "P:Concrete",
    "P:Hood",
    "P:Ceramic",
    "P:Walnut",
    "P:Oak",
];

/// The house values, the house desk's length and depth, and its top's height.
fn house() -> (PieceValues, f64, f64, f64) {
    let kit = kit();
    let (v, _) = PieceValues::read(&kit).unwrap();
    let r: Vec<f64> = kit
        .list(&HOST_DESK)
        .unwrap()
        .iter()
        .map(|x| match x {
            Value::Number(n) => *n,
            _ => panic!("a rect of numbers"),
        })
        .collect();
    (v, r[2] - r[0], r[3] - r[1], kit.number(&COUNTER_Z).unwrap())
}

/// The finishes, one key per role.
fn finish() -> DeskFinish {
    let [body, brass, plate, carrier, tablet, stone, pen, mint, holder, menu] =
        KEYS.map(|k| FinishKey::parse(k).unwrap());
    DeskFinish {
        body,
        brass,
        plate,
        carrier,
        tablet,
        stone,
        pen,
        mint,
        holder,
        menu,
    }
}

/// The house desk in `frame`.
fn made(frame: &Frame) -> PieceOut {
    let (v, length, depth, height) = house();
    desk(frame, length, depth, height, &finish(), &v, source()).unwrap()
}

/// Catches a desk that isn't the house's host desk: a part, flag or shape lost or added against `Fitout.block`,
/// `Fitout.wordmark` and `deskProps`, the plate off its named row, or the wash light off its carrier.
#[test]
fn a_desk_has_its_body_wordmark_props_and_wash() {
    let (v, ..) = house();
    let d = &v.desk;
    let out = made(&LOCAL);
    let (pens, mints, menus) = (d.pens as usize, d.mints as usize, d.menus as usize);
    assert_eq!(out.rows.len(), BODY + PROPS + pens + mints + menus);
    let kinds = Kinds::of(&out);
    assert_eq!(kinds.seats, 0);
    assert_eq!(kinds.of_shape(Shape::Cyl), DISCS + pens + mints);
    assert_eq!(kinds.of_shape(Shape::Ball), 0);
    assert_eq!(kinds.tilted, 1 + pens, "the tablet and the pens lean");
    assert_eq!(kinds.decor, out.rows.len() - 2, "all but the desk and its kick");
    for r in &out.rows[..2] {
        assert!(r.flags.collide && r.flags.shadow, "the desk and kick solid");
    }
    for r in &out.rows[2..CARRIER] {
        assert!(!r.flags.collide && r.flags.shadow, "the line and plate decor");
    }
    for r in &out.rows[CARRIER..] {
        assert!(
            !r.flags.collide && !r.flags.shadow,
            "the carrier and props cast no shadow"
        );
    }
    assert_eq!(out.rows[DESK_PLATE].part.finish, finish().plate);
    assert_eq!(out.rows[TABLET].part.finish, finish().tablet);
    assert_eq!(out.lights.len(), 1);
    let wash = &out.lights[0];
    assert_eq!(wash.class, format!("{LIGHT_KIT}{WASH_KIND}"));
    assert_eq!(wash.part, CARRIER);
    assert!((wash.at - out.rows[CARRIER].part.centre).length() < EPS);
}

/// Catches a part overhanging the desk, past its wash carrier or over its tallest prop, or a prop sinking into its
/// top.
#[test]
fn a_desk_stays_in_its_footprint_and_its_props_on_its_top() {
    let (v, length, depth, height) = house();
    let d = &v.desk;
    let out = made(&LOCAL);
    let reach = (d.wordmark_t + d.wash_d + d.carrier_t * HALF).max(d.brass_line_d);
    let (s, c) = d.tablet_tilt.to_radians().sin_cos();
    let tablet = d.mat_t + d.stand_h + (d.tablet_d * s + d.tablet_t * c) * HALF;
    let tallest = [
        tablet,
        d.pen_l,
        d.holder_h * HALF + d.menu_w,
        d.bell_knob * 2.0 + d.bell_h,
    ]
    .into_iter()
    .fold(0.0, f64::max);
    inside(
        &out,
        Vec3::new(-length * HALF, -depth * HALF, 0.0),
        Vec3::new(length * HALF, depth * HALF + reach, height + tallest),
    );
    let props = PieceOut {
        rows: out.rows[BODY..].to_vec(),
        lights: Vec::new(),
    };
    inside(
        &props,
        Vec3::new(-length * HALF, -depth * HALF, height),
        Vec3::new(length * HALF, depth * HALF, height + tallest),
    );
}

/// Catches a turn that moves anything but by the frame: the desk turned a quarter about a moved origin is the
/// unturned one with every part's centre and axes and its light turned about that origin.
#[test]
fn turning_a_desk_turns_its_parts_and_light_about_the_origin() {
    let (still, turned) = (made(&moved(0.0)), made(&moved(QUARTER)));
    let origin = moved(0.0).origin;
    let rows = |o: &PieceOut| PieceOut {
        rows: o.rows.clone(),
        lights: Vec::new(),
    };
    turned_a_quarter(&rows(&still), &rows(&turned), origin);
    assert_eq!(still.lights.len(), turned.lights.len());
    for (a, b) in still.lights.iter().zip(&turned.lights) {
        let o = a.at - origin;
        assert!((b.at - (origin + Vec3::new(-o.y, o.x, o.z))).length() < EPS);
        assert_eq!((&a.class, a.part, a.shadows), (&b.class, b.part, b.shadows));
    }
}
