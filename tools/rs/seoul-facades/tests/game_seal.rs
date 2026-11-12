//! L6, the seals: the glyphs against the Python's (`studio/context/seoul_towerkit_glyphs.py`, its grids, strokes and
//! syllable boxes exactly, in order), the strokes placed as the Python seal places them (`seoul_towerkit_seal.py`), the
//! study's own seal blocks read from the tower fixtures, every stroke inside its block's face and standing
//! `SEAL_RELIEF` proud of it, the name reading left to right under a turned placement, and the user's gap rule (every
//! two strokes abut or stand at least a stroke apart) at both seal sizes.
//!
//! Run: `cargo test -p seoul-facades --test game_seal` (from `tools/rs`).
//!
//! The fixture `tests/fixtures/game_seal_glyphs.json` is the Python's own output. To remake it, write this script to a
//! scratch dir and run it there with `python3 -I dump.py <repo> > game_seal_glyphs.json` (`-I` keeps the scratch dir
//! off `sys.path`; the user site is added back for numpy, which `seoul_towerkit_values` imports through its peers):
//!
//! ```text
//! import json, site, sys
//! sys.path.append(site.getusersitepackages())
//! sys.path.insert(0, sys.argv[1] + "/studio/context")
//! import seoul_towerkit_glyphs as G, seoul_towerkit_seal as S, seoul_towerkit_values as V
//! class Rec:
//!     def __init__(self): self.boxes = []
//!     def meta(self, piece, component): return component
//!     def box(self, piece, x, y, z, sx, sy, sz, yaw, *, finish, meta, flags):
//!         self.boxes.append({"meta": meta, "centre": [x, y, z], "size": [sx, sy, sz]}); return len(self.boxes) - 1
//! out = {"seal_size": V.SEAL_SIZE, "seal_depth": V.SEAL_DEPTH, "seal_relief": V.SEAL_RELIEF,
//!        "margin_modules": S.MARGIN_MODULES, "names": {}}
//! for k in (G.NAME_GUST, G.NAME_NEEDLE, G.NAME_SKYGATE):
//!     rec = Rec(); S.seal(rec, (0.0, 0.0, 0.0), (0.0, -1.0), k, accent="K:Accent")
//!     out["names"][k] = {"hangul": G.HANGUL[k], "modules": G.modules(k), "art": list(G.ART[k]),
//!         "strokes": [list(r) for r in G.strokes(k)],
//!         "syllables": [[syl, list(box)] for syl, box in G.SYLLABLES[k]],
//!         "seal_strokes": [b for b in rec.boxes if b["meta"] == S.COMPONENT_STROKE]}
//! json.dump(out, sys.stdout, ensure_ascii=False, indent=1); sys.stdout.write("\n")
//! ```
//!
//! The Python seal faces plan -y there (normal (0, -1)), so its tangent is plan +x: a stroke's `u` is its x, its depth
//! its y (the red face at `-SEAL_DEPTH`) and its height its z.

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::path::Path;

use geom::Vec3;
use geom::frame::{Frame, RowAngles};
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::seal::{
    FaceStroke, MARGIN_MODULES, SEAL_RELIEF, STROKE_FINISH, SealBlock, face_strokes, glyphs, module, seal, stands_in,
};
use seoul_facades::game::{GameRow, RowFlags};
use seoul_facades::lower::Placement;
use seoul_facades::lower::limits::EPS;
use seoul_facades::names::{Builder, ElementId, ElementKind, Helper, Mat, StudyTower};
use seoul_facades::study::{PieceTag, Tagged, Tower};
use serde_json::Value;

use support::{field, read_json, tower_fixture};

/// The Python's dump.
const GLYPH_FIXTURE: &str = "game_seal_glyphs.json";

/// The dump's fields.
mod dump {
    pub const SEAL_SIZE: &str = "seal_size";
    pub const SEAL_DEPTH: &str = "seal_depth";
    pub const SEAL_RELIEF: &str = "seal_relief";
    pub const MARGIN_MODULES: &str = "margin_modules";
    pub const NAMES: &str = "names";
    pub const HANGUL: &str = "hangul";
    pub const MODULES: &str = "modules";
    pub const ART: &str = "art";
    pub const STROKES: &str = "strokes";
    pub const SYLLABLES: &str = "syllables";
    pub const SEAL_STROKES: &str = "seal_strokes";
    pub const CENTRE: &str = "centre";
    pub const SIZE: &str = "size";
}

/// The study's seal sizes (eeda0bd9d's html lines 635 and 767: 80; line 922: 44), each name tested on both.
const SIZES: [f64; 2] = [80.0, 44.0];
/// The study's red block's depth (html line 508).
const BLOCK_DEPTH: f64 = 1.4;

fn glyph_fixture() -> Value {
    read_json(&Path::new(support::FIXTURES).join(GLYPH_FIXTURE))
}

fn f64s(v: &Value) -> Vec<f64> {
    v.as_array().unwrap().iter().map(|x| x.as_f64().unwrap()).collect()
}

/// Each tower's turn (the plan's section 7) about a plan centre, so every check runs through the frame rule.
fn place(tower: TowerKey) -> Placement {
    let (centre, yaw_deg) = match tower {
        TowerKey::Gust => ([1460.116, 231.491], 29.072),
        TowerKey::Needle => ([-812.5, 1204.25], 270.0),
        TowerKey::SkyGate => ([310.75, -1688.0], -209.037),
    };
    Placement { tower, centre, yaw_deg }
}

fn element(tower: TowerKey) -> ElementId {
    ElementId {
        tower,
        kind: ElementKind::Slice,
        b: 0,
        f: 0,
        t: 0,
    }
}

/// The study's own seal block for `tower`: the one `seal` box in its fixture, with its tag.
fn study_seal(tower: TowerKey) -> (PieceTag, [f64; 16]) {
    let fx = read_json(&tower_fixture(StudyTower::of_tower_key(tower).as_str()));
    let seals = &fx[field::BOXES][Mat::Seal.as_str()];
    assert_eq!(seals[field::COUNT].as_u64(), Some(1), "{tower:?} draws one seal block");
    let rec = &seals[field::SAMPLES][0];
    let t = &rec[field::TAG];
    let tag = PieceTag {
        builder: Builder::parse(t[field::BUILDER].as_str().unwrap()).unwrap(),
        helper: Helper::parse(t[field::HELPER].as_str().unwrap()).unwrap(),
        site: u32::try_from(t[field::SITE].as_u64().unwrap()).unwrap(),
        call: 0,
    };
    let m: [f64; 16] = f64s(&rec[field::MATRIX]).try_into().unwrap();
    (tag, m)
}

fn study_block(tower: TowerKey) -> SealBlock {
    let (tag, m) = study_seal(tower);
    SealBlock::of(&m, tag, element(tower)).unwrap()
}

/// A shipped row's corners, by its frame from the row's angles.
fn corners(row: &GameRow) -> Vec<Vec3> {
    let [yaw, pitch, roll] = row.part.angles;
    let frame = Frame::from_row(row.part.centre, RowAngles { yaw, pitch, roll });
    let [u, v, w] = frame.axes();
    let h = row.part.size * 0.5;
    let mut out = Vec::new();
    for su in [-1.0, 1.0] {
        for sv in [-1.0, 1.0] {
            for sw in [-1.0, 1.0] {
                out.push(row.part.centre + u * (su * h.x) + v * (sv * h.y) + w * (sw * h.z));
            }
        }
    }
    out
}

#[test]
fn the_glyphs_are_the_pythons() {
    let fx = glyph_fixture();
    assert_eq!(
        fx[dump::SEAL_RELIEF].as_f64(),
        Some(SEAL_RELIEF),
        "SEAL_RELIEF is Kit's"
    );
    assert_eq!(fx[dump::MARGIN_MODULES].as_u64(), Some(MARGIN_MODULES as u64));
    for tower in TowerKey::ALL {
        let name = &fx[dump::NAMES][tower.key()];
        assert_eq!(name[dump::HANGUL].as_str(), Some(glyphs::hangul(tower)));
        assert_eq!(name[dump::MODULES].as_u64(), Some(glyphs::modules(tower) as u64));
        let art: Vec<&str> = name[dump::ART]
            .as_array()
            .unwrap()
            .iter()
            .map(|r| r.as_str().unwrap())
            .collect();
        assert_eq!(art, glyphs::art(tower), "{}'s grid", glyphs::hangul(tower));
        let python: Vec<Vec<f64>> = name[dump::STROKES].as_array().unwrap().iter().map(f64s).collect();
        let ours: Vec<Vec<f64>> = glyphs::strokes(tower).iter().map(|r| r.to_vec()).collect();
        assert_eq!(ours, python, "{}'s strokes, in order", glyphs::hangul(tower));
        let syllables = name[dump::SYLLABLES].as_array().unwrap();
        let ours = glyphs::syllables(tower);
        assert_eq!(ours.len(), syllables.len());
        for ((syl, rect), python) in ours.iter().zip(syllables) {
            assert_eq!(python[0].as_str(), Some(syl.to_string().as_str()));
            assert_eq!(rect.to_vec(), f64s(&python[1]), "{syl}'s box");
        }
    }
}

#[test]
fn the_strokes_sit_as_the_python_seal_sets_them() {
    let fx = glyph_fixture();
    let size = fx[dump::SEAL_SIZE].as_f64().unwrap();
    let depth = fx[dump::SEAL_DEPTH].as_f64().unwrap();
    for tower in TowerKey::ALL {
        let python = fx[dump::NAMES][tower.key()][dump::SEAL_STROKES].as_array().unwrap();
        let ours = face_strokes(tower, size);
        assert_eq!(ours.len(), python.len(), "{}", glyphs::hangul(tower));
        for (s, p) in ours.iter().zip(python) {
            let (c, z) = (f64s(&p[dump::CENTRE]), f64s(&p[dump::SIZE]));
            assert_eq!(
                [s.u, -depth, s.z],
                [c[0], c[1], c[2]],
                "{}: a stroke's centre",
                glyphs::hangul(tower)
            );
            assert_eq!(
                [s.width, 2.0 * SEAL_RELIEF, s.height],
                [z[0], z[1], z[2]],
                "{}",
                glyphs::hangul(tower)
            );
        }
    }
}

#[test]
fn the_blocks_are_the_studys() {
    for (tower, size) in [
        (TowerKey::Gust, 80.0),
        (TowerKey::Needle, 80.0),
        (TowerKey::SkyGate, 44.0),
    ] {
        let b = study_block(tower);
        assert_eq!((b.size, b.depth), (size, BLOCK_DEPTH), "{tower:?}");
        assert_eq!(b.tag.helper, Helper::Seal);
        let (tag, m) = study_seal(tower);
        let mut t = Tower::new();
        t.boxes.entry(Mat::Seal).push(Tagged { piece: m, tag });
        let found = SealBlock::in_tower(&t, &|_| element(tower)).unwrap();
        assert_eq!(found, [b]);
        assert!(stands_in(Mat::White, &tag) && !stands_in(Mat::Seal, &tag));
    }
}

#[test]
fn a_mirrored_block_is_an_error() {
    let (tag, mut m) = study_seal(TowerKey::Gust);
    for e in &mut m[..3] {
        *e = -*e;
    }
    assert!(SealBlock::of(&m, tag, element(TowerKey::Gust)).is_err());
}

#[test]
fn every_stroke_is_inside_its_block_and_stands_proud() {
    for tower in TowerKey::ALL {
        let (b, p) = (study_block(tower), place(tower));
        let out = seal(tower, &b, &p).unwrap();
        let rows = &out.rows[&element(tower)];
        assert_eq!(
            rows.len(),
            glyphs::strokes(tower).len(),
            "{tower:?}: one row per stroke"
        );
        let face = p.point((b.centre + b.normal * (b.depth / 2.0)).to_array());
        let axes = [b.right, b.up, b.normal].map(|a| p.vector(a.to_array()));
        let (mut out_most, mut in_most) = (f64::NEG_INFINITY, f64::INFINITY);
        for row in rows {
            assert_eq!(row.part.finish.to_string(), STROKE_FINISH);
            assert_eq!((row.flags, row.name), (RowFlags::default(), None), "decor");
            for c in corners(row) {
                let d = c - face;
                let [across, up, out] = axes.map(|a| d.dot(a));
                assert!(
                    across.abs() <= b.size / 2.0 && up.abs() <= b.size / 2.0,
                    "{tower:?}: outside the face"
                );
                out_most = out_most.max(out);
                in_most = in_most.min(out);
            }
        }
        assert!((out_most - SEAL_RELIEF).abs() <= EPS, "{tower:?}: {out_most} proud");
        assert!((in_most + SEAL_RELIEF).abs() <= EPS, "{tower:?}: {in_most} in");
        assert!(-in_most < b.depth, "{tower:?}: a stroke through the block");
    }
}

#[test]
fn the_name_reads_left_to_right() {
    for tower in TowerKey::ALL {
        let (b, p) = (study_block(tower), place(tower));
        let rows = &seal(tower, &b, &p).unwrap().rows[&element(tower)];
        // A viewer out along the plan normal, facing the seal: their right is the normal turned a quarter
        // counter-clockwise (the Python seal's tangent), up is plan z.
        let n = p.vector(b.normal.to_array());
        let right = Vec3::new(-n.y, n.x, 0.0);
        let boxes = glyphs::syllables(tower);
        let strokes = glyphs::strokes(tower);
        let mut spans = vec![(f64::INFINITY, f64::NEG_INFINITY, f64::INFINITY, f64::NEG_INFINITY); boxes.len()];
        for (row, r) in rows.iter().zip(&strokes) {
            let s = boxes
                .iter()
                .position(|(_, x)| r[0] >= x[0] && r[1] >= x[1] && r[2] <= x[2] && r[3] <= x[3])
                .unwrap();
            for c in corners(row) {
                let (x, z) = (c.dot(right), c.z);
                let e = &mut spans[s];
                *e = (e.0.min(x), e.1.max(x), e.2.min(z), e.3.max(z));
            }
        }
        // The first syllable wholly on the viewer's left of the second.
        assert!(
            spans[0].1 < spans[1].0,
            "{}: {} reads first",
            glyphs::hangul(tower),
            boxes[0].0
        );
        if tower == TowerKey::SkyGate {
            // 하늘 over 문.
            assert!(spans[2].3 < spans[0].2.min(spans[1].2), "하늘문: 문 below 하늘");
        } else {
            assert_eq!(boxes.len(), 2);
        }
    }
}

/// How far two rects overlap along x and along y, negative a gap (the Python test's `overlap`).
fn overlap(a: &[f64; 4], b: &[f64; 4]) -> (f64, f64) {
    (a[2].min(b[2]) - a[0].max(b[0]), a[3].min(b[3]) - a[1].max(b[1]))
}

/// The face's strokes as rects in studs.
fn rects(strokes: &[FaceStroke]) -> Vec<[f64; 4]> {
    strokes
        .iter()
        .map(|s| {
            [
                s.u - s.width / 2.0,
                s.z - s.height / 2.0,
                s.u + s.width / 2.0,
                s.z + s.height / 2.0,
            ]
        })
        .collect()
}

#[test]
fn every_gap_is_at_least_a_stroke_at_each_size() {
    for size in SIZES {
        for tower in TowerKey::ALL {
            let m = module(tower, size);
            let r = rects(&face_strokes(tower, size));
            for s in &r {
                assert!(((s[2] - s[0]).min(s[3] - s[1]) - m).abs() <= EPS, "one stroke width");
            }
            let mut narrowest = f64::INFINITY;
            for i in 0..r.len() {
                for j in i + 1..r.len() {
                    let (ox, oy) = overlap(&r[i], &r[j]);
                    let abut = (ox.abs() <= EPS && oy > EPS) || (oy.abs() <= EPS && ox > EPS);
                    if abut {
                        continue;
                    }
                    // The Python test's clearance: the larger of the two axes' gaps.
                    let gap = (-ox).max(-oy);
                    assert!(
                        gap >= m - EPS,
                        "{} at {size}: strokes {i} and {j} {gap} apart",
                        glyphs::hangul(tower)
                    );
                    narrowest = narrowest.min(gap);
                }
            }
            println!(
                "{} at {size}: {} strokes, stroke {m:.4}, narrowest gap {narrowest:.4} ({:.3} strokes)",
                glyphs::hangul(tower),
                r.len(),
                narrowest / m
            );
        }
    }
}
