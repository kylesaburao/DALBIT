//! The names' checks, and keep-outs as graph node outputs: an encode/decode round trip (`graph::encode`, `decode`) of a
//! KeepOut of every solid kind, of a geom::Prepared of every kind (encoded as its solid, prepared again) and of
//! TileKeepOuts, and decoding refusing a bad owner, class or clearance.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use geom::solid::{Ball, Capsule, ConvexHull, Cylinder, Prism, Wedge};
use geom::{Frame, Mat3, Prepared, Solid, Vec2, Vec3};
use graph::{decode, encode};
use keepout::{Clearance, KeepOut, KeepOutClass, KeepOutError, TileGrid, TileKeepOuts, TileKey};
use serde::{Deserialize, Serialize};
use support::{CLEAR_NAME, FIXTURE, STRUCTURE, block, class, clearance, keep_out, owner};

#[test]
fn class_names_are_checked() {
    for good in ["structure", "fin", "head-room", "level_2"] {
        assert_eq!(KeepOutClass::new(good).unwrap().as_str(), good);
    }
    for bad in ["", "Structure", "a b", "a.b", "fixture!"] {
        assert!(
            matches!(KeepOutClass::new(bad), Err(KeepOutError::BadClass { .. })),
            "{bad:?}"
        );
    }
}

#[test]
fn clearances_are_checked() {
    let c = Clearance::new("FIXTURE_CLEAR", 0.5).unwrap();
    assert_eq!((c.name(), c.value()), ("FIXTURE_CLEAR", 0.5));
    assert!(Clearance::new("Kit.Seats.Clear", 0.0).is_ok());
    for bad in ["", "A B", "X-Y"] {
        assert!(matches!(
            Clearance::new(bad, 1.0),
            Err(KeepOutError::BadClearanceName { .. })
        ));
    }
    for bad in [-0.1, f64::NAN, f64::INFINITY] {
        assert!(matches!(
            Clearance::new(CLEAR_NAME, bad),
            Err(KeepOutError::BadClearanceValue { .. })
        ));
    }
}

#[test]
fn inflated_grows_the_solid_by_the_clearance() {
    let k = keep_out("a", STRUCTURE, Vec3::ZERO, Vec3::new(2.0, 2.0, 2.0));
    let b = k.aabb().unwrap();
    let grown = 1.0 + support::CLEAR;
    assert_eq!(b.max(), Vec3::new(grown, grown, grown));
    assert_eq!(k.clearance().name(), CLEAR_NAME);
    assert_eq!(k.owner(), &owner("a"));
    assert_eq!(k.class(), &class(STRUCTURE));
}

/// One raw solid of every kind (the hull is a wedge grown into a hull).
fn every_kind() -> Vec<Solid> {
    let frame = Frame {
        position: Vec3::new(3.0, -2.0, 7.5),
        rotation: Mat3::rotation_z(0.4) * Mat3::rotation_x(0.2),
    };
    let wedge = Solid::Wedge(Wedge::new(frame, Vec3::new(2.0, 3.0, 4.0)).unwrap());
    let hull = wedge.inflate(0.1).unwrap();
    assert!(matches!(hull, Solid::Hull(_)));
    let points = [Vec3::ZERO, Vec3::X, Vec3::Y, Vec3::Z, Vec3::new(1.0, 1.0, 1.0)];
    vec![
        block(Vec3::new(1.0, 2.0, 3.0), Vec3::new(4.0, 5.0, 6.0)),
        wedge,
        Solid::Cylinder(Cylinder::new(frame, 6.0, 1.5).unwrap()),
        Solid::Ball(Ball::new(Vec3::new(-1.0, 0.0, 2.0), 0.75).unwrap()),
        hull,
        Solid::Hull(ConvexHull::from_points(&points).unwrap()),
        Solid::Prism(
            Prism::new(
                &[Vec2::new(0.0, 0.0), Vec2::new(3.0, 0.0), Vec2::new(1.0, 2.0)],
                -1.0,
                4.0,
            )
            .unwrap(),
        ),
        Solid::Capsule(Capsule::new(Vec3::ZERO, Vec3::new(0.0, 0.0, 9.0), 0.4).unwrap()),
    ]
}

#[test]
fn prepared_solids_of_every_kind_round_trip() {
    for (n, raw) in every_kind().iter().enumerate() {
        let p = Prepared::new(raw).unwrap();
        let bytes = encode(&p).unwrap();
        assert_eq!(bytes, encode(raw).unwrap(), "kind {n}: encoded as its solid");
        let back: Prepared = decode(bytes.as_bytes()).unwrap();
        assert_eq!(back, p, "kind {n}");
    }
}

#[test]
fn keep_outs_of_every_kind_round_trip() {
    for (n, raw) in every_kind().iter().enumerate() {
        let k = KeepOut::inflated(owner(&format!("k{n}")), class(FIXTURE), raw, clearance()).unwrap();
        let bytes = encode(&k).unwrap();
        let back: KeepOut = decode(bytes.as_bytes()).unwrap();
        assert_eq!(back, k, "kind {n}");
        assert_eq!(
            encode(&back).unwrap(),
            bytes,
            "kind {n}: the bytes are a pure function of the value"
        );
    }
}

#[test]
fn tile_keep_outs_round_trip() {
    let grid = TileGrid::new(Vec3::ZERO, 10.0).unwrap();
    let key = TileKey { i: 0, j: 0, k: 0 };
    let list_a: Vec<KeepOut> = every_kind()
        .iter()
        .map(|s| KeepOut::inflated(owner("a"), class(STRUCTURE), s, clearance()).unwrap())
        .collect();
    let list_b = vec![keep_out(
        "b",
        FIXTURE,
        Vec3::new(5.0, 5.0, 5.0),
        Vec3::new(1.0, 1.0, 1.0),
    )];
    let tile = TileKeepOuts::build(&grid, key, &[list_a, list_b]).unwrap();
    assert!(tile.entries.len() >= 2);
    let back: TileKeepOuts = decode(encode(&tile).unwrap().as_bytes()).unwrap();
    assert_eq!(back, tile);
}

/// A KeepOut's encoded form with free text, to forge bad values.
#[derive(Serialize, Deserialize)]
struct Forged {
    owner: String,
    class: String,
    solid: Solid,
    clearance: (String, f64),
}

#[test]
fn decoding_checks_the_names_again() {
    let solid = block(Vec3::ZERO, Vec3::new(1.0, 1.0, 1.0));
    let good = Forged {
        owner: owner("a").as_str().to_owned(),
        class: STRUCTURE.to_owned(),
        solid: solid.clone(),
        clearance: (CLEAR_NAME.to_owned(), 0.5),
    };
    assert!(decode::<KeepOut>(encode(&good).unwrap().as_bytes()).is_ok());
    let forgeries = [
        Forged {
            owner: "not-an-id".to_owned(),
            ..clone_of(&good)
        },
        Forged {
            class: "Bad Class".to_owned(),
            ..clone_of(&good)
        },
        Forged {
            clearance: (CLEAR_NAME.to_owned(), -1.0),
            ..clone_of(&good)
        },
    ];
    for f in forgeries {
        assert!(decode::<KeepOut>(encode(&f).unwrap().as_bytes()).is_err());
    }
}

fn clone_of(f: &Forged) -> Forged {
    Forged {
        owner: f.owner.clone(),
        class: f.class.clone(),
        solid: f.solid.clone(),
        clearance: f.clearance.clone(),
    }
}
