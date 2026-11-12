//! Package P11 against the Python (design section 9): the Roof's exported facts given the Python's own inputs, and
//! decision A10's invariant on the envelopes. The dump (`oracle/dump_p11.py`, or the file `SEOUL_ORACLE_P11` names)
//! carries the seats and params (the test builds the Shell from them), the end frames, the spine curves, the band
//! outlines, the shoes and JOINT_TOL, so the sidecar holds the fingerprint of no repo input and the fixture is never
//! stale. It reads the committed dump, or a new one:
//!   python3 -I tools/rs/seoul-roof/oracle/dump_p11.py <repo> <out.json>
//!   SEOUL_ORACLE_P11=<out.json> cargo test -p seoul-roof -p seoul-towers --test p11_oracle -- --nocapture
//!
//! - Parity (values within [`VALUE_TOL`], structure exact): `springs_of`, `roof_edge` per tower, `roof_return_of`,
//!   `dry_zone_of` (the pieces' count and points) and `depth_max`.
//! - Invariant (A10, envelopes clear shoes): no member box meets a shoe's box by the Python's own rule
//!   (`seoul_roof_envelopes.meets` at JOINT_TOL: overlap by more than JOINT_TOL in z and on every plan axis); no shell
//!   prism overlaps a slot or shoe footprint in plan by more than `LENGTH_EPS` (rounding on a shared side); and the
//!   prisms cover the domain exactly: their areas and the outline's disjoint parts under the footprints add up to the
//!   outline's area, within `AREA_EPS` per piece (`subtract_all` leaves out a piece of at most that as rounding), and
//!   each region alike. The slots are stand-ins (each band outline's hull grown by
//!   `slot_w`, over the envelopes' band): P8's `roof.slot.<T>` isn't in this worktree. The counts by role print beside
//!   Python's (no parity: A10 changes the rule).
#![allow(clippy::unwrap_used, clippy::expect_used)]

use std::collections::BTreeMap;
use std::path::Path;

use geom::pymath::hypot;
use geom::{Solid, Vec2, Vec3};
use keepout::{Clearance, KeepOut};
use poly::convex::clip_convex;
use poly::convex::convex_hull;
use poly::difference::subtract_all;
use poly::eps::MITRE_LIMIT;
use poly::eps::{AREA_EPS, LENGTH_EPS};
use poly::offset::offset_convex;
use poly::polygon::area;
use poly::polygon::rect_corners;
use seoul_core::consts::RoofDims;
use seoul_core::facts::shell::{ChainSource, ChainVertex, Seat, ShellData, ShellParams};
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::facts::{
    EndFrame, EndSide, EnvelopeRole, MemberFace, MemberSection, Plane, RoofEnvelope, RoofSpring, ShoePair, SpineCurve,
    SpringRole, Truss,
};
use seoul_core::oracle::{self, OracleInput};
use seoul_roof::envelopes::tiles::regions;
use seoul_roof::envelopes::{envelopes, footprint, role_name, shoe_keep_outs};
use seoul_roof::facts::{depth_max, roof_facts};
use seoul_roof::names::ids;
use seoul_roof::names::keepout::{SLOT, class};
use seoul_roof::names::kinds::SLOT as SLOT_KIND;
use seoul_roofshell::consts::EPS;
use seoul_roofshell::{ShellEval, build_shell};
use serde_json::Value;

/// The environment variable naming a dump to read instead of [`FIXTURE`].
const ENV: &str = "SEOUL_ORACLE_P11";
/// The committed dump, whole (under 100 KB).
const FIXTURE: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/tests/fixtures/p11.json");
/// The fixture's name in a STALE line.
const NAME: &str = "p11";
/// The repo inputs the test reads: none (module doc).
const INPUTS: [OracleInput; 0] = [];
/// The repo, which the empty [`INPUTS`] never read.
const REPO: &str = concat!(env!("CARGO_MANIFEST_DIR"), "/../../..");
/// Values: the design's parity (section 9), 1e-9.
const VALUE_TOL: f64 = 1e-9;

fn f(v: &Value) -> f64 {
    v.as_f64().expect("a number")
}
fn p2(v: &Value) -> Vec2 {
    Vec2::new(f(&v[0]), f(&v[1]))
}
fn p3(v: &Value) -> Vec3 {
    Vec3::new(f(&v[0]), f(&v[1]), f(&v[2]))
}
fn arr(v: &Value) -> &Vec<Value> {
    v.as_array().expect("an array")
}
fn key(v: &Value) -> TowerKey {
    serde_json::from_value(v.clone()).expect("a tower key")
}
fn close(got: f64, want: f64, what: &str) {
    assert!((got - want).abs() <= VALUE_TOL, "{what}: Rust {got:?}, Python {want:?}");
}
fn close3(got: Vec3, want: Vec3, what: &str) {
    close(got.x, want.x, what);
    close(got.y, want.y, what);
    close(got.z, want.z, what);
}

/// The dump, or `None` when the fixture is stale (never, with no inputs).
fn dump() -> Option<Value> {
    let path = std::env::var(ENV).unwrap_or_else(|_| FIXTURE.to_owned());
    if !oracle::fresh(NAME, Path::new(FIXTURE), Path::new(REPO), &INPUTS).unwrap() {
        return None;
    }
    Some(serde_json::from_str(&std::fs::read_to_string(path).unwrap()).unwrap())
}

fn params(v: &Value) -> ShellParams {
    let opt = |k: &str| v[k].as_f64();
    ShellParams {
        centre_z: f(&v["centre_z"]),
        mouth_crown_z: f(&v["mouth_crown_z"]),
        mouth_r: f(&v["mouth_r"]),
        crown_power: f(&v["crown_power"]),
        arch_power: f(&v["arch_power"]),
        arch_ease: f(&v["arch_ease"]),
        smooth_max: f(&v["smooth_max"]),
        smooth_grid: v["smooth_grid"].as_u64().unwrap() as usize,
        normal_step: f(&v["normal_step"]),
        focus_back: f(&v["focus_back"]),
        rib_pitch: f(&v["rib_pitch"]),
        fan_ref: f(&v["fan_ref"]),
        fan_max: v["fan_max"].as_u64().unwrap() as usize,
        outline_band: f(&v["outline_band"]),
        outline_slope: f(&v["outline_slope"]),
        arrival_axis: opt("arrival_axis"),
        landing_gap: opt("landing_gap"),
        landing_depth: opt("landing_depth"),
        landing_width: opt("landing_width"),
        landing_margin: opt("landing_margin"),
    }
}

/// A dumped seat (its chain untagged: the Shell reads no tags).
fn seat(v: &Value) -> Seat {
    let t = &v["truss"];
    Seat {
        key: key(&v["key"]),
        truss: Truss {
            angle: f(&t["angle"]),
            z: f(&t["z"]),
            w: f(&t["w"]),
            h: f(&t["h"]),
        },
        spine_section: section(&v["spine_section"]),
        spring: p2(&v["spring"]),
        spring_z: f(&v["spring_z"]),
        deck_z: f(&v["deck_z"]),
        face: arr(&v["face"]).iter().map(p2).collect(),
        edge: arr(&v["edge"])
            .iter()
            .map(|p| ChainVertex {
                p: p2(p),
                source: ChainSource::Bridge,
            })
            .collect(),
        members: arr(&v["members"])
            .iter()
            .map(|m| MemberFace {
                id: String::new(),
                a: p2(&m["a"]),
                b: p2(&m["b"]),
                out: p2(&m["out"]),
                z0: f(&m["z0"]),
                z1: f(&m["z1"]),
            })
            .collect(),
    }
}

fn section(v: &Value) -> MemberSection {
    MemberSection {
        w: f(&v[0]),
        h: f(&v[1]),
    }
}

fn shell(d: &Value) -> ShellData {
    let seats = arr(&d["seats"]).iter().map(seat).collect();
    build_shell(p2(&d["root"]), seats, params(&d["params"])).unwrap()
}

/// The end frames per tower in seat order (left, right), their planes square to their dirs (the facts read none).
fn frames(d: &Value, s: &ShellData) -> Vec<[EndFrame; 2]> {
    let frame = |t: TowerKey, side: EndSide| {
        let role = match side {
            EndSide::Left => "edge_l",
            EndSide::Right => "edge_r",
        };
        let v = arr(&d["end_frames"])
            .iter()
            .find(|v| key(&v["tower"]) == t && v["role"] == role)
            .expect("the tower's end frame");
        let (point, dir) = (p3(&v["face"]), p2(&v["dir"]));
        EndFrame {
            tower: t,
            side,
            point,
            dir,
            plane: Plane {
                point,
                normal: Vec3::new(dir.x, dir.y, 0.0),
            },
        }
    };
    s.seats
        .iter()
        .map(|q| [frame(q.key, EndSide::Left), frame(q.key, EndSide::Right)])
        .collect()
}

fn spring_role(v: &Value) -> SpringRole {
    match v.as_str().unwrap() {
        "spine" => SpringRole::Spine,
        "edge_l" => SpringRole::EdgeL,
        "edge_r" => SpringRole::EdgeR,
        other => panic!("no spring role {other}"),
    }
}

fn spring(v: &Value) -> RoofSpring {
    RoofSpring {
        tower: key(&v["tower"]),
        role: spring_role(&v["role"]),
        point: p3(&v["point"]),
        dir: p2(&v["dir"]),
        section: section(&v["section"]),
    }
}

#[test]
fn the_facts_match_the_python() {
    let Some(d) = dump() else { return };
    let s = shell(&d);
    let facts = roof_facts(&s, &frames(&d, &s)).unwrap();
    let want: Vec<RoofSpring> = arr(&d["springs"]).iter().map(spring).collect();
    assert_eq!(facts.springs.len(), want.len(), "the springs");
    for (g, w) in facts.springs.iter().zip(&want) {
        let at = format!("{:?} {:?} spring", g.tower, g.role);
        assert_eq!((g.tower, g.role), (w.tower, w.role), "{at}");
        close3(g.point, w.point, &at);
        close(g.dir.x, w.dir.x, &at);
        close(g.dir.y, w.dir.y, &at);
        close(g.section.w, w.section.w, &at);
        close(g.section.h, w.section.h, &at);
    }
    for (g, w) in facts.edges.iter().zip(arr(&d["edges"])) {
        assert_eq!(g.tower, key(&w["tower"]), "the edges' order");
        assert_eq!(g.chain.len(), arr(&w["chain"]).len(), "{:?}'s edge chain", g.tower);
        for (p, q) in g.chain.iter().zip(arr(&w["chain"])) {
            close3(*p, p3(q), "an edge chain point");
        }
    }
    let r = &d["return"];
    assert_eq!(facts.ret.tower, key(&r["tower"]), "the return's tower");
    for (p, q) in facts.ret.points.iter().zip(arr(&r["points"])) {
        close3(*p, p3(q), "the return's ends");
    }
    close(facts.ret.section.w, f(&r["section"][0]), "the return's section");
    close(facts.ret.section.h, f(&r["section"][1]), "the return's section");
    let z = &d["dry_zone"];
    assert_eq!(
        facts.dry_zone.polygons.len(),
        arr(&z["polygons"]).len(),
        "the dry zone's pieces"
    );
    for (g, w) in facts.dry_zone.polygons.iter().zip(arr(&z["polygons"])) {
        assert_eq!(g.len(), arr(w).len(), "a dry zone piece's points");
        for (p, q) in g.iter().zip(arr(w)) {
            close(p.x, f(&q[0]), "a dry zone point");
            close(p.y, f(&q[1]), "a dry zone point");
        }
    }
    close(facts.dry_zone.z_min, f(&z["z_min"]), "the dry zone's floor");
    close(facts.dry_zone.z_max, f(&z["z_max"]), "the dry zone's underside");
    close(facts.dry_zone.z_top, f(&z["z_top"]), "the dry zone's top");
    close(depth_max(&s), f(&d["depth_max"]), "depth_max");
    println!(
        "p11 facts: {} springs, {} edges, the return and {} dry zone pieces match the Python within {VALUE_TOL:e}",
        facts.springs.len(),
        facts.edges.len(),
        facts.dry_zone.polygons.len()
    );
}

/// A dumped box.
fn envelope(v: &Value, role: EnvelopeRole) -> RoofEnvelope {
    RoofEnvelope {
        id: v["Id"].as_str().unwrap().to_owned(),
        role,
        c: p3(&v["C"]),
        s: p3(&v["S"]),
        yaw: f(&v["Yaw"]),
    }
}

/// `seoul_roof_envelopes._plan_overlap`: the least overlap of two convex plan polygons over their sides' normals.
fn plan_overlap(a: &[Vec2], b: &[Vec2]) -> f64 {
    let mut least = f64::INFINITY;
    for poly in [a, b] {
        let n = poly.len();
        for k in 0..n {
            let e = poly[(k + 1) % n] - poly[k];
            let ln = hypot(e.x, e.y);
            if ln < EPS {
                continue;
            }
            let axis = Vec2::new(-e.y / ln, e.x / ln);
            let span = |p: &[Vec2]| {
                p.iter()
                    .map(|q| axis.dot(*q))
                    .fold((f64::INFINITY, f64::NEG_INFINITY), |(lo, hi), v| (lo.min(v), hi.max(v)))
            };
            let ((a0, a1), (b0, b1)) = (span(a), span(b));
            least = least.min(a1.min(b1) - a0.max(b0));
        }
    }
    least
}

fn rect(e: &RoofEnvelope) -> [Vec2; 4] {
    rect_corners(Vec2::new(e.c.x, e.c.y), e.s.x, e.s.y, e.yaw)
}

/// `seoul_roof_envelopes.meets(a, b, tol)`.
fn meets(a: &RoofEnvelope, b: &RoofEnvelope, tol: f64) -> bool {
    let dz = (a.c.z + a.s.z / 2.0).min(b.c.z + b.s.z / 2.0) - (a.c.z - a.s.z / 2.0).max(b.c.z - b.s.z / 2.0);
    dz > tol && plan_overlap(&rect(a), &rect(b)) > tol
}

/// The slot stand-ins (module doc).
fn slots(d: &Value) -> Vec<KeepOut> {
    let (z0, z1) = (f(&d["envelope_band"][0]), f(&d["envelope_band"][1]));
    let mut out = Vec::new();
    for (t, outlines) in d["band_outlines"].as_object().unwrap() {
        let owner = ids::roof(SLOT_KIND, t).unwrap();
        for o in arr(outlines) {
            let pts: Vec<Vec2> = arr(o).iter().map(p2).collect();
            let grown = offset_convex(&convex_hull(&pts).unwrap(), f(&d["slot_w"]), MITRE_LIMIT).unwrap();
            let prism = Solid::Prism(geom::solid::Prism::new(&grown, z0, z1).unwrap());
            out.push(
                KeepOut::inflated(
                    owner.clone(),
                    class(SLOT).unwrap(),
                    &prism,
                    Clearance::new("SLOT_W", 0.0).unwrap(),
                )
                .unwrap(),
            );
        }
    }
    out
}

#[test]
fn the_envelopes_clear_the_shoes() {
    let Some(d) = dump() else { return };
    let s = shell(&d);
    let curves: Vec<SpineCurve> = arr(&d["curves"])
        .iter()
        .map(|c| SpineCurve {
            tower: key(&c["tower"]),
            spring: p3(&c["spring"]),
            points: arr(&c["points"]).iter().map(p3).collect(),
            section: section(&c["section"]),
        })
        .collect();
    let pairs: Vec<ShoePair> = arr(&d["shoe_pairs"])
        .iter()
        .map(|p| ShoePair {
            envelope: envelope(&p["shoe"], EnvelopeRole::Shoe),
            spring: spring(&p["spring"]),
        })
        .collect();
    assert!(!pairs.is_empty(), "the dump has a shoe to clear");
    let joint_tol = f(&d["joint_tol"]);
    let shoes = shoe_keep_outs(&pairs, joint_tol).unwrap();
    let slot = slots(&d);
    let got = envelopes(&s, &curves, &slot, &shoes).unwrap();
    for e in &got.members {
        for p in &pairs {
            assert!(
                !meets(e, &p.envelope, joint_tol),
                "{} meets shoe {} by more than JOINT_TOL {joint_tol}",
                e.id,
                p.envelope.id
            );
        }
    }
    let footprints: Vec<Vec<Vec2>> = slot.iter().chain(&shoes).map(|k| footprint(k).unwrap()).collect();
    for t in &got.shell {
        for fp in &footprints {
            let o = plan_overlap(t.prism.polygon(), fp);
            assert!(o <= LENGTH_EPS, "tile {} overlaps a footprint by {o}", t.id);
        }
    }
    let (tiles, removed, outline) = partition(&s, &footprints);
    let shell_area: f64 = got.shell.iter().map(|t| area(t.prism.polygon())).sum();
    let slack = AREA_EPS * (tiles + removed.1 + 1) as f64;
    assert!(
        (shell_area + removed.0 - outline).abs() <= slack,
        "the tiles ({shell_area}) and the footprints' parts ({}) don't make the outline ({outline})",
        removed.0
    );
    assert_eq!(tiles, got.shell.len(), "a tile per piece");
    let mut counts: BTreeMap<&str, usize> = BTreeMap::new();
    for e in &got.members {
        *counts.entry(role_name(e.role).unwrap()).or_default() += 1;
    }
    counts.insert(role_name(EnvelopeRole::Shell).unwrap(), got.shell.len());
    println!(
        "p11 envelopes: {} member boxes clear {} shoe(s) (meets at JOINT_TOL {joint_tol}); {} shell prisms cover the \
         domain ({:.3} of the outline's {outline:.3} square studs less {:.3} under footprints, within {slack:e}); \
         Rust {counts:?}, Python {}",
        got.members.len(),
        pairs.len(),
        got.shell.len(),
        shell_area,
        removed.0,
        d["envelope_counts"]
    );
}

/// The shell's partition, independently of the tiles: each region's pieces less the footprints (their count), the
/// region's parts under the footprints as disjoint pieces (each footprint's part less the earlier footprints: their
/// area and count), and the outline's area. Each region's pieces and parts make it up within `AREA_EPS` each.
fn partition(s: &ShellData, footprints: &[Vec<Vec2>]) -> (usize, (f64, usize), f64) {
    let cutters: Vec<&[Vec2]> = footprints.iter().map(Vec::as_slice).collect();
    let (mut pieces, mut under, mut count) = (0, 0.0, 0);
    let mut regions_area = 0.0;
    let list = regions(s).unwrap();
    for r in &list {
        let kept = subtract_all(&r.polygon, &cutters);
        let mut parts = 0.0;
        let mut n = 0;
        for (i, c) in cutters.iter().enumerate() {
            let inside = clip_convex(&r.polygon, c);
            if inside.len() < 3 || area(&inside) <= AREA_EPS {
                continue;
            }
            for q in subtract_all(&inside, &cutters[..i]) {
                parts += area(&q);
                n += 1;
            }
        }
        let made: f64 = kept.iter().map(|q| area(q)).sum::<f64>() + parts;
        let a = area(&r.polygon);
        assert!(
            (made - a).abs() <= AREA_EPS * (kept.len() + n + 1) as f64,
            "a region of {a} square studs is made of {made}"
        );
        pieces += kept.len();
        under += parts;
        count += n;
        regions_area += a;
    }
    let outline = area(&s.outline(RoofDims::EDGE_SAMPLES as usize).unwrap());
    assert!(
        (regions_area - outline).abs() <= AREA_EPS * (list.len() + 1) as f64,
        "the regions ({regions_area}) don't make the outline ({outline})"
    );
    (pieces, (under, count), outline)
}
