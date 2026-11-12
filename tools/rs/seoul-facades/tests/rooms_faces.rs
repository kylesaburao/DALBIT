//! The lit rooms on the glass faces (`face_rooms`).
//!
//! - `the_rooms_are_the_studys`: against `tests/fixtures/rooms_faces.json`, which `oracle/rooms_ref.js` writes by
//!   running the study's own textures and glass prisms on a few faces and sampling the painted canvas through the
//!   faces' texture coordinates: each face's rooms in order, tone and blind exact, rectangle and corners within
//!   [`TOL`].
//! - `count_the_exports` (`#[ignore]`d): every glass face of the study's full exports (the folder [`EXPORT_VAR`] names,
//!   `<tower>.json` each), rebuilt from its quad, mapped onto the grids; prints the rooms per tower and the share with a
//!   blind. `SEOUL_FACADES_EXPORT=<dir> cargo test -p seoul-facades --test rooms_faces -- --ignored --nocapture`
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::{Path, PathBuf};

use seoul_facades::names::{Mat, StudyTower};
use seoul_facades::study::jsmath::js_hypot;
use seoul_facades::study::poly::F;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::rooms::faces::{GlassFace, GlassTex, RoomRect, face_rooms};
use seoul_facades::study::rooms::{N, lit_textures};
use serde::Deserialize;
use serde_json::Value;
use support::{FIXTURES, JSON_EXT, TOL, field, read_json};

/// The fixture's file.
const FIXTURE: &str = "rooms_faces.json";
/// Names the folder holding the study's exports.
const EXPORT_VAR: &str = "SEOUL_FACADES_EXPORT";
/// Corners per triangle and coordinates per corner and per texture coordinate, in the export's flat buffers.
const TRI: usize = 3;
/// Coordinates per position.
const XYZ: usize = 3;
/// Coordinates per texture coordinate.
const UV: usize = 2;
/// Triangles per glass quad (`quad`'s corners 0, 1, 2 then 0, 2, 3).
const QUAD_TRIS: usize = 2;

/// One room of the fixture.
#[derive(Deserialize)]
struct Room {
    tone: usize,
    blind: u8,
    s: [f64; 2],
    y: [f64; 2],
    p0: [f64; 2],
    p1: [f64; 2],
}

/// One face of the fixture: [`GlassFace`]'s fields and its rooms.
#[derive(Deserialize)]
struct Face {
    tex: usize,
    a: [f64; 2],
    b: [f64; 2],
    y0: f64,
    y1: f64,
    uo: f64,
    us: f64,
    vo: f64,
    run: f64,
    rooms: Vec<Room>,
}

/// The fixture.
#[derive(Deserialize)]
struct Fixture {
    #[serde(rename = "seedStart")]
    seed_start: u32,
    #[serde(rename = "seedAfterLit")]
    seed_after_lit: u32,
    faces: Vec<Face>,
}

fn near(got: f64, want: f64) -> bool {
    (got - want).abs() <= TOL
}

fn same_room(got: &RoomRect, want: &Room) -> bool {
    let corner = |p: [f64; 2], y: f64| [p[0], y, p[1]];
    let corners = [
        corner(want.p0, want.y[0]),
        corner(want.p1, want.y[0]),
        corner(want.p1, want.y[1]),
        corner(want.p0, want.y[1]),
    ];
    got.tone == want.tone
        && got.blind == want.blind
        && got.s.iter().zip(want.s).all(|(g, w)| near(*g, w))
        && got.y.iter().zip(want.y).all(|(g, w)| near(*g, w))
        && got
            .corners
            .iter()
            .flatten()
            .zip(corners.iter().flatten())
            .all(|(g, w)| near(*g, *w))
}

#[test]
fn the_rooms_are_the_studys() {
    let fixture: Fixture = serde_json::from_value(read_json(&Path::new(FIXTURES).join(FIXTURE))).unwrap();
    let mut rng = Lcg(fixture.seed_start);
    let grids = lit_textures(&mut rng);
    assert_eq!(rng.seed(), fixture.seed_after_lit, "the seed after the textures");
    let mut total = 0;
    for (k, want) in fixture.faces.iter().enumerate() {
        let face = GlassFace {
            a: want.a,
            b: want.b,
            y0: want.y0,
            y1: want.y1,
            tex: GlassTex::from_index(want.tex).unwrap(),
            uo: want.uo,
            us: want.us,
            vo: want.vo,
            run: want.run,
        };
        let got = face_rooms(&face, &grids);
        assert_eq!(got.len(), want.rooms.len(), "face {k}: rooms");
        for (i, (g, w)) in got.iter().zip(&want.rooms).enumerate() {
            assert_eq!(g.tex, face.tex, "face {k} room {i}: texture");
            assert!(
                same_room(g, w),
                "face {k} room {i}: {g:?}, not tone {} blind {} s {:?} y {:?}",
                w.tone,
                w.blind,
                w.s,
                w.y
            );
        }
        total += got.len();
    }
    assert!(total > 0, "the fixture holds rooms");
}

#[test]
fn a_glass_key_names_its_texture() {
    for tex in GlassTex::ALL {
        assert_eq!(GlassTex::from_mat(tex.mat()), Ok(tex));
        assert_eq!(GlassTex::from_index(tex.index()), Some(tex));
    }
    assert!(GlassTex::from_mat(Mat::Stone).is_err());
    assert_eq!(GlassTex::from_index(GlassTex::ALL.len()), None);
}

/// The glass faces of one export's key, each rebuilt from its quad: `a`, `b`, `y0` and `y1` from its corners, the run
/// 0, `uo` the first corner's u, `us` the u per stud along the bottom edge, and `vo` the bottom's v less `y0 * UVV`, set
/// to its whole cell (the study draws it as one; the export rounds the coordinates).
fn export_faces(tris: &Value, tex: GlassTex) -> Vec<GlassFace> {
    let nums = |key: &str| -> Vec<f64> {
        tris[key]
            .as_array()
            .unwrap_or_else(|| panic!("{}: no {key}", tex.mat().as_str()))
            .iter()
            .map(|v| v.as_f64().unwrap())
            .collect()
    };
    let (pos, uv) = (nums(field::POS), nums(field::UV));
    let per = QUAD_TRIS * TRI;
    assert_eq!(pos.len() % (per * XYZ), 0);
    assert_eq!(pos.len() / XYZ, uv.len() / UV);
    let cells = N as f64;
    let uvv = 1.0 / (F * cells);
    (0..pos.len() / (per * XYZ))
        .map(|q| {
            let p = |v: usize, k: usize| pos[(q * per + v) * XYZ + k];
            let t = |v: usize, k: usize| uv[(q * per + v) * UV + k];
            let (a, b) = ([p(0, 0), p(0, 2)], [p(1, 0), p(1, 2)]);
            let len = js_hypot(&[b[0] - a[0], b[1] - a[1]]);
            let (y0, y1) = (p(0, 1), p(2, 1));
            GlassFace {
                a,
                b,
                y0,
                y1,
                tex,
                uo: t(0, 0),
                us: (t(1, 0) - t(0, 0)) / len,
                vo: ((t(0, 1) - y0 * uvv) * cells).round() / cells,
                run: 0.0,
            }
        })
        .collect()
}

#[test]
#[ignore = "reads the study's full exports: SEOUL_FACADES_EXPORT=<dir>"]
fn count_the_exports() {
    let dir = PathBuf::from(std::env::var(EXPORT_VAR).unwrap_or_else(|_| panic!("set {EXPORT_VAR}")));
    let grids = lit_textures(&mut Lcg::new());
    for tower in [StudyTower::Gust, StudyTower::Needle, StudyTower::Gate] {
        let doc = read_json(&dir.join(tower.as_str()).with_extension(JSON_EXT));
        let (mut faces, mut rooms, mut blinded) = (0, 0, 0);
        for tex in GlassTex::ALL {
            for face in export_faces(&doc[field::TRIS][tex.mat().as_str()], tex) {
                let got = face_rooms(&face, &grids);
                faces += 1;
                rooms += got.len();
                blinded += got.iter().filter(|r| r.blind != 0).count();
            }
        }
        println!(
            "{}: {faces} glass faces, {rooms} lit rooms, {blinded} with a blind ({:.1}%)",
            tower.display_name(),
            100.0 * blinded as f64 / rooms as f64
        );
    }
}
