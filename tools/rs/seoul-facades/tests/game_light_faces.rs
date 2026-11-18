//! GUST's kit lights shine the way their kinds aim (brief 79 items 8 and 12; `game::light_face`): GUST built and its
//! junction made with the hall off and on, and its hall made, and every kit light row of theirs read back through its
//! host row as the place builds it. The test's own oracle: the host row's angles through the rows' transform
//! (rows.md, Roblox's `Ry Rz Rx`) turn Roblox's local normal of the row's face name into a world direction, which must be
//! the kind's aim: `GardenUplight` up; `LiftCar` down; `GardenStep` away from its host on its point's side; `Soffit`
//! down, but up over the park (the hall built and the light outside the hall table's `plate` keep-out, read here in
//! J's frame through `game::junction::frame`). The point lights carry no face. The counts are the design's
//! (`docs/detail-notes/66/hall-park.md` section 8).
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
use seoul_facades::game::light_face::FACES;
use seoul_facades::game::hall::keys::{KeepId, LightKind};
use seoul_facades::game::hall::table::table as hall_table;
use seoul_facades::game::hall::{HALL, HallInputs, hall};
use seoul_facades::game::junction::{GLAZING, JunctionInputs, Switch, frame, junction};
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
/// court round the plate; 47 uplights; 2 cab lights; 7 landing step lights and 4 on the pond's rim.
const SOFFITS_JUNCTION: usize = 61;
const SOFFITS_HALL: usize = 28;
const UPLIGHTS: usize = 47;
const CABS: usize = 2;
const STEPS_DOWN: usize = 7;
const STEPS_UP: usize = 4;
/// With the hall off, the junction's ceiling hangs all 64 of its table's Soffits, every one down.
const SOFFITS_HALL_OFF: usize = 64;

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

/// Counts of the lights read, by kind and the way they shine.
type Tally = BTreeMap<(String, String), usize>;

/// The plan point `p` in J's frame's x and z.
fn j_across(place: &Placement, p: Vec3) -> [f64; 2] {
    let o = frame::point(place, [0.0; 3]);
    let ex = frame::vector(place, [1.0, 0.0, 0.0]);
    let ez = frame::vector(place, [0.0, 0.0, 1.0]);
    [(p - o).dot(ex), (p - o).dot(ez)]
}

/// Whether a light at `at` hangs over MOONLIGHT's plate (the hall table's keep-out).
fn over_plate(place: &Placement, at: Vec3) -> bool {
    let plate = hall_table()
        .unwrap()
        .keep
        .iter()
        .find(|k| k.id == KeepId::Plate)
        .unwrap();
    let [x, z] = j_across(place, at);
    plate.lo[X] <= x && x <= plate.hi[X] && plate.lo[Z] <= z && z <= plate.hi[Z]
}

/// Checks every kit light of `out` against its kind's aim with the hall `hall_on`, and tallies them.
fn check(out: &GameOut, place: &Placement, hall_on: bool, tally: &mut Tally) {
    for (id, lights) in &out.lights {
        for light in lights {
            let kind = light.class.strip_prefix(LIGHT_KIT).expect("a kit light");
            let kind = LightKind::from_key(kind).expect("a hall light kind");
            let host = &out.rows[id][light.part].part;
            if matches!(kind, LightKind::GardenBollard | LightKind::GardenLantern) {
                assert_eq!(light.face, "", "{id}: a point light has no face");
                continue;
            }
            let up = match kind {
                LightKind::GardenUplight => true,
                LightKind::LiftCar => false,
                LightKind::GardenStep => light.at.z > host.centre.z,
                _ => hall_on && !over_plate(place, light.at),
            };
            let aim = if up { Vec3::Z } else { -Vec3::Z };
            let d = world(host.angles, &light.face);
            assert!(
                d.dot(aim) >= ALONG,
                "{id}: a {kind:?} on face {:?} shines {d:?}, not {aim:?}",
                light.face
            );
            *tally.entry((kind.as_str().to_owned(), light.face.clone())).or_default() += 1;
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
    let tally_of = |out: &GameOut, hall_on: bool| {
        let mut tally = Tally::new();
        check(out, &g.place, hall_on, &mut tally);
        tally
    };
    assert_eq!(
        tally_of(off, false),
        Tally::from([(k(LightKind::Soffit, BACK), SOFFITS_HALL_OFF)])
    );
    assert_eq!(
        tally_of(on, true),
        Tally::from([(k(LightKind::Soffit, FRONT), SOFFITS_JUNCTION)])
    );
    assert_eq!(
        tally_of(&g.hall, true),
        Tally::from([
            (k(LightKind::Soffit, FRONT), SOFFITS_HALL),
            (k(LightKind::GardenUplight, FRONT), UPLIGHTS),
            (k(LightKind::LiftCar, BACK), CABS),
            (k(LightKind::GardenStep, BACK), STEPS_DOWN),
            (k(LightKind::GardenStep, FRONT), STEPS_UP),
        ])
    );
}
