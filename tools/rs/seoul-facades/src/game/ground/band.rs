//! The plinth's band and the street entrance (the plan's section 8 items 1, 2 and 8).
//!
//! The study's plinth (`collar`, html line 455) is five stone prisms from the street to 12 over the collar's outline 25
//! proud of block 0, less the drum face's open run and the junction bay. Inside block 0's glass it is the hall, so it is
//! lowered as its band outside the glass only: a strip 25 deep along each side (on the drum face only out to its
//! returns) and a kite at each corner where two strips' offset lines meet. The one street entrance is a cut 14 wide
//! through the band, square to the main-face bay (not on the drum face) whose middle is nearest today's entrance, under
//! that bay's X; the street runs through it into the hall at 0, and a paved forecourt the canopy's width stands before
//! it with a bench each side.

use geom::Vec2;

use super::geo::{self, Edge, area, plan2, slab, upright};
use super::today::TODAY_FLOOR_T;
use super::{Acc, Ctx, M_ENTRANCE, M_PLINTH, SEAT, SOLID, StudyChange, StudyWall};
use crate::lower::error::Result;
use crate::names::{ElementKind, Helper};
use seoul_core::facts::tower_key::TowerKey;

/// How far the collar stands proud of block 0 (html line 233, `offset(poly, 25)`): the band's depth.
pub(crate) const PROUD: f64 = 25.0;
/// The plinth's top (html line 455).
pub(crate) const PLINTH_TOP: f64 = 12.0;
/// The collar's glass's top (html line 421, `y1 = 110`).
pub(crate) const GLASS_TOP: f64 = 110.0;
/// A main side's bay length (html line 461, `f.L / 75`).
pub(crate) const BAY: f64 = 75.0;
/// The fewest bays on a side (html line 461).
pub(crate) const MIN_BAYS: f64 = 1.0;
/// Block 0's recess, the junction bay's set-back (html lines 527, 644 and 801: 18 on all three towers).
const REC: f64 = 18.0;
/// A pier's half width, which the glass's junction run ends inside (html line 432, `bay.r0 - 10`).
pub(crate) const PIER_HALF: f64 = 10.0;
/// The clip behind the drum face's line (html lines 452 and 453, `-0.5`).
const CLIP_SET: f64 = 0.5;
/// The entrance's width (`seoul_towers_layout.py` `ENTRANCE_W`, the brief's 14).
pub(crate) const ENTRANCE_W: f64 = 14.0;
/// The forecourt's width, the canopy's (`seoul_towers_layout.py` `CANOPY_W`).
const FORECOURT_W: f64 = 30.0;
/// The forecourt's depth out from the band: the band's own (the builder's call: the brief gives none; the band's
/// depth reads as its continuation and holds the study's bench square to the face).
const FORECOURT_D: f64 = PROUD;
/// The study's terrace bench (html line 839): its length, height and depth, its centre over the terrace's slab, and
/// the deck's top over the slab (html line 819, `ty + 2.3` and `0.6`).
const BENCH: [f64; 3] = [18.0, 1.0, 4.0];
const BENCH_Y: f64 = 4.0;
const DECK_TOP: f64 = 2.6;
/// Half: a middle.
const HALF: f64 = 2.0;
/// The paving (`Kit.SeoulTowers.Finish.TowerPave`), the plinth's stone (`TowerConcrete`) and the benches' oak
/// (`TowerOak`).
const PAVE: &str = "K:SeoulTowers.TowerPave";
pub(crate) const STONE: &str = "K:SeoulTowers.TowerConcrete";
const OAK: &str = "K:SeoulTowers.TowerOak";
/// What the entrance needs opened in the hall's glass.
const GLASS_OPENING: &str = "the hall's glass (collarGlass) at the street entrance";

/// The element of the plinth's band, the entrance and the colonnade.
pub(crate) const B_PLINTH: u32 = 0;
pub(crate) const B_COLONNADE: u32 = 1;
const B_ENTRANCE: u32 = 2;

/// The html line of each tower's `collar` call: the site of every ground-level row standing for the collar.
pub(crate) fn collar_site(tower: TowerKey) -> u32 {
    match tower {
        TowerKey::Gust => 633,
        TowerKey::Needle => 793,
        TowerKey::SkyGate => 920,
    }
}

/// Where the entrance is: block 0's edge and the middle of its cut along it.
#[derive(Clone, Copy, Debug, PartialEq)]
pub(crate) struct Entrance {
    /// The edge.
    pub edge: usize,
    /// The cut's middle along it.
    pub uc: f64,
    /// The forecourt's middle, at the street.
    pub court: geom::Vec3,
}

/// The pier bays of an edge (html line 461).
pub(crate) fn bays(f: &Edge) -> f64 {
    if f.main {
        MIN_BAYS.max((f.l / BAY).round())
    } else {
        MIN_BAYS
    }
}

/// The study quad `[u0, u1] x [d0, d1]` on edge `f`, in plan.
pub(crate) fn quad(ctx: &Ctx, f: &Edge, u: [f64; 2], d: [f64; 2]) -> Vec<Vec2> {
    geo::ccw(vec![
        plan2(ctx.place, f.at(u[0], d[0])),
        plan2(ctx.place, f.at(u[1], d[0])),
        plan2(ctx.place, f.at(u[1], d[1])),
        plan2(ctx.place, f.at(u[0], d[1])),
    ])
}

/// The edge before edge `k`.
fn prev<'a>(ctx: &'a Ctx, k: usize) -> &'a Edge {
    &ctx.edges[(k + ctx.edges.len() - 1) % ctx.edges.len()]
}

/// The collar's outline's corner `k` (the study's `offset(poly, 25)`), study frame.
fn miter(ctx: &Ctx, k: usize) -> [f64; 2] {
    geo::offset(&ctx.edges, PROUD)[k]
}

/// The corner `k`'s kite between the band strips of the edge before it and edge `k`, in plan.
fn kite(ctx: &Ctx, k: usize) -> Vec<Vec2> {
    let (f, p) = (&ctx.edges[k], prev(ctx, k));
    let o = miter(ctx, k);
    geo::ccw(
        [f.a, p.at(p.l, PROUD), o, f.at(0.0, PROUD)]
            .iter()
            .map(|q| plan2(ctx.place, *q))
            .collect(),
    )
}

/// The entrance: the middle of the main-face bay off the drum face nearest today's entrance (its keep-clear's
/// centroid).
fn entrance(ctx: &Ctx) -> Entrance {
    let ent = ctx.today.entrance;
    let n = ent.len() as f64;
    let c = Vec2::new(
        ent.iter().map(|p| p[0]).sum::<f64>() / n,
        ent.iter().map(|p| p[1]).sum::<f64>() / n,
    );
    let mut best = (
        f64::INFINITY,
        Entrance {
            edge: 0,
            uc: 0.0,
            court: geom::Vec3::ZERO,
        },
    );
    for f in ctx.edges.iter().filter(|f| f.main && f.i != ctx.bay.i) {
        let nb = bays(f);
        let mut j = 0.0;
        while j < nb {
            let uc = f.l * (j + 1.0 / HALF) / nb;
            let dist = (plan2(ctx.place, f.at(uc, PROUD)) - c).length();
            if dist < best.0 {
                let court = geo::plan(ctx.place, f.at(uc, PROUD + FORECOURT_D / HALF), 0.0);
                best = (dist, Entrance { edge: f.i, uc, court });
            }
            j += 1.0;
        }
    }
    best.1
}

/// The band's strips along edge `f`: its whole length, the drum face to its returns, the entrance's edge either side
/// of the cut.
fn spans(ctx: &Ctx, f: &Edge, ent: &Entrance) -> Vec<[f64; 2]> {
    if f.i == ctx.bay.i {
        vec![[0.0, ctx.bay.ur0], [ctx.bay.ur1, f.l]]
    } else if f.i == ent.edge {
        let h = ENTRANCE_W / HALF;
        vec![[0.0, ent.uc - h], [ent.uc + h, f.l]]
    } else {
        vec![[0.0, f.l]]
    }
}

/// Builds the band, the entrance's cut, forecourt and benches; records the plinth's and the cut's changes, the hall's
/// glass as the walks' wall and the opening the entrance needs in it.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc) -> Result<Entrance> {
    let site = collar_site(ctx.tower);
    let ent = entrance(ctx);
    let mut band_area = 0.0;
    for k in 0..ctx.edges.len() {
        let f = ctx.edges[k];
        let id = ctx.id(ElementKind::Collar, B_PLINTH, k as u32);
        acc.model(id, &[M_PLINTH]);
        let mut pieces: Vec<Vec<Vec2>> = spans(ctx, &f, &ent)
            .into_iter()
            .filter(|u| u[1] > u[0])
            .map(|u| quad(ctx, &f, u, [0.0, PROUD]))
            .collect();
        pieces.push(kite(ctx, k));
        for p in pieces {
            band_area += area(&p);
            let tag = acc.tag(Helper::Collar, site);
            for row in slab(&p, 0.0, PLINTH_TOP, STONE, tag)? {
                acc.push(id, row, SOLID, None);
            }
        }
    }
    acc.g.changes.push(StudyChange::PlinthBand {
        builder: acc.builder,
        site,
        study_area: study_area(ctx),
        band_area,
    });
    acc.g.outline = ctx.outline();
    entrance_rows(ctx, acc, &ent, site)?;
    glass_walls(ctx, acc, &ent);
    Ok(ent)
}

/// The study's plinth's plan area: the collar's outline less the drum face's open run (from 0.5 behind the face) and the
/// junction bay's set-back (html lines 450 to 455).
fn study_area(ctx: &Ctx) -> f64 {
    let o: Vec<Vec2> = (0..ctx.edges.len()).map(|k| plan2(ctx.place, miter(ctx, k))).collect();
    let b = ctx.bay;
    area(&o) - (b.ur1 - b.ur0) * (PROUD + CLIP_SET) - (b.r1 - b.r0 + 2.0 * PIER_HALF) * REC
}

/// The entrance's cut paving, forecourt and benches.
fn entrance_rows(ctx: &Ctx, acc: &mut Acc, ent: &Entrance, site: u32) -> Result<()> {
    let f = ctx.edges[ent.edge];
    let id = ctx.id(ElementKind::Collar, B_ENTRANCE, ent.edge as u32);
    acc.model(id, &[M_ENTRANCE]);
    let (h, w) = (ENTRANCE_W / HALF, FORECOURT_W / HALF);
    let cut = quad(ctx, &f, [ent.uc - h, ent.uc + h], [0.0, PROUD]);
    acc.g.changes.push(StudyChange::EntranceCut {
        edge: ent.edge,
        u: [ent.uc - h, ent.uc + h],
        area: area(&cut),
    });
    let court = quad(ctx, &f, [ent.uc - w, ent.uc + w], [PROUD, PROUD + FORECOURT_D]);
    for p in [cut, court] {
        let tag = acc.tag(Helper::Collar, site);
        for row in slab(&p, -TODAY_FLOOR_T, 0.0, PAVE, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let [bl, bh, bt] = BENCH;
    let seat = BENCH_Y - DECK_TOP;
    let along = geo::dir2(ctx.place, f.n);
    for side in [-1.0, 1.0] {
        let u = ent.uc + side * (w - bt / HALF);
        let foot = geo::plan(ctx.place, f.at(u, PROUD + FORECOURT_D / HALF), 0.0);
        let base_h = seat - bh / HALF;
        let base = upright(foot.plan().at_z(base_h / HALF), along, [bl, bt, base_h]);
        let tag = acc.tag(Helper::Collar, site);
        acc.push(id, geo::row(&base, STONE, tag)?, SOLID, None);
        let top = upright(foot.plan().at_z(seat), along, [bl, bt, bh]);
        let tag = acc.tag(Helper::Collar, site);
        acc.push(id, geo::row(&top, OAK, tag)?, SEAT, None);
    }
    Ok(())
}

/// The hall's glass (`collarGlass`, html line 420) as the walks' walls: block 0's outline from the street to 110, the
/// junction bay's run set back, the entrance's span left open (the opening it needs, recorded).
fn glass_walls(ctx: &Ctx, acc: &mut Acc, ent: &Entrance) {
    let z = [0.0, GLASS_TOP];
    for f in &ctx.edges {
        let runs: Vec<([f64; 2], f64)> = if f.i == ctx.bay.i {
            let b = ctx.bay;
            vec![
                ([0.0, b.r0 - PIER_HALF], 0.0),
                ([b.r0 - PIER_HALF, b.r1 + PIER_HALF], -REC),
                ([b.r1 + PIER_HALF, f.l], 0.0),
            ]
        } else if f.i == ent.edge {
            let h = ENTRANCE_W / HALF;
            vec![([0.0, ent.uc - h], 0.0), ([ent.uc + h, f.l], 0.0)]
        } else {
            vec![([0.0, f.l], 0.0)]
        };
        for (u, d) in runs {
            let at = [plan2(ctx.place, f.at(u[0], d)), plan2(ctx.place, f.at(u[1], d))];
            acc.g.walls.push(StudyWall { at, z });
        }
    }
    let f = ctx.edges[ent.edge];
    let h = ENTRANCE_W / HALF;
    acc.g.changes.push(StudyChange::Opening {
        what: GLASS_OPENING,
        at: [
            plan2(ctx.place, f.at(ent.uc - h, 0.0)),
            plan2(ctx.place, f.at(ent.uc + h, 0.0)),
        ],
        z: [0.0, PLINTH_TOP],
    });
}
