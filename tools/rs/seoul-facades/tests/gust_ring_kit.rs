//! Kit.Updraft.Ring (the updraft's fall edges along GUST's ring, brief 66 21.37) copies block 2's band rail and eave
//! as [`build_gust`] draws them (`src/study/gust/block.rs` `build`'s `band`, `src/study/pieces/profiles.rs` `rail_prof`
//! and `eave_prof`, swept by `src/study/ring.rs` `Tower::ring`), and J's roof (`src/study/gust/blocks.rs` `JT`). Luau
//! has none of them, so Kit holds the result; this test builds GUST from its fixture's seed, takes block 2's band ring
//! segments of the rail (`Mat::Rail`) and the eave (`Mat::Giwa`), turns them into plate terms and fails when Kit.luau's
//! values drift. A failure prints the `Edges` list Kit should hold.
//!
//! Per sample row (a vertex of the rail's centre line): its plate x and y, the rail's top and the eave's top at the
//! rail's inner foot (the highest the eave stands inside the rail: a set-down's floor), both plan z; and the rail's
//! thickness and the eave's reach past the rail's centre line, across a row square to its edge. Plate terms are
//! Kit.Building's: plate x = J x + plateX, plate y = plateY - J z, J's frame block 2's own (the study's turned back by
//! its `rot`); plan z = J y + `ContextPlan.GROUND_Z` - Kit.Building's `y0`. Each face and chamfer of block 2's outline
//! is one entry, named by its compass side, from its first row to its last (the corner rows shared).
//!
//! Run: `cargo test -p seoul-facades --test gust_ring_kit` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

mod support;

use std::fmt::Write as _;
use std::fs;
use std::path::{Path, PathBuf};

use seoul_facades::names::{Helper, Mat, StudyTower};
use seoul_facades::study::gust::build_gust;
use seoul_facades::study::rng::Lcg;
use seoul_facades::study::site::SiteData;
use seoul_facades::study::{Prim, Tower};
use support::{meta, parity, read_json, tower_fixture};

/// J's index in `BLOCKS` (the third block, the study's block 2, which the junction storey stands on).
const J_BLOCK: usize = 2;

const BLOCKS_RS: &str = "tools/rs/seoul-facades/src/study/gust/blocks.rs";
const KIT_LUAU: &str = "studio/build/Kit.luau";
const CONTEXT_PLAN: &str = "studio/context/ContextPlan.luau";
const PLAN_LUAU: &str = "studio/build/Plan.luau";
/// The line closing an entry's Rail list in Kit (its rows are one deeper).
const RAIL_END: &str = "\n\t\t\t\t},";
/// Kit's line setting the ring's ceil to J's roof.
const KIT_CEIL: &str = "U.Ring.Ceil = Plan.Z_DECK_TOP";

/// Kit's values are written to this many decimals; a value within half its last place plus float noise agrees.
const DECIMALS: usize = 3;
const AGREE: f64 = 0.000_6;
/// A study point's equality and a direction's straightness, in studs.
const EXACT: f64 = 1e-9;

/// The compass sides in turn from plate east, counter-clockwise (plate y is north), one an eighth of a turn.
const SIDES: [&str; 8] = [
    "East",
    "NorthEast",
    "North",
    "NorthWest",
    "West",
    "SouthWest",
    "South",
    "SouthEast",
];

/// The repo root, three levels above this crate.
fn root() -> PathBuf {
    Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..")
}

fn read(rel: &str) -> String {
    fs::read_to_string(root().join(rel)).unwrap_or_else(|e| panic!("reading {rel}: {e}"))
}

/// The number after `prefix` on the first line of `text` that contains it, up to a `,`, `;`, space or `}`.
fn number_after(text: &str, prefix: &str, file: &str) -> f64 {
    let line = text
        .lines()
        .find(|l| l.contains(prefix))
        .unwrap_or_else(|| panic!("{file} has no line with `{prefix}`"));
    let rest = line[line.find(prefix).unwrap() + prefix.len()..].trim_start();
    let end = rest.find([',', ';', ' ', '}']).unwrap_or(rest.len());
    rest[..end]
        .trim()
        .parse()
        .unwrap_or_else(|_| panic!("{file}: `{prefix}` is not followed by a number: {line}"))
}

/// `text` from the first `start` on.
fn from<'a>(text: &'a str, start: &str, file: &str) -> &'a str {
    &text[text.find(start).unwrap_or_else(|| panic!("{file} has no `{start}`"))..]
}

/// The frame from the study's GUST to plate terms (module doc).
struct Frame {
    rot: f64,
    plate_x: f64,
    plate_y: f64,
    dz: f64,
}

impl Frame {
    fn plate(&self, p: [f64; 3]) -> [f64; 3] {
        let (c, s) = ((-self.rot).cos(), (-self.rot).sin());
        let (jx, jz) = (p[0] * c - p[2] * s, p[0] * s + p[2] * c);
        [jx + self.plate_x, self.plate_y - jz, p[1] + self.dz]
    }
}

/// One ring row: a profile's four points (the study's order).
type Row = [[f64; 3]; 4];

/// A ring of `mat` drawn through the band helper: its rows in order, the first not repeated at the end.
fn band_rings(t: &Tower, mat: Mat) -> Vec<Vec<Row>> {
    let mut rings: Vec<Vec<Row>> = Vec::new();
    let mut last: Option<Row> = None;
    for p in &t.prims {
        let Prim::RingSegment {
            mat: m, tag, corners, ..
        } = p
        else {
            continue;
        };
        if *m != mat || tag.helper != Helper::Band {
            continue;
        }
        let r0: Row = [corners[0], corners[1], corners[2], corners[3]];
        let r1: Row = [corners[4], corners[5], corners[6], corners[7]];
        if last != Some(r0) {
            rings.push(vec![r0]);
        }
        rings.last_mut().unwrap().push(r1);
        last = Some(r1);
    }
    for r in &mut rings {
        assert_eq!(r.first(), r.last(), "a band ring of {mat:?} is not closed");
        r.pop();
    }
    rings
}

/// The ring of `rings` whose lowest point `k` (a profile point index) stands at `y`.
fn ring_at(rings: Vec<Vec<Row>>, k: usize, y: f64, what: &str) -> Vec<Row> {
    let mut found: Vec<Vec<Row>> = rings
        .into_iter()
        .filter(|r| (r.iter().map(|q| q[k][1]).fold(f64::INFINITY, f64::min) - y).abs() < EXACT)
        .collect();
    assert_eq!(
        found.len(),
        1,
        "block {J_BLOCK}'s {what} ring: {} found at {y}",
        found.len()
    );
    found.pop().unwrap()
}

fn sub(a: [f64; 3], b: [f64; 3]) -> [f64; 2] {
    [a[0] - b[0], a[2] - b[2]]
}

fn unit(v: [f64; 2]) -> [f64; 2] {
    let l = v[0].hypot(v[1]);
    [v[0] / l, v[1] / l]
}

fn dot(a: [f64; 2], b: [f64; 2]) -> f64 {
    a[0] * b[0] + a[1] * b[1]
}

/// The rail's centre at a row: half way across its foot.
fn centre(r: &Row) -> [f64; 3] {
    [
        (r[0][0] + r[1][0]) / 2.0,
        (r[0][1] + r[1][1]) / 2.0,
        (r[0][2] + r[1][2]) / 2.0,
    ]
}

/// The ring's values: the rail's thickness, the eave's outer edge past the rail's centre line, and per entry its name
/// and rows (x, y, top, floor).
struct Ring {
    rail_t: f64,
    slab: f64,
    edges: Vec<(String, Vec<[f64; 4]>)>,
}

fn expected() -> Ring {
    let rs = read(BLOCKS_RS);
    let j = from(&rs, "BLOCKS:", BLOCKS_RS)
        .split("Block {")
        .nth(J_BLOCK + 1)
        .expect("J's Block entry in blocks.rs");
    let y1 = number_after(j, "y1: ", BLOCKS_RS);
    let kit = read(KIT_LUAU);
    let building = from(&kit, "Kit.Building = table.freeze({", KIT_LUAU);
    let frame = Frame {
        rot: number_after(j, "rot: ", BLOCKS_RS).to_radians(),
        plate_x: number_after(building, "plateX = ", KIT_LUAU),
        plate_y: number_after(building, "plateY = ", KIT_LUAU),
        dz: number_after(&read(CONTEXT_PLAN), "GROUND_Z = ", CONTEXT_PLAN) - number_after(building, "y0 = ", KIT_LUAU),
    };

    let fx = read_json(&tower_fixture(StudyTower::Gust.as_str()));
    let mut rng = Lcg(parity::seed(&fx, meta::SEED_START));
    let mut t = Tower::new();
    build_gust(&mut t, &mut rng, &SiteData::load().unwrap()).unwrap();
    // the rail's foot (point 0) and the eave's outer top (point 2) are lowest, at the block's top, where nothing lifts
    let rail = ring_at(band_rings(&t, Mat::Rail), 0, y1, "rail");
    let eave = ring_at(band_rings(&t, Mat::Giwa), 2, y1, "eave");
    assert_eq!(
        rail.len(),
        eave.len(),
        "the rail's and the eave's rows differ in number"
    );
    let n = rail.len();

    // per row: every point of a row lies on one line across the ring (the outline's normal, or the mitre at a
    // corner), the eave's top rising outward along it from its inner edge (point 3) to its outer (point 2); the rail's
    // thickness and the eave's reach past its centre measured along it, least at a row square to its edge
    let mut rows: Vec<[f64; 4]> = Vec::with_capacity(n);
    let (mut rail_t, mut slab) = (f64::INFINITY, f64::INFINITY);
    for i in 0..n {
        let (r, e) = (&rail[i], &eave[i]);
        let c = centre(r);
        let across = unit(sub(e[2], e[3]));
        rail_t = rail_t.min(dot(sub(r[1], r[0]), across));
        slab = slab.min(dot(sub(e[2], c), across));
        // the floor: the eave's top at the rail's inner foot (point 0), its highest inside the rail
        let s = dot(sub(r[0], e[3]), across) / dot(sub(e[2], e[3]), across);
        assert!(
            (0.0..=1.0).contains(&s),
            "row {i}: the rail's inner foot is off the eave ({s})"
        );
        let floor_y = e[3][1] + s * (e[2][1] - e[3][1]);
        let p = frame.plate(c);
        rows.push([p[0], p[1], frame.plate(r[2])[2], floor_y + frame.dz]);
    }

    // entries: a new one wherever the eave's inner edge turns (the outline's corners); row 0 starts one
    let dir = |i: usize| unit(sub(eave[(i + 1) % n][3], eave[i][3]));
    let starts: Vec<usize> = (0..n)
        .filter(|&i| {
            let (a, b) = (dir((i + n - 1) % n), dir(i));
            (a[0] * b[1] - a[1] * b[0]).abs() > EXACT || dot(a, b) < 0.0
        })
        .collect();
    assert_eq!(starts.first(), Some(&0), "row 0 is not an outline corner");
    let mut edges = Vec::with_capacity(starts.len());
    for (k, &s0) in starts.iter().enumerate() {
        let s1 = starts.get(k + 1).copied().unwrap_or(n);
        let list: Vec<[f64; 4]> = (s0..=s1).map(|i| rows[i % n]).collect();
        let mid = list[list.len() / 2];
        let ang = (mid[1] - frame.plate_y).atan2(mid[0] - frame.plate_x);
        let side = (ang / std::f64::consts::FRAC_PI_4)
            .round()
            .rem_euclid(SIDES.len() as f64) as usize;
        edges.push((SIDES[side].to_string(), list));
    }
    Ring { rail_t, slab, edges }
}

/// Kit's `Ring` block: its RailT, Slab and Edges (name and rows).
fn kit_ring(kit: &str) -> Ring {
    let updraft = from(kit, "Kit.Updraft = {", KIT_LUAU);
    let ring = from(updraft, "Ring = {", KIT_LUAU);
    let rail_t = number_after(ring, "RailT = ", KIT_LUAU);
    let slab = number_after(ring, "Slab = ", KIT_LUAU);
    let body = from(ring, "Edges = {", KIT_LUAU);
    let body = &body[..body.find("\n\t},").expect("the end of Kit.Updraft.Ring")];
    let mut edges = Vec::new();
    for chunk in body.split("Name = \"").skip(1) {
        let name = chunk[..chunk.find('"').unwrap()].to_string();
        let rail = &chunk[chunk.find("Rail = {").expect("an entry's Rail") + "Rail = {".len()..];
        let rail = &rail[..rail.find(RAIL_END).expect("the end of an entry's Rail")];
        let rows: Vec<[f64; 4]> = rail
            .split('{')
            .skip(1)
            .map(|g| {
                let v: Vec<f64> = g[..g.find('}').unwrap()]
                    .split(',')
                    .map(|x| {
                        x.trim()
                            .parse()
                            .unwrap_or_else(|_| panic!("{KIT_LUAU} Ring {name}: {g}"))
                    })
                    .collect();
                assert_eq!(v.len(), 4, "{KIT_LUAU} Ring {name}: a row is not x, y, top, floor: {g}");
                [v[0], v[1], v[2], v[3]]
            })
            .collect();
        edges.push((name, rows));
    }
    Ring { rail_t, slab, edges }
}

fn luau(e: &Ring) -> String {
    let mut s = String::new();
    writeln!(s, "\t\tRailT = {:.DECIMALS$},", e.rail_t).unwrap();
    writeln!(s, "\t\tSlab = {:.DECIMALS$},", e.slab).unwrap();
    writeln!(s, "\t\tEdges = {{").unwrap();
    for (name, rows) in &e.edges {
        writeln!(s, "\t\t\t{{").unwrap();
        writeln!(s, "\t\t\t\tName = \"{name}\",").unwrap();
        writeln!(s, "\t\t\t\tSpared = {{}},").unwrap();
        writeln!(s, "\t\t\t\tRail = {{").unwrap();
        for r in rows {
            writeln!(
                s,
                "\t\t\t\t\t{{ {:.DECIMALS$}, {:.DECIMALS$}, {:.DECIMALS$}, {:.DECIMALS$} }},",
                r[0], r[1], r[2], r[3]
            )
            .unwrap();
        }
        writeln!(s, "\t\t\t\t}},").unwrap();
        writeln!(s, "\t\t\t}},").unwrap();
    }
    writeln!(s, "\t\t}},").unwrap();
    s
}

#[test]
fn kit_ring_matches_gusts_band() {
    let kit = read(KIT_LUAU);
    let want = expected();
    let have = kit_ring(&kit);
    let same = (have.rail_t - want.rail_t).abs() <= AGREE
        && (have.slab - want.slab).abs() <= AGREE
        && have.edges.len() == want.edges.len()
        && have.edges.iter().zip(&want.edges).all(|((kn, kr), (wn, wr))| {
            kn == wn
                && kr.len() == wr.len()
                && kr
                    .iter()
                    .zip(wr)
                    .all(|(a, b)| a.iter().zip(b).all(|(x, y)| (x - y).abs() <= AGREE))
        });
    assert!(
        same,
        "{KIT_LUAU} Kit.Updraft.Ring drifted from GUST's block {J_BLOCK} band (build_gust); it should hold:\n{}",
        luau(&want)
    );
}

#[test]
fn kit_ring_ceil_is_js_roof() {
    let rs = read(BLOCKS_RS);
    let jt = number_after(&rs, "JT: f64 = ", BLOCKS_RS);
    let kit = read(KIT_LUAU);
    let building = from(&kit, "Kit.Building = table.freeze({", KIT_LUAU);
    let dz = number_after(&read(CONTEXT_PLAN), "GROUND_Z = ", CONTEXT_PLAN) - number_after(building, "y0 = ", KIT_LUAU);
    let deck_top = number_after(&read(PLAN_LUAU), "Z_DECK_TOP = ", PLAN_LUAU);
    assert!(
        (jt + dz - deck_top).abs() <= AGREE,
        "J's roof (blocks.rs JT {jt}) is not Plan.Z_DECK_TOP {deck_top} in plate terms, which Kit.Updraft.Ring's Ceil is"
    );
    assert!(kit.contains(KIT_CEIL), "{KIT_LUAU} has no `{KIT_CEIL}`");
}
