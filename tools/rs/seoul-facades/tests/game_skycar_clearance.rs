//! MOONLIGHT's pads under GUST's overhang (brief 68 item 77: pad set U, "under the overhang"): each Home pad's car,
//! rising from its pad to its climb's top, keeps clear of GUST as the study builds it (block 3 over the deck, the roof
//! slab, its eave and lip, the roof posts, every piece of GUST's).
//!
//! The car is the swept column of its envelope: a vertical cylinder about the pad's centre, its radius the car's half
//! diagonal (`size`'s length and width from the car's recipe, its one home; until the constructor branch lands
//! `studio/build/SkyCarRecipes.json`, the fixture `tests/fixtures/sky-car-lens-recipes.json` holds the same file at
//! sky-car-68-lens e65d7274b), from `Kit.SkyCar.HoverHigh` over the deck to `Kit.SkyCar.Climb` over it. Its clearance
//! is the least distance from the column to GUST's pieces: along the column's axis every quarter stud, each piece's
//! nearest point to the axis point, measured to the column (its distance across beyond the radius and its height
//! beyond the column's ends), over every piece and over those above the deck (the overhang). sky-car's survey, on
//! conservative envelopes (`docs/detail-notes/68/site-and-route.md` section 3: block 3's body with its tier eaves, the
//! roof posts as a ring), found 19.9 beyond the 14.6 disc at U1's and U2's climb tops: the study's own pieces must
//! leave at least that, less the sampling's [`SAMPLED`].
//!
//! Run: `CARGO_BUILD_JOBS=2 cargo test -p seoul-facades --test game_skycar_clearance -- --nocapture` from tools/rs.
#![allow(clippy::unwrap_used, clippy::expect_used)]

mod game_park_support;
mod ground_support;
mod support;

use geom::Vec3;
use ground_support::{built, repo};
use kit::Kit;
use seoul_core::facts::tower_key::TowerKey;
use seoul_facades::game::skycar::table::{HOME_PADS, table};
use seoul_facades::keep::JUNCTION_FLOOR;
use seoul_facades::names::Builder;
use seoul_facades::study::gust::JUNCTION_TURN_DEG;
use seoul_facades::study::poly::rot2;

/// The car's recipe (module doc).
const RECIPES: &str = "tests/fixtures/sky-car-lens-recipes.json";
/// The climb's and the docked hover's Kit paths.
const CLIMB: [&str; 2] = ["SkyCar", "Climb"];
const HOVER: [&str; 2] = ["SkyCar", "HoverHigh"];
/// sky-car's survey's least clearance beyond the envelope at U1 and U2 (module doc).
const SURVEYED: f64 = 19.9;
/// How far the sampled clearance may fall short of the survey's: the survey's own rounding and the quarter-stud
/// sampling.
const SAMPLED: f64 = 1.0;
/// The axis's sampling step.
const STEP: f64 = 0.25;

/// The closest point to `p` on the triangle `a`, `b`, `c` (Ericson's, Real-Time Collision Detection 5.1.5).
fn closest(p: Vec3, a: Vec3, b: Vec3, c: Vec3) -> Vec3 {
    let (ab, ac, ap) = (b - a, c - a, p - a);
    let (d1, d2) = (ab.dot(ap), ac.dot(ap));
    if d1 <= 0.0 && d2 <= 0.0 {
        return a;
    }
    let bp = p - b;
    let (d3, d4) = (ab.dot(bp), ac.dot(bp));
    if d3 >= 0.0 && d4 <= d3 {
        return b;
    }
    let vc = d1 * d4 - d3 * d2;
    if vc <= 0.0 && d1 >= 0.0 && d3 <= 0.0 {
        return a + ab * (d1 / (d1 - d3));
    }
    let cp = p - c;
    let (d5, d6) = (ab.dot(cp), ac.dot(cp));
    if d6 >= 0.0 && d5 <= d6 {
        return c;
    }
    let vb = d5 * d2 - d1 * d6;
    if vb <= 0.0 && d2 >= 0.0 && d6 <= 0.0 {
        return a + ac * (d2 / (d2 - d6));
    }
    let va = d3 * d6 - d5 * d4;
    if va <= 0.0 && (d4 - d3) >= 0.0 && (d5 - d6) >= 0.0 {
        return b + (c - b) * ((d4 - d3) / ((d4 - d3) + (d5 - d6)));
    }
    let denom = 1.0 / (va + vb + vc);
    a + ab * (vb * denom) + ac * (vc * denom)
}

/// A box's twelve triangles from its column-major matrix.
fn box_tris(m: &[f64; 16]) -> Vec<[Vec3; 3]> {
    let col = |c: usize| Vec3::new(m[c * 4], m[c * 4 + 1], m[c * 4 + 2]);
    let mid = Vec3::new(m[12], m[13], m[14]);
    let corner = |sx: f64, sy: f64, sz: f64| mid + col(0) * (sx / 2.0) + col(1) * (sy / 2.0) + col(2) * (sz / 2.0);
    let mut out = Vec::new();
    for (k, s) in [(0, -1.0), (0, 1.0), (1, -1.0), (1, 1.0), (2, -1.0), (2, 1.0)] {
        let quad: Vec<Vec3> = [(-1.0, -1.0), (1.0, -1.0), (1.0, 1.0), (-1.0, 1.0)]
            .iter()
            .map(|(u, v)| match k {
                0 => corner(s, *u, *v),
                1 => corner(*u, s, *v),
                _ => corner(*u, *v, s),
            })
            .collect();
        out.push([quad[0], quad[1], quad[2]]);
        out.push([quad[0], quad[2], quad[3]]);
    }
    out
}

#[test]
fn the_home_pads_climb_clear_under_gusts_overhang() {
    let kit = Kit::load(&repo()).unwrap();
    let (climb, hover) = (kit.number(&CLIMB).unwrap(), kit.number(&HOVER).unwrap());
    let recipe: serde_json::Value = serde_json::from_str(
        &std::fs::read_to_string(std::path::Path::new(env!("CARGO_MANIFEST_DIR")).join(RECIPES)).unwrap(),
    )
    .unwrap();
    let size: Vec<f64> = recipe["size"]
        .as_array()
        .unwrap()
        .iter()
        .map(|v| v.as_f64().unwrap())
        .collect();
    let radius = size[0].hypot(size[2]) / 2.0;
    let t = table().unwrap();
    let b = built(TowerKey::Gust);
    // GUST's pieces, the study's frame: its boxes' and its triangles'.
    let mut tris: Vec<[Vec3; 3]> = Vec::new();
    for (_, boxes) in b.t.boxes.iter() {
        for piece in boxes.iter().filter(|p| p.tag.builder == Builder::Gust) {
            tris.extend(box_tris(&piece.piece));
        }
    }
    for (_, list) in b.t.tris.iter() {
        for tri in list.iter().filter(|p| p.tag.builder == Builder::Gust) {
            let [a, b2, c] = tri.piece.p.map(|q| Vec3::new(q[0], q[1], q[2]));
            tris.push([a, b2, c]);
        }
    }
    let deck = t.k.f + JUNCTION_FLOOR;
    for (k, pad) in t.moonlight.opt.pads.iter().take(HOME_PADS).enumerate() {
        // The pad in the study's frame (J's turned by the junction's turn, `game::junction::frame`).
        let [x, z] = rot2([pad[0], pad[1]], JUNCTION_TURN_DEG.to_radians());
        let (y0, y1) = (deck + hover, deck + climb);
        // The least clearance over every piece, and over the pieces above the deck (the overhang), with where.
        let mut least = [(f64::INFINITY, Vec3::ZERO); 2];
        let mut y = y0;
        while y <= y1 + 1e-9 {
            let p = Vec3::new(x, y, z);
            for [a, b2, c] in &tris {
                let q = closest(p, *a, *b2, *c);
                let across = (q.x - x).hypot(q.z - z) - radius;
                let up = (y0 - q.y).max(q.y - y1).max(0.0);
                let d = across.max(0.0).hypot(up);
                for (n, keep) in [true, q.y > deck].into_iter().enumerate() {
                    if keep && d < least[n].0 {
                        least[n] = (d, q);
                    }
                }
            }
            y += STEP;
        }
        let [(all, at), (over, at_over)] = least;
        println!(
            "U{}: least clearance {all:.2} beyond the {radius:.2} envelope (at study {at:?}); under the overhang {over:.2} \
             (at study {at_over:?})",
            k + 1
        );
        assert!(
            all >= SURVEYED - SAMPLED,
            "U{}: {all:.2}, under the survey's {SURVEYED}",
            k + 1
        );
        assert!(
            over >= SURVEYED - SAMPLED,
            "U{}: {over:.2} under the overhang, the survey's {SURVEYED}",
            k + 1
        );
    }
}
