//! GUST's kit lights shine the way their kinds aim (brief 79 items 8, 12 and 15; `game::light_face`): GUST built and
//! its junction made with the hall off and on, and its hall made, and every kit light row of theirs read back through
//! its host row as the place builds it. The test's own oracle: the host row's angles through the rows' transform
//! (rows.md, Roblox's `Ry Rz Rx`) turn Roblox's local normal of the row's face name into a world direction, which must be
//! the kind's aim: `GardenUplight` up; `LiftCar` down; `GardenStep` away from its host on its point's side; `Soffit`
//! down, never over the park; `ParkSoffit` only over the park (the hall built and the light outside the hall table's
//! `plate` keep-out, read here in J's frame through `game::junction::frame`), level, square to its host's long axis (the
//! row's largest size's axis, its plus face's world normal) and of the one hand (that axis, signed by its larger plan
//! component, crossed with the light's direction points up). The point lights carry no face. The counts are the
//! design's (`docs/detail-notes/66/hall-park.md` section 8).
//!
//! The pond's ring (brief 79 item 15): `Kit.Hall.Pond.Count` `GardenPond` lights, each on its own invisible carrier,
//! `Kit.Hall.Pond.Radius` from the table's water piece's centre and `Kit.Hall.Pond.Lift` over its top, outside the
//! island and over no stepping stone of the pond's.
//!
//! Run: `cargo test -p seoul-facades --test game_light_faces` (from `tools/rs`).
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use std::collections::BTreeMap;

use geom::{Mat3, Vec3};
use ground_support::{built, repo};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::names::LIGHT_KIT;
use seoul_facades::game::GameOut;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::hall::detail::HallDetailValues;
use seoul_facades::game::hall::keys::{ClassId, KeepId, LightKind};
use seoul_facades::game::hall::table::table as hall_table;
use seoul_facades::game::hall::{HALL, HallInputs, hall};
use seoul_facades::game::junction::{GLAZING, JunctionInputs, Switch, frame, junction};
use seoul_facades::game::light_face::FACES;
use seoul_facades::keep::plate::PlateValues;
use seoul_facades::lower::{Coplanar, Placement};
use seoul_facades::study::PieceTag;

/// Roblox's local face normals by name (X right, Y up, Z back).
const ROBLOX: [(&str, [f64; 3]); 6] = [
    ("Right", [1.0, 0.0, 0.0]),
    ("Left", [-1.0, 0.0, 0.0]),
    ("Top", [0.0, 1.0, 0.0]),
    ("Bottom", [0.0, -1.0, 0.0]),
    ("Back", [0.0, 0.0, 1.0]),
    ("Front", [0.0, 0.0, -1.0]),
];
/// A face looks along its aim within this (a cosine).
const ALONG: f64 = 1.0 - 1e-6;
/// J's frame: x and z across, y up.
const X: usize = 0;
const Z: usize = 2;
/// `light_face`'s names for the +v and -v faces: on GUST's turned hosts up is Front and down is Back.
const FRONT: &str = FACES[1][0];
const BACK: &str = FACES[1][1];
/// The design's lights with the hall on (hall-park.md section 8): 61 junction and 28 hall Soffits, all over the
/// court round the plate, so all park ones on their beams' sides; 47 uplights; 2 cab lights; 7 landing step lights and
/// 4 on the pond's rim.
const SOFFITS_JUNCTION: usize = 61;
const SOFFITS_HALL: usize = 28;
const UPLIGHTS: usize = 47;
const CABS: usize = 2;
const STEPS_DOWN: usize = 7;
const STEPS_UP: usize = 4;
/// With the hall off, the junction's ceiling hangs all 64 of its table's Soffits, every one down.
const SOFFITS_HALL_OFF: usize = 64;
/// rows.md's lowering of a row's size axes (sx, sy, sz) to Roblox's local X, -Z and Y: the face on each axis's plus
/// end.
const PLUS_FACE: [&str; 3] = ["Right", "Front", "Top"];
/// Level, and square, within rounding (a sine).
const SQUARE: f64 = 1e-6;
/// A place within one step of the rows' lattice.
const LATTICE: f64 = 1.0 / geom::lattice::MILLI as f64;
/// J's frame: y up.
const Y: usize = 1;
/// Half: a radius of a diameter, a half size.
const HALF: f64 = 0.5;

/// The world direction (plan space: x east, y north, z up) of the face `face` on a row with angles `a` (yaw, pitch,
/// roll): Roblox's local normal turned by rows.md's `Ry(yaw) Rz(pitch) Rx(roll)`, then world `(x, y, z)` to plan
/// `(x, -z, y)`.
fn world(a: [f64; 3], face: &str) -> Vec3 {
    let r =
        Mat3::rotation_y(a[0].to_radians()) * Mat3::rotation_z(a[1].to_radians()) * Mat3::rotation_x(a[2].to_radians());
    let (_, n) = ROBLOX.iter().find(|(f, _)| *f == face).expect("a NormalId name");
    let w = r * Vec3::new(n[0], n[1], n[2]);
    Vec3::new(w.x, -w.z, w.y)
}

/// Counts of the lights read, by kind and face; the side lights by kind alone, their faces the oracle's.
#[derive(Default, Debug, PartialEq, Eq)]
struct Tally {
    faced: BTreeMap<(String, String), usize>,
    sides: BTreeMap<String, usize>,
}

/// The plan point `p` in J's frame.
fn j_of(place: &Placement, p: Vec3) -> [f64; 3] {
    let o = frame::point(place, [0.0; 3]);
    let axis = |a: [f64; 3]| (p - o).dot(frame::vector(place, a));
    [axis([1.0, 0.0, 0.0]), axis([0.0, 1.0, 0.0]), axis([0.0, 0.0, 1.0])]
}

/// Whether a light at `at` hangs over MOONLIGHT's plate (the hall table's keep-out).
fn over_plate(place: &Placement, at: Vec3) -> bool {
    let plate = hall_table()
        .unwrap()
        .keep
        .iter()
        .find(|k| k.id == KeepId::Plate)
        .unwrap();
    let j = j_of(place, at);
    plate.lo[X] <= j[X] && j[X] <= plate.hi[X] && plate.lo[Z] <= j[Z] && j[Z] <= plate.hi[Z]
}

/// Whether the world direction `d` is the side of a host row with angles `a` and size `size` (module doc): level,
/// square to its long axis, and of the one hand.
fn is_side(a: [f64; 3], size: Vec3, d: Vec3) -> bool {
    let sizes = [size.x, size.y, size.z];
    let long = (0..3).max_by(|&i, &k| sizes[i].total_cmp(&sizes[k])).unwrap();
    let along = world(a, PLUS_FACE[long]);
    let lead = if along.x.abs() >= along.y.abs() {
        along.x
    } else {
        along.y
    };
    let signed = along * lead.signum();
    d.z.abs() <= SQUARE && d.dot(along).abs() <= SQUARE && signed.cross(d).z >= ALONG
}

/// Checks every kit light of `out` against its kind's aim with the hall `hall_on`, and tallies them.
fn check(out: &GameOut, place: &Placement, hall_on: bool, tally: &mut Tally) {
    for (id, lights) in &out.lights {
        for light in lights {
            let kind = light.class.strip_prefix(LIGHT_KIT).expect("a kit light");
            let kind = LightKind::from_key(kind).expect("a hall light kind");
            let host = &out.rows[id][light.part].part;
            if matches!(
                kind,
                LightKind::GardenBollard | LightKind::GardenLantern | LightKind::GardenPond
            ) {
                assert_eq!(light.face, "", "{id}: a point light has no face");
                continue;
            }
            let d = world(host.angles, &light.face);
            let park = hall_on && !over_plate(place, light.at);
            if kind == LightKind::ParkSoffit {
                assert!(park, "{id}: a ParkSoffit off the park");
                assert!(
                    is_side(host.angles, host.size, d),
                    "{id}: a ParkSoffit on face {:?} shines {d:?}, not its beam's side",
                    light.face
                );
                *tally.sides.entry(kind.as_str().to_owned()).or_default() += 1;
                continue;
            }
            let up = match kind {
                LightKind::GardenUplight => true,
                LightKind::GardenStep => light.at.z > host.centre.z,
                LightKind::Soffit => {
                    assert!(!park, "{id}: a Soffit over the park");
                    false
                }
                LightKind::LiftCar => false,
                other => panic!("{id}: {other:?} is checked above"),
            };
            let aim = if up { Vec3::Z } else { -Vec3::Z };
            assert!(
                d.dot(aim) >= ALONG,
                "{id}: a {kind:?} on face {:?} shines {d:?}, not {aim:?}",
                light.face
            );
            *tally
                .faced
                .entry((kind.as_str().to_owned(), light.face.clone()))
                .or_default() += 1;
        }
    }
}

/// GUST's place, its junction with the hall off and on, and its hall.
struct Gust {
    place: Placement,
    junction: [GameOut; 2],
    hall: GameOut,
}

/// GUST built and its junction and hall made, against no fixed rows.
fn gust() -> Gust {
    let b = built(TowerKey::Gust);
    let kit = Kit::load(&repo()).unwrap();
    let coplanar = Coplanar::read(&kit).unwrap().0;
    let map = ElementMap::of(b.place.tower, &b.t, &b.t.prims).unwrap();
    let element_of = |tag: &PieceTag| map.element_of(tag);
    let plate = PlateValues::read(&kit).unwrap().0.keep_out();
    let junction_with = |hall: Switch| {
        junction(&JunctionInputs {
            switch: GLAZING,
            t: &b.t,
            place: &b.place,
            element_of: &element_of,
            fixed: &[],
            plate: Some(&plate),
            coplanar,
            hall,
        })
        .unwrap()
    };
    let junction = [junction_with(Switch::Off), junction_with(Switch::On)];
    let hall = hall(&HallInputs {
        switch: HALL,
        t: &b.t,
        place: &b.place,
        element_of: &element_of,
        fixed: &[],
        coplanar,
        seat_t: kit.number(&["Detail", "SEAT_T"]).unwrap(),
        detail: HallDetailValues::read(&kit).unwrap().0,
        bays: Switch::Off,
    })
    .unwrap();
    Gust {
        place: b.place,
        junction,
        hall,
    }
}

/// Catches a kit light shining the wrong way on GUST's turned parts (module doc): every junction and hall kit light
/// shines its kind's aim, in the design's counts.
#[test]
fn every_kit_light_shines_its_kinds_aim() {
    let g = gust();
    let [off, on] = &g.junction;
    let k = |kind: LightKind, face: &str| (kind.as_str().to_owned(), face.to_owned());
    let side = |n: usize| BTreeMap::from([(LightKind::ParkSoffit.as_str().to_owned(), n)]);
    let tally_of = |out: &GameOut, hall_on: bool| {
        let mut tally = Tally::default();
        check(out, &g.place, hall_on, &mut tally);
        tally
    };
    assert_eq!(
        tally_of(off, false),
        Tally {
            faced: BTreeMap::from([(k(LightKind::Soffit, BACK), SOFFITS_HALL_OFF)]),
            sides: BTreeMap::new(),
        }
    );
    assert_eq!(
        tally_of(on, true),
        Tally {
            faced: BTreeMap::new(),
            sides: side(SOFFITS_JUNCTION),
        }
    );
    assert_eq!(
        tally_of(&g.hall, true),
        Tally {
            faced: BTreeMap::from([
                (k(LightKind::GardenUplight, FRONT), UPLIGHTS),
                (k(LightKind::LiftCar, BACK), CABS),
                (k(LightKind::GardenStep, BACK), STEPS_DOWN),
                (k(LightKind::GardenStep, FRONT), STEPS_UP),
            ]),
            sides: side(SOFFITS_HALL),
        }
    );
}

/// Catches the pond's ring off its design: as many `GardenPond` lights as `Kit.Hall.Pond.Count`, each on its own
/// invisible carrier at its point, `Radius` from the water piece's centre across and `Lift` over its top, outside the
/// island and over none of the pond's stepping stones (module doc).
#[test]
fn the_ponds_lights_ring_the_water() {
    let g = gust();
    let kit = Kit::load(&repo()).unwrap();
    let pond = HallDetailValues::read(&kit).unwrap().0.pond;
    let t = hall_table().unwrap();
    let of = |class: ClassId| t.pieces.iter().filter(move |p| p.class == class);
    let water = of(ClassId::Water).next().unwrap();
    let island = of(ClassId::Island).next().unwrap();
    let top = water.centre[Y] + water.size[Y] * HALF;
    let mut ring = Vec::new();
    for (id, lights) in &g.hall.lights {
        for light in lights
            .iter()
            .filter(|l| l.class == format!("{LIGHT_KIT}{}", LightKind::GardenPond))
        {
            let host = &g.hall.rows[id][light.part];
            assert!(
                (host.part.centre - light.at).length() <= LATTICE,
                "{id}: on its carrier"
            );
            assert!(
                !host.flags.collide && !host.flags.shadow,
                "{id}: a carrier neither collides nor casts"
            );
            ring.push(j_of(&g.place, light.at));
        }
    }
    assert_eq!(ring.len() as f64, pond.count, "the ring's lights");
    for j in &ring {
        let across = (j[X] - water.centre[X]).hypot(j[Z] - water.centre[Z]);
        assert!(
            (across - pond.radius).abs() <= LATTICE,
            "{j:?}: {across} from the water's centre"
        );
        assert!(
            (j[Y] - (top + pond.lift)).abs() <= LATTICE,
            "{j:?}: over the water's top"
        );
        assert!(across > island.size[X] * HALF, "{j:?}: inside the island");
        for stone in of(ClassId::Stone).filter(|p| p.key == water.key) {
            let over = (j[X] - stone.centre[X]).abs() <= stone.size[X] * HALF
                && (j[Z] - stone.centre[Z]).abs() <= stone.size[Z] * HALF;
            assert!(!over, "{j:?}: over a stepping stone at {:?}", stone.centre);
        }
    }
}
