//! Package S9's entrance courts (`fills::entrance_court`) and the walks they join, on the real repo's [`SiteView`]
//! (S3's shared test view) on the Stage B footprints (S7's `facades::footprint_of`: b6's hull cut outside the drum's
//! line, the `gradeParts`), with no Site build. Each court is laid by its own rule and checked against its invariants: clear of every keep-out (each
//! owner's outline, the site's blocks, the drum and the walk, a joint off), joined to its walk (its walk end a joint off
//! a walk strip, a part between the plinth and the walk a joint off the plinth), on the grounds, its pieces on it and
//! off its door's aisle; the walk continuous round each tower (every point of its middle line paved, or where the walk
//! gives way to the plaza and its pads, `walk::plaza_span`); and every link to a tower ending on that tower's walk.
//!
//! `cargo test -p seoul-site --test courts -- --nocapture` prints each court's span, parts and pieces.
#![allow(clippy::unwrap_used, clippy::expect_used, clippy::float_cmp)]

#[path = "support/site_view.rs"]
mod site_view;

use geom::Vec2;
use kit::Kit;
use poly::Rect;
use poly::locate::{dist_poly_poly, dist_pt_poly};
use poly::spans::frange;
use seoul_core::facts::tower_key::TowerKey;
use seoul_core::{ElementId, Frames};
use seoul_site::consts::base::D_WALK;
use seoul_site::consts::base::kit_reads::COPLANAR_SET_PATH;
use seoul_site::consts::checks::BOUNDS_EPS;
use seoul_site::consts::court::{COURT_D, COURT_W};
use seoul_site::facts::{Footprint, PathLine, PieceRow};
use seoul_site::fills::entrance_court::axis::Court;
use seoul_site::fills::entrance_court::{court, strip};
use seoul_site::fills::footpath::{Ground, links, north};
use seoul_site::fills::out::Out;
use seoul_site::fills::path::Paving;
use seoul_site::fills::walk::{self, tower_edges};
use seoul_site::inputs::towers_facts::{self, TowersFacts};
use seoul_site::names::ids;
use seoul_site::names::kinds::{ENTRANCE_COURT, FOOTPATH, WALK};
use seoul_site::pieces::kinds::{BENCH, PLANTER};
use seoul_site::primaries::footprint::facades::footprint_of;
use seoul_site::primaries::view::SiteView;
use site_view::{repo, view_inputs_on};

/// Slack on a float comparison of derived plan values.
const EPS: f64 = 1e-6;
/// The step the walk's middle line is sampled at, studs (a sample within a joint of a tile is paved: the line runs
/// down the joint between two rows of tiles).
const WALK_SAMPLE: f64 = 1.0;
/// The links that end on a tower's walk: `tower_link1` on the south tower's, `tower_link2` on the north tower's, the
/// promenade's links on the north and east towers' (`fills::footpath`).
const LINK_ENDS: [&str; 4] = ["tower_link1", "tower_link2", "promenade_skygate", "promenade_needle"];

fn facts() -> TowersFacts {
    towers_facts::from_repo(&repo()).unwrap()
}

/// The Stage B footprints (S7's `facades::footprint_of`), in `TOWER_NAMES` order.
fn facts_footprints(f: &TowersFacts) -> Vec<Footprint> {
    let ctx = Frames::load(&repo()).unwrap();
    TowerKey::ALL
        .into_iter()
        .map(|t| footprint_of(f.tower(t).unwrap(), &ctx).unwrap())
        .collect()
}

fn out(kind: &str, key: &str) -> Out {
    Out::new(ElementId::of(ids::SECTION, kind, key).unwrap())
}

/// The Site's view, its paving, and each tower's walk's paths and tops (as rects), in `TOWER_NAMES` order.
struct Scene {
    view: SiteView,
    pv: Paving,
    walks: Vec<(Vec<PathLine>, Vec<Vec<Vec2>>)>,
}

fn scene(f: &TowersFacts) -> Scene {
    let view = SiteView::assemble(view_inputs_on(&repo(), facts_footprints(f))).unwrap();
    let kit = Kit::load(&repo()).unwrap();
    let pv = Paving::new(&view.facts.district, kit.number(&COPLANAR_SET_PATH).unwrap());
    let walks = (0..view.towers.len())
        .map(|fi| {
            let mut o = out(WALK, ids::tower_key(view.towers[fi]));
            walk::walks(&mut o, &view, &pv, fi, D_WALK).unwrap();
            let tops = o
                .tops()
                .map(|t| {
                    let [cx, cy, hu, hv, yaw] = t.rect;
                    Rect::new(Vec2::new(cx, cy), hu, hv, yaw).corners().to_vec()
                })
                .collect();
            (o.paths().to_vec(), tops)
        })
        .collect();
    Scene { view, pv, walks }
}

/// A court part's plan rect.
fn part_rect(c: &Court, t0: f64, t1: f64) -> Vec<Vec2> {
    let (s0, s1) = c.span;
    vec![
        c.axis.world(s0, t0),
        c.axis.world(s1, t0),
        c.axis.world(s1, t1),
        c.axis.world(s0, t1),
    ]
}

#[test]
fn each_court_stands_clear_joined_to_its_walk_and_furnished() {
    let f = facts();
    let s = scene(&f);
    let v = &s.view;
    let j = s.pv.joint;
    let owners = v.owners();
    let mut keep: Vec<&[Vec2]> = owners.iter().map(|o| o.poly.as_slice()).collect();
    keep.extend(v.blocks.iter().map(Vec::as_slice));
    for (fi, &t) in v.towers.iter().enumerate() {
        let mut o = out(ENTRANCE_COURT, ids::tower_key(t));
        let laid = court(&mut o, v, &s.pv, f.tower(t).unwrap(), &s.walks[fi].0).unwrap();
        let (c, lost) = (&laid.court, &laid.lost);
        let strips: Vec<Vec<Vec2>> = s.walks[fi].0.iter().map(strip).collect();
        let done = o
            .finish(Default::default(), &site_view_swatches(), &v.facts.district)
            .unwrap();
        let (pieces, parts): (Vec<PieceRow>, usize) = (done.facts.pieces, done.rows.parts.len());
        let own_tops: Vec<Vec<Vec2>> = done
            .facts
            .tops
            .iter()
            .map(|t| {
                let [cx, cy, hu, hv, yaw] = t.rect;
                Rect::new(Vec2::new(cx, cy), hu, hv, yaw).corners().to_vec()
            })
            .collect();
        // Every top the court lays (its parts' tiles and the walk's edge's pieces) a joint off the walk and every
        // outline.
        for r in &own_tops {
            for k in keep.iter().copied().chain(strips.iter().map(Vec::as_slice)) {
                assert!(
                    dist_poly_poly(r, k) >= j - EPS,
                    "{}: a top {r:?} within a joint of {k:?}",
                    t.key()
                );
            }
        }
        let tops: Vec<Vec<Vec2>> = own_tops.into_iter().chain(s.walks[fi].1.iter().cloned()).collect();
        // Paved from the plinth to the court's end: every sample across the span within the least piece of a court or
        // walk top (the fit round the walk's edge halves no piece below it, so a nook where two walk strips meet at an
        // angle keeps a gap under it).
        let mut worst = (0.0_f64, Vec2::ZERO);
        let end = c.parts.last().unwrap().t1;
        for tt in frange(c.face, end, WALK_SAMPLE) {
            for ss in frange(c.span.0, c.span.1, WALK_SAMPLE) {
                let q = c.axis.world(ss, tt);
                let d = tops.iter().map(|r| dist_pt_poly(q, r)).fold(f64::INFINITY, f64::min);
                if d > worst.0 {
                    worst = (d, q);
                }
            }
        }
        println!(
            "{}: {parts} parts ({} on the walk's edge), the farthest sample {:.3} off paving at {:?}",
            t.key(),
            laid.edge,
            worst.0,
            worst.1
        );
        assert!(worst.0 <= s.pv.min_piece, "{}: unpaved at {:?}", t.key(), worst.1);
        let lens: Vec<f64> = c.parts.iter().map(|p| p.t1 - p.t0).collect();
        let total = c.parts.last().unwrap().t1 - c.face;
        println!(
            "{}: span {:.2}..{:.2} ({:.2} wide), face {:.2}, walk {:.2}..{:.2}, parts {lens:.2?}, plinth to court's end \
             {total:.2}, pieces {}, lost {lost:?}",
            t.key(),
            c.span.0,
            c.span.1,
            c.span.1 - c.span.0,
            c.face,
            c.walk.0,
            c.walk.1,
            pieces.len()
        );
        assert!(c.span.1 - c.span.0 <= COURT_W + EPS);
        assert!(!c.parts.is_empty());
        let outer = c.parts.last().unwrap();
        assert!(!outer.walk_at_t1 && (outer.t1 - outer.t0) <= COURT_D + EPS);
        for p in &c.parts {
            let r = part_rect(&c, p.t0, p.t1);
            // Clear of every owner, block and walk strip, and of the drum, by a joint.
            for k in &keep {
                assert!(
                    dist_poly_poly(&r, k) >= j - EPS,
                    "{}: a part {:?} within a joint of {k:?}",
                    t.key(),
                    p
                );
            }
            for w in &strips {
                let d = dist_poly_poly(&r, w);
                assert!(d >= j - EPS, "{}: a part {p:?} {d} off the walk strip {w:?}", t.key());
            }
            assert!(r.iter().all(|q| (*q - v.root).length() > v.drum_r + j));
            // Joined: its walk end a joint off the walk.
            let near = strips
                .iter()
                .map(|w| dist_poly_poly(&r, w))
                .fold(f64::INFINITY, f64::min);
            assert!(near <= j + EPS, "{}: a part {near:.3} off its walk", t.key());
            if p.walk_at_t1 {
                let plinth = v.foundation_parts[fi]
                    .iter()
                    .map(|q| dist_poly_poly(&r, q))
                    .fold(f64::INFINITY, f64::min);
                assert!(
                    plinth <= j + EPS,
                    "{}: the inner part {plinth:.3} off the plinth",
                    t.key()
                );
            }
            // On the grounds.
            assert!(
                r.iter().all(|q| v.inside(*q, -BOUNDS_EPS)),
                "{}: a part off the grounds",
                t.key()
            );
        }
        // Its pieces stand on it, off the aisle, on the grounds.
        assert!(pieces.iter().any(|p| p.kind == PLANTER) && pieces.iter().any(|p| p.kind == BENCH));
        for p in &pieces {
            let q = c.axis.local(Vec2::new(p.at[0], p.at[1]));
            assert!(
                q.x.abs() > c.aisle && c.span.0 < q.x && q.x < c.span.1,
                "{}: {p:?} off its band",
                t.key()
            );
            assert!(
                c.parts.iter().any(|r| r.t0 < q.y && q.y < r.t1),
                "{}: {p:?} off the court",
                t.key()
            );
            assert!(v.inside(Vec2::new(p.at[0], p.at[1]), 0.0));
        }
    }
}

/// The repo's swatches.
fn site_view_swatches() -> seoul_core::finishes::Finishes {
    seoul_core::finishes::Finishes::load(&repo()).unwrap()
}

#[test]
fn the_walk_runs_round_each_tower_and_every_link_ends_on_one() {
    let f = facts();
    let s = scene(&f);
    let v = &s.view;
    let j = s.pv.joint;
    for (fi, poly) in v.foundations.iter().enumerate() {
        let tops = &s.walks[fi].1;
        let mut gaps = Vec::new();
        for e in tower_edges(poly) {
            let over = walk::plaza_span(v, e.p, e.u, j, j + D_WALK);
            for d in frange(0.0, e.ln, WALK_SAMPLE) {
                let p = e.p + e.u * d + e.n * (j + D_WALK / 2.0);
                let paved = tops.iter().any(|q| dist_pt_poly(p, q) <= j + EPS);
                let plaza = over.is_some_and(|(a, b)| a <= d && d <= b);
                if !(paved || plaza) {
                    gaps.push((p.x.round(), p.y.round()));
                }
            }
        }
        assert!(
            gaps.is_empty(),
            "{}: the walk's middle unpaved at {gaps:?}",
            v.towers[fi].key()
        );
    }
    let g = Ground::new(v, &s.pv, D_WALK);
    let mut paths = Vec::new();
    for k in 0..links::LINKS.len() {
        let mut o = out(FOOTPATH, links::LINKS[k]);
        assert!(links::link(&mut o, &g, k).unwrap().is_empty());
        paths.extend(o.paths().to_vec());
    }
    let mut o = out(FOOTPATH, ids::FOOTPATHS[1]);
    assert!(north::north(&mut o, &g).unwrap().is_empty());
    paths.extend(o.paths().to_vec());
    let sides = &v.sides;
    let towers = [sides.south, sides.north, sides.north, sides.east];
    for (name, tower) in LINK_ENDS.into_iter().zip(towers) {
        let p = paths
            .iter()
            .find(|p| p.name == name)
            .unwrap_or_else(|| panic!("no {name}"));
        let on = s
            .walks
            .iter()
            .position(|(_, tops)| tops.iter().any(|q| dist_pt_poly(p.b, q) <= j + EPS));
        println!(
            "{name} ends at ({:.1}, {:.1}) on {:?}",
            p.b.x,
            p.b.y,
            on.map(|i| v.towers[i].key())
        );
        assert_eq!(on.map(|i| v.towers[i]), Some(tower), "{name} ends off its tower's walk");
    }
}
