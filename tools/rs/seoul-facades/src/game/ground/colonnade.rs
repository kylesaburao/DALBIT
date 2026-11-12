//! The colonnade (the plan's section 8 item 3): the plinth's top at 12 under the collar's slab, with the study's
//! terrace balustrade (glass and a rail, html lines 821 and 823) along the band's outer edge between the piers and
//! along both sides of the entrance's cut, and in each chamfer bay a stair of 18 risers up from the street outside
//! the band to a landing against it, guarded on its open side.
//!
//! The study's piers (html line 463) stand the band's full depth, from the glass to its outer edge, so each pier bay is
//! its own alcove: a chamfer bay's stair reaches that bay alone, and a main-face bay has no way up (b6's to decide; the
//! report says so).

use geom::{Vec2, Vec3};

use super::band::{B_COLONNADE, ENTRANCE_W, Entrance, PIER_HALF, PLINTH_TOP, PROUD, bays, collar_site};
use super::geo::{self, Edge, upright};
use super::hall::AISLE;
use super::{Acc, Ctx, M_COLONNADE, SOLID, Walk};
use crate::lower::error::{LowerError, Result};
use crate::names::{ElementKind, Helper};
use crate::study::PieceTag;

/// The balustrade (html lines 821 and 823): the glass's centre over the terrace's slab, its height, its set-in from the
/// edge and its depth; the rail's centre, height and depth; the deck's top over the slab (html line 819). The glass
/// starts on the deck.
const GUARD_Y: f64 = 5.0;
const GUARD_H: f64 = 5.6;
const GUARD_IN: f64 = 0.6;
const GUARD_T: f64 = 0.5;
const RAIL_Y: f64 = 8.0;
const RAIL_H: f64 = 0.7;
const RAIL_T: f64 = 1.0;
const DECK_TOP: f64 = 2.6;
/// The stair's risers (the brief's 18) and the house's tread (`Plan.STAIR_TREAD`; the riser, 12 / 18, is under
/// `Plan.STAIR_RISER`).
const RISERS: u32 = 18;
const TREAD: f64 = 3.0;
/// The stair's clear width: the clearance standard's aisle (it is not a primary route) and
/// the standard's flood grid's step each side, so the grid finds the aisle at any turn of the tower.
const STAIR_CLEAR: f64 = AISLE + 2.0 * super::check::STEP;
/// A pier's centre height and height (html line 463): the walks' walls at the bays' flanks.
const PIER_Y: f64 = 50.0;
const PIER_H: f64 = 76.0;
/// Half: a middle.
const HALF: f64 = 2.0;
/// The guard's glass (`TowerGuardGlass`), its rail (`TowerRail`) and the stair's paving (`TowerPave`).
const GLASS: &str = "K:SeoulTowers.TowerGuardGlass";
const RAIL: &str = "K:SeoulTowers.TowerRail";
const PAVE: &str = "K:SeoulTowers.TowerPave";
/// The walk up each stair.
const STAIR_WALK: &str = "the street entrance's forecourt up a chamfer bay's stair to its colonnade bay";

/// The stair's width: its clear width, the guard's set-in and half its glass.
fn stair_w() -> f64 {
    STAIR_CLEAR + GUARD_IN + GUARD_T / HALF
}

/// The glass's head over the floor it guards.
fn glass_head() -> f64 {
    GUARD_Y + GUARD_H / HALF - DECK_TOP
}

/// The rail's centre over the floor it guards.
fn rail_y() -> f64 {
    RAIL_Y - DECK_TOP
}

/// A level guard from plan `a` to `b` on a floor at `z`.
fn guard(acc: &mut Acc, ctx: &Ctx, id: crate::names::ElementId, a: Vec2, b: Vec2, z: f64) -> Result<()> {
    let site = collar_site(ctx.tower);
    let Ok(along) = (b - a).normalise() else {
        return Ok(());
    };
    let mid = (a + b) * (1.0 / HALF);
    let len = (b - a).length();
    let glass = upright(mid.at_z(z + glass_head() / HALF), along, [len, GUARD_T, glass_head()]);
    let tag = acc.tag(Helper::Collar, site);
    acc.push(id, geo::row(&glass, GLASS, tag)?, SOLID, None);
    let rail = upright(mid.at_z(z + rail_y()), along, [len, RAIL_T, RAIL_H]);
    let tag = acc.tag(Helper::Collar, site);
    acc.push(id, geo::row(&rail, RAIL, tag)?, SOLID, None);
    Ok(())
}

/// A guard from `a` to `b` along a stair's nosing line (each the nosing's point), its glass and rail sloped with it.
fn sloped_guard(acc: &mut Acc, ctx: &Ctx, id: crate::names::ElementId, a: Vec3, b: Vec3) -> Result<()> {
    let site = collar_site(ctx.tower);
    let up = |p: Vec3, dz: f64| Vec3::new(p.x, p.y, p.z + dz);
    let degenerate = |tag: PieceTag| LowerError::Degenerate {
        tag,
        what: "a stair guard",
    };
    let tag = acc.tag(Helper::Collar, site);
    let glass = geo::sloped(
        up(a, glass_head() / HALF),
        up(b, glass_head() / HALF),
        GUARD_T,
        glass_head(),
    )
    .ok_or_else(|| degenerate(tag))?;
    acc.push(id, geo::row(&glass, GLASS, tag)?, SOLID, None);
    let tag = acc.tag(Helper::Collar, site);
    let rail = geo::sloped(up(a, rail_y()), up(b, rail_y()), RAIL_T, RAIL_H).ok_or_else(|| degenerate(tag))?;
    acc.push(id, geo::row(&rail, RAIL, tag)?, SOLID, None);
    Ok(())
}

/// The outer guard's spans on edge `f`: each pier bay between the piers' flanks, less the entrance's cut and the
/// stair's landing.
fn spans(f: &Edge, ent: &Entrance, landing: Option<[f64; 2]>) -> Vec<[f64; 2]> {
    let n = bays(f);
    let mut gaps: Vec<[f64; 2]> = landing.into_iter().collect();
    if f.i == ent.edge {
        gaps.push([ent.uc - ENTRANCE_W / HALF, ent.uc + ENTRANCE_W / HALF]);
    }
    let mut out = Vec::new();
    let mut j = 0.0;
    while j < n {
        let mut runs = vec![[f.l * j / n + PIER_HALF, f.l * (j + 1.0) / n - PIER_HALF]];
        for g in &gaps {
            runs = runs
                .into_iter()
                .flat_map(|r| [[r[0], r[1].min(g[0])], [r[0].max(g[1]), r[1]]])
                .filter(|r| r[1] > r[0])
                .collect();
        }
        out.extend(runs);
        j += 1.0;
    }
    out
}

/// The chamfer bay's stair on `f`: its steps and landing, its guards, and the walk up it; the landing's span along `f`.
fn stair(ctx: &Ctx, acc: &mut Acc, f: &Edge, id: crate::names::ElementId, ent: &Entrance) -> Result<[f64; 2]> {
    let site = collar_site(ctx.tower);
    let rise = PLINTH_TOP / f64::from(RISERS);
    let run = TREAD * f64::from(RISERS - 1);
    let u0 = (f.l - run - stair_w()) / HALF;
    let d = [PROUD, PROUD + stair_w()];
    for k in 1..RISERS {
        let u = [u0 + TREAD * f64::from(k - 1), u0 + TREAD * f64::from(k)];
        let tag = acc.tag(Helper::Collar, site);
        for row in geo::slab(&super::band::quad(ctx, f, u, d), 0.0, rise * f64::from(k), PAVE, tag)? {
            acc.push(id, row, SOLID, None);
        }
    }
    let landing = [u0 + run, u0 + run + stair_w()];
    let tag = acc.tag(Helper::Collar, site);
    for row in geo::slab(&super::band::quad(ctx, f, landing, d), 0.0, PLINTH_TOP, PAVE, tag)? {
        acc.push(id, row, SOLID, None);
    }
    let edge = PROUD + stair_w() - GUARD_IN;
    let p = |u: f64, dd: f64, z: f64| geo::plan(ctx.place, f.at(u, dd), z);
    sloped_guard(acc, ctx, id, p(u0, edge, rise), p(u0 + run, edge, PLINTH_TOP))?;
    guard(
        acc,
        ctx,
        id,
        p(landing[0], edge, 0.0).plan(),
        p(landing[1] - GUARD_IN, edge, 0.0).plan(),
        PLINTH_TOP,
    )?;
    guard(
        acc,
        ctx,
        id,
        p(landing[1] - GUARD_IN, edge, 0.0).plan(),
        p(landing[1] - GUARD_IN, PROUD, 0.0).plan(),
        PLINTH_TOP,
    )?;
    acc.g.walks.push(Walk {
        name: STAIR_WALK,
        from: ent.court,
        to: p(f.l / HALF, PROUD / HALF, PLINTH_TOP),
        width: AISLE,
    });
    Ok(landing)
}

/// The study's piers on `f` (html line 463) as the walks' walls: each pier's outline from the plinth's top.
fn piers(ctx: &Ctx, acc: &mut Acc, f: &Edge) {
    let n = bays(f);
    let z = [PIER_Y - PIER_H / HALF, PIER_Y + PIER_H / HALF];
    let mut j = 0.0;
    while j <= n {
        let u = f.l * j / n;
        let q = super::band::quad(ctx, f, [u - PIER_HALF, u + PIER_HALF], [0.0, PROUD]);
        for k in 0..q.len() {
            acc.g.walls.push(super::StudyWall {
                at: [q[k], q[(k + 1) % q.len()]],
                z,
            });
        }
        j += 1.0;
    }
}

/// Builds the colonnade's guards and the chamfer bays' stairs.
pub(crate) fn build(ctx: &Ctx, acc: &mut Acc, ent: &Entrance) -> Result<()> {
    for f in ctx.edges.clone() {
        if f.i == ctx.bay.i {
            continue;
        }
        let id = ctx.id(ElementKind::Collar, B_COLONNADE, f.i as u32);
        acc.model(id, &[M_COLONNADE]);
        let landing = if f.main {
            None
        } else {
            Some(stair(ctx, acc, &f, id, ent)?)
        };
        piers(ctx, acc, &f);
        let d = PROUD - GUARD_IN;
        for u in spans(&f, ent, landing) {
            let (a, b) = (
                geo::plan2(ctx.place, f.at(u[0], d)),
                geo::plan2(ctx.place, f.at(u[1], d)),
            );
            guard(acc, ctx, id, a, b, PLINTH_TOP)?;
        }
        if f.i == ent.edge {
            for side in [-1.0, 1.0] {
                let u = ent.uc + side * (ENTRANCE_W / HALF + GUARD_IN);
                let (a, b) = (
                    geo::plan2(ctx.place, f.at(u, 0.0)),
                    geo::plan2(ctx.place, f.at(u, PROUD)),
                );
                guard(acc, ctx, id, a, b, PLINTH_TOP)?;
            }
        }
    }
    Ok(())
}
