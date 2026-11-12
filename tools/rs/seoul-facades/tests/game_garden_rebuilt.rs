//! The park pieces the game builds properly (brief 64 item 31.3.1) on SKY GATE's ledge (`build_gate_segments` then
//! `build_park`, unturned): the lowering reports each study piece at `park::REBUILT_SITES` replaced by its own object
//! with no rows and the study-map totals unchanged, and `game::planting` writes the replacements into those pieces'
//! elements with their finishes and flags.
//!
//! - **Pines:** each trunk box is three round lengths that meet end to end, from the mirror of its head about the
//!   study box to its highest pad, the box's own height and width; every branch starts on that centre line.
//! - **Bamboo:** each culm box is one round length of the box's width from the box's foot to a top within the lean,
//!   and each crown stands on its culm's centre line.
//! - **Stepping stones:** each stone keeps its centre, sizes, height and finish, turned by at most `STONE_TURN`; the
//!   chain from the landing over the turned stones to the plinth keeps the garden plan's gap
//!   (`skygarden_plan.py`'s `STONE_GAP`) and a riser in height.
//! - **The jeongja:** its posts, ceiling, eave, light line, pyramid and finial are replaced; the rebuilt posts are
//!   round at the study's places and sizes, the roof's wedges rise from the study eave's reach at the pyramid's foot to
//!   the pyramid's top, the finial ends at the study finial's top, and no part reaches past the study's lifted
//!   eave corners.
//!
//! Run: `cargo test -p seoul-facades --test game_garden_rebuilt` (from `tools/rs`).

#![allow(clippy::unwrap_used, clippy::expect_used)]

#[path = "game_park_support/mod.rs"]
mod support;

use std::collections::BTreeMap;

use geom::Vec3;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::rows::Shape;
use seoul_facades::game::elements::ElementMap;
use seoul_facades::game::park::jeongja::{Frame, HIP_W, ROOF_RUN};
use seoul_facades::game::park::stones::STONE_TURN;
use seoul_facades::game::park::{ParkBox, REBUILT_SITES, WALK_FLAGS, park, park_boxes};
use seoul_facades::game::planting::plants::{PlantKind, plants};
use seoul_facades::game::planting::stems::{CULM_LEAN, TRUNK_TOP_SHARE, culm_under, culms};
use seoul_facades::game::planting::{finish, planting};
use seoul_facades::game::{GameOut, GameRow};
use seoul_facades::lower::finish::finish as lower_finish;
use seoul_facades::lower::{Coplanar, Family, GameObject, JEONGJA_SITES, Lowered, MapOutcome, lower};
use seoul_facades::names::Mat;
use seoul_facades::study::Tower;
use seoul_facades::study::gate::build_gate_segments;
use seoul_facades::study::park::{PS, build_park, site};
use seoul_facades::study::rng::Lcg;
use support::{kit, riser, stone_gap, unturned, values};

/// Any seed: the ledge and the park don't depend on the frames' draws.
const SEED: u32 = 1;
/// Lengths computed two ways agree this closely.
const CLOSE: f64 = 1e-6;
/// A pine trunk's lengths.
const TRUNK_LENGTHS: usize = 3;

/// The ledge with its park, its planting and its lowering.
struct Built {
    t: Tower,
    boxes: Vec<ParkBox>,
    planted: GameOut,
    lowered: Lowered,
}

fn built() -> Built {
    let mut t = Tower::default();
    let mut rng = Lcg(SEED);
    build_gate_segments(&mut t, &mut rng).unwrap();
    build_park(&mut t, &mut rng).unwrap();
    let place = unturned();
    let map = ElementMap::of(TowerKey::SkyGate, &t, &t.prims).unwrap();
    let element_of = |tag: &seoul_facades::study::PieceTag| map.element_of(tag);
    let p = park(&t, &place, &values()).unwrap();
    let planted = planting(&t, &place, &element_of).unwrap();
    let finish_of = |m: Mat| lower_finish(m, place.tower);
    let coplanar = Coplanar::read(kit()).unwrap().0;
    let lowered = lower(&t, &t.prims, &place, &finish_of, &element_of, &p.replaced, coplanar).unwrap();
    let boxes = park_boxes(&t);
    Built {
        t,
        boxes,
        planted,
        lowered,
    }
}

/// The planting's rows whose source is a study piece at `at`.
fn rows_at(b: &Built, at: u32) -> Vec<&GameRow> {
    b.planted
        .rows
        .values()
        .flatten()
        .filter(|r| r.part.tag.site == at)
        .collect()
}

/// A row's centre in the study's frame under [`unturned`]: plan (x, y, z) is study (x, -z, y).
fn study(p: Vec3) -> Vec3 {
    Vec3::new(p.x, p.z, -p.y)
}

/// A round length's two ends in the study's frame: its centre either way along its axis (its local `u`).
fn ends(row: &GameRow) -> [Vec3; 2] {
    let [yaw, pitch, roll] = row.part.angles;
    let u = geom::frame::row_rotation(geom::frame::RowAngles { yaw, pitch, roll }).column(0);
    let half = u * (row.part.size.x / 2.0);
    let (a, b) = (study(row.part.centre - half), study(row.part.centre + half));
    if a.y <= b.y { [a, b] } else { [b, a] }
}

#[test]
fn the_rebuilt_pieces_are_replaced_with_no_rows_and_the_totals_hold() {
    let b = built();
    let count = |at: u32| b.boxes.iter().filter(|x| x.site() == at).count();
    for (at, family, object) in [
        (site::PINE_TRUNKS, Family::PineTrunk, GameObject::PineTrunk),
        (site::CULMS, Family::Culm, GameObject::Culm),
        (site::STONES, Family::SteppingStone, GameObject::SteppingStone),
    ] {
        assert!(REBUILT_SITES.contains(&at));
        let line = &b.lowered.report.families[&family];
        assert_eq!(line.outcome, MapOutcome::Replaced(object));
        assert_eq!((line.pieces, line.parts), (count(at), 0), "{family:?}");
        assert!(count(at) > 0);
        let lowered = b.lowered.rows.values().flatten().filter(|r| r.tag.site == at).count();
        assert_eq!(lowered, 0, "{family:?} ships no lowered row");
    }
    // `lower` checked the totals against stage 1's; the report's pieces are every box, blob and primitive.
    let stage1 = b.t.boxes.total() + b.t.blobs.total() + b.t.prims.len();
    assert_eq!(b.lowered.report.pieces(), stage1);
    println!(
        "rebuilt: {} pine trunks, {} culms, {} stones",
        count(site::PINE_TRUNKS),
        count(site::CULMS),
        count(site::STONES)
    );
}

#[test]
fn each_pine_trunk_leans_in_three_lengths_from_its_foot_to_its_highest_pad() {
    let b = built();
    let all = plants(&b.t).unwrap();
    let pines: Vec<_> = all.iter().filter(|p| p.kind == PlantKind::Pine).collect();
    let trunks: Vec<&ParkBox> = b.boxes.iter().filter(|x| x.site() == site::PINE_TRUNKS).collect();
    assert_eq!(pines.len(), trunks.len());
    let rows = rows_at(&b, site::PINE_TRUNKS);
    assert_eq!(rows.len(), TRUNK_LENGTHS * trunks.len());
    let mut leaning = 0;
    for tb in &trunks {
        let own: Vec<_> = rows.iter().filter(|r| r.part.tag == tb.tag).collect();
        assert_eq!(own.len(), TRUNK_LENGTHS);
        let width = (tb.hi[0] - tb.lo[0]).min(tb.hi[2] - tb.lo[2]);
        for (k, r) in own.iter().enumerate() {
            assert_eq!(r.part.shape, Shape::Cyl);
            assert_eq!(r.part.finish.to_string(), finish::TRUNK);
            let across = if k + 1 < TRUNK_LENGTHS {
                width
            } else {
                width * TRUNK_TOP_SHARE
            };
            assert!((r.part.size.y - across).abs() < CLOSE && (r.part.size.z - across).abs() < CLOSE);
        }
        for pair in own.windows(2) {
            assert!(ends(pair[0])[1].distance(ends(pair[1])[0]) < CLOSE, "the lengths meet");
        }
        let (foot, head) = (ends(own[0])[0], ends(own[TRUNK_LENGTHS - 1])[1]);
        assert!((foot.y - tb.lo[1]).abs() < CLOSE && (head.y - tb.hi[1]).abs() < CLOSE);
        // The study box stands at the middle of the foot and the head.
        let mid = tb.centre();
        assert!(((foot.x + head.x) / 2.0 - mid[0]).abs() < CLOSE && ((foot.z + head.z) / 2.0 - mid[2]).abs() < CLOSE);
        let pine = pines
            .iter()
            .find(|p| p.trunk.is_some_and(|tr| tr.axis == [mid[0], mid[2]]))
            .unwrap();
        let top = pine
            .masses
            .iter()
            .max_by(|x, y| x.centre.y.total_cmp(&y.centre.y))
            .unwrap();
        assert!((head.x - top.centre.x).abs() < CLOSE && (head.z - top.centre.z).abs() < CLOSE);
        leaning += usize::from((head.x - foot.x).hypot(head.z - foot.z) > CLOSE);
        // Every branch starts on the centre line.
        let trunk = pine.trunk.unwrap();
        for r in rows_at(&b, site::PINE_PADS) {
            if r.part.finish.to_string() != finish::TRUNK || !pine.masses.iter().any(|m| m.tag == r.part.tag) {
                continue;
            }
            let from = ends(r).into_iter().fold(f64::INFINITY, |least, e| {
                let on = trunk.at(e.y);
                least.min((e.x - on.x).hypot(e.z - on.z))
            });
            assert!(from < CLOSE, "a branch starts {from} off its trunk");
        }
    }
    assert_eq!(leaning, trunks.len(), "every pine leans");
}

#[test]
fn each_culm_leans_within_the_lean_and_carries_its_crown() {
    let b = built();
    let boxes: Vec<&ParkBox> = b.boxes.iter().filter(|x| x.site() == site::CULMS).collect();
    let rows = rows_at(&b, site::CULMS);
    assert_eq!(rows.len(), boxes.len());
    let by_tag: BTreeMap<_, _> = rows.iter().map(|r| (r.part.tag, *r)).collect();
    for cb in &boxes {
        let r = by_tag[&cb.tag];
        assert_eq!(r.part.shape, Shape::Cyl);
        assert_eq!(r.part.finish.to_string(), finish::BAMBOO);
        let width = (cb.hi[0] - cb.lo[0]).min(cb.hi[2] - cb.lo[2]);
        assert!((r.part.size.y - width).abs() < CLOSE);
        let [foot, top] = ends(r);
        let mid = cb.centre();
        assert!((foot.x - mid[0]).abs() < CLOSE && (foot.z - mid[2]).abs() < CLOSE);
        assert!((foot.y - cb.lo[1]).abs() < CLOSE && (top.y - cb.hi[1]).abs() < CLOSE);
        let most = CULM_LEAN * PS + CLOSE;
        assert!((top.x - foot.x).abs() <= most && (top.z - foot.z).abs() <= most);
    }
    // Each crown's three blocks stand on its culm's centre line at their height.
    let all = culms(&b.t);
    let crowns = b.t.blobs.get(Mat::Bamboo).unwrap_or_default();
    assert!(!crowns.is_empty());
    for blob in crowns {
        let [x, y, z, ..] = blob.piece;
        let culm = culm_under(&all, Vec3::new(x, y, z)).unwrap();
        let on = Vec3::new(x, y, z) + culm.offset_at(y);
        let own: Vec<_> = b
            .planted
            .rows
            .values()
            .flatten()
            .filter(|r| r.part.tag == blob.tag)
            .collect();
        assert_eq!(own.len(), 3);
        for r in own {
            let c = study(r.part.centre);
            assert!((c.x - on.x).abs() < CLOSE && (c.z - on.z).abs() < CLOSE);
        }
    }
    println!("culms: {}, crowns: {}", boxes.len(), crowns.len());
}

/// A level box's corners across the ground, in the study's frame.
fn corners(row: &GameRow) -> Vec<[f64; 2]> {
    let [yaw, pitch, roll] = row.part.angles;
    let r = geom::frame::row_rotation(geom::frame::RowAngles { yaw, pitch, roll });
    let (u, v) = (
        r.column(0) * (row.part.size.x / 2.0),
        r.column(1) * (row.part.size.y / 2.0),
    );
    [(1.0, 1.0), (-1.0, 1.0), (-1.0, -1.0), (1.0, -1.0)]
        .map(|(a, b)| {
            let p = study(row.part.centre + u * a + v * b);
            [p.x, p.z]
        })
        .to_vec()
}

fn rect(b: &ParkBox) -> Vec<[f64; 2]> {
    vec![
        [b.hi[0], b.hi[2]],
        [b.lo[0], b.hi[2]],
        [b.lo[0], b.lo[2]],
        [b.hi[0], b.lo[2]],
    ]
}

/// The distance between two convex outlines across the ground: 0 when they touch or overlap.
fn gap(a: &[[f64; 2]], b: &[[f64; 2]]) -> f64 {
    let to_edge = |p: [f64; 2], q: &[[f64; 2]]| {
        (0..q.len())
            .map(|i| {
                let (s, e) = (q[i], q[(i + 1) % q.len()]);
                let d = [e[0] - s[0], e[1] - s[1]];
                let f = (((p[0] - s[0]) * d[0] + (p[1] - s[1]) * d[1]) / (d[0] * d[0] + d[1] * d[1])).clamp(0.0, 1.0);
                (p[0] - s[0] - d[0] * f).hypot(p[1] - s[1] - d[1] * f)
            })
            .fold(f64::INFINITY, f64::min)
    };
    let inside = |p: [f64; 2], q: &[[f64; 2]]| {
        let turns: Vec<f64> = (0..q.len())
            .map(|i| {
                let (s, e) = (q[i], q[(i + 1) % q.len()]);
                (e[0] - s[0]) * (p[1] - s[1]) - (e[1] - s[1]) * (p[0] - s[0])
            })
            .collect();
        turns.iter().all(|t| *t >= 0.0) || turns.iter().all(|t| *t <= 0.0)
    };
    if a.iter().any(|p| inside(*p, b)) || b.iter().any(|p| inside(*p, a)) {
        return 0.0;
    }
    let ab = a.iter().map(|p| to_edge(*p, b)).fold(f64::INFINITY, f64::min);
    let ba = b.iter().map(|p| to_edge(*p, a)).fold(f64::INFINITY, f64::min);
    ab.min(ba)
}

#[test]
fn the_stones_keep_their_place_and_the_chain_its_gaps() {
    let b = built();
    let boxes: Vec<&ParkBox> = b.boxes.iter().filter(|x| x.site() == site::STONES).collect();
    let rows = rows_at(&b, site::STONES);
    assert_eq!(rows.len(), boxes.len());
    let mut turned = 0;
    for (r, sb) in rows.iter().zip(&boxes) {
        assert_eq!(r.part.tag, sb.tag);
        assert_eq!(r.part.shape, Shape::Box);
        assert_eq!(r.part.finish, lower_finish(sb.mat, TowerKey::SkyGate));
        assert_eq!(r.flags, WALK_FLAGS, "a stone is a walk surface");
        let (c, mid) = (study(r.part.centre), sb.centre());
        assert!((0..3).all(|k| ([c.x, c.y, c.z][k] - mid[k]).abs() < CLOSE));
        let size = [sb.hi[0] - sb.lo[0], sb.hi[2] - sb.lo[2], sb.hi[1] - sb.lo[1]];
        let got = [r.part.size.x, r.part.size.y, r.part.size.z];
        assert!((0..3).all(|k| (got[k] - size[k]).abs() < CLOSE), "{got:?} for {size:?}");
        // Level, and turned by no more than the limit.
        let [yaw, pitch, roll] = r.part.angles;
        let u = geom::frame::row_rotation(geom::frame::RowAngles { yaw, pitch, roll }).column(0);
        assert!(u.z.abs() < CLOSE);
        let turn = u.y.abs().atan2(u.x.abs()).to_degrees();
        assert!(turn <= STONE_TURN + CLOSE, "{turn}");
        turned += usize::from(turn > CLOSE);
    }
    assert!(turned > 0, "some stone turns");
    let pick = |st: u32| b.boxes.iter().find(|x| x.site() == st).unwrap();
    let (landing, plinth) = (pick(site::LANDING), pick(site::PLINTH));
    let mut chain = vec![(rect(landing), landing.top())];
    chain.extend(rows.iter().zip(&boxes).map(|(r, sb)| (corners(r), sb.top())));
    chain.push((rect(plinth), plinth.top()));
    let mut widest: f64 = 0.0;
    for pair in chain.windows(2) {
        let g = gap(&pair[0].0, &pair[1].0);
        widest = widest.max(g);
        assert!(g <= stone_gap() * PS + CLOSE, "two steps of the chain are {g} apart");
        assert!((pair[0].1 - pair[1].1).abs() <= riser() + CLOSE);
    }
    println!("stones: {} ({turned} turned), widest water {widest}", rows.len());
}

/// A row's reach either way along each study axis: half its box's extent.
fn reach(row: &GameRow) -> [f64; 3] {
    let [yaw, pitch, roll] = row.part.angles;
    let r = geom::frame::row_rotation(geom::frame::RowAngles { yaw, pitch, roll });
    let s = row.part.size;
    let axes = [r.column(0) * s.x, r.column(1) * s.y, r.column(2) * s.z];
    let half = |k: usize| axes.iter().map(|a| [a.x, a.y, a.z][k].abs()).sum::<f64>() / 2.0;
    // Plan (x, y, z) is study (x, -z, y).
    [half(0), half(2), half(1)]
}

#[test]
fn the_jeongja_is_rebuilt_at_the_studys_footprint_and_height() {
    let b = built();
    let pieces = b.boxes.iter().filter(|x| JEONGJA_SITES.contains(&x.site())).count()
        + b.t
            .prims
            .iter()
            .filter(|p| JEONGJA_SITES.contains(&p.tag().site))
            .count();
    let line = &b.lowered.report.families[&Family::JeongjaPiece];
    assert_eq!(line.outcome, MapOutcome::Replaced(GameObject::Jeongja));
    assert_eq!((line.pieces, line.parts), (pieces, 0));
    assert!(JEONGJA_SITES.iter().all(|s| REBUILT_SITES.contains(s)));
    let lowered = b.lowered.rows.values().flatten();
    assert_eq!(lowered.filter(|r| JEONGJA_SITES.contains(&r.tag.site)).count(), 0);
    // The plinth, the floor and the centre block stay as drawn.
    for at in [site::PLINTH, site::FLOOR, site::CENTRE_BLOCK] {
        assert_eq!(
            b.lowered.rows.values().flatten().filter(|r| r.tag.site == at).count(),
            1
        );
    }
    let f = Frame::of(&b.t).unwrap();
    let rows: Vec<&GameRow> = JEONGJA_SITES.iter().flat_map(|s| rows_at(&b, *s)).collect();
    let elements: Vec<_> = b
        .planted
        .rows
        .iter()
        .filter(|(_, rs)| rs.iter().any(|r| JEONGJA_SITES.contains(&r.part.tag.site)))
        .collect();
    assert_eq!(elements.len(), 1, "the jeongja is one element's");
    // Round posts at the study's places and sizes.
    let posts = rows_at(&b, site::POSTS);
    assert_eq!(posts.len(), f.posts.len());
    for (r, p) in posts.iter().zip(&f.posts) {
        assert_eq!(r.part.shape, Shape::Cyl);
        let (c, mid) = (study(r.part.centre), p.centre());
        assert!((0..3).all(|k| ([c.x, c.y, c.z][k] - mid[k]).abs() < CLOSE));
        assert!((r.part.size.x - (p.hi[1] - p.lo[1])).abs() < CLOSE);
        assert!((r.part.size.y - (p.hi[0] - p.lo[0])).abs() < CLOSE);
    }
    // The roof: a wedge a face a ring, from the eave's reach at the pyramid's foot to the pyramid's top.
    let wedges: Vec<_> = rows.iter().filter(|r| r.part.shape == Shape::Wedge).collect();
    assert_eq!(wedges.len(), 4 * ROOF_RUN.len());
    let rings = f.rings();
    assert!((rings[0][0] - f.eave_half()).abs() < CLOSE && (rings[0][1] - f.roof.lo[1]).abs() < CLOSE);
    assert!((rings[rings.len() - 1][1] - f.roof.hi[1]).abs() < CLOSE);
    assert!(rings.windows(2).all(|p| p[1][0] < p[0][0] && p[1][1] > p[0][1]));
    let pitch = |p: &[[f64; 2]]| (p[1][1] - p[0][1]) / (p[0][0] - p[1][0]);
    assert!(
        rings.windows(3).all(|p| pitch(&p[1..]) > pitch(&p[..2])),
        "flatter at the eave"
    );
    // Nothing reaches past the eave but the tips, nor above the study finial's top.
    let [cx, cz] = f.centre;
    let (mut out, mut top): (f64, f64) = (0.0, f64::NEG_INFINITY);
    for r in &rows {
        let (c, h) = (study(r.part.centre), reach(r));
        out = out.max((c.x - cx).abs() + h[0]).max((c.z - cz).abs() + h[2]);
        top = top.max(c.y + h[1]);
    }
    // A tip is a bar on the corner's diagonal: its box reaches its width past its centre line.
    assert!(out <= f.eave_whole.hi[0] - cx + HIP_W + CLOSE, "{out}");
    assert!(
        top <= f.finial.hi[1] + CLOSE,
        "{top} over the study's {}",
        f.finial.hi[1]
    );
    println!(
        "jeongja: {pieces} study pieces replaced by {} parts ({} wedges), eave half {}, top {top}",
        rows.len(),
        wedges.len(),
        f.eave_half()
    );
}
