//! The park page's content (`page::park_plan`'s [`ParkPlan`], brief 67): made before the `towers` run from the study,
//! the tower's placement and Kit alone ([`park_plan_at`] loads them; [`park_plan`] is the pure filler).
//!
//! - FRAME: the park's own frame ([`super::layout`]'s module doc): plate (0, 0) on the tower's axis, the placement's
//!   centre and yaw, and y0 the world height of the ledge (`Kit.Y0` plus the street's plan z, `datum::GROUND_Z`, plus
//!   the ledge's [`PY`]: `SeoulRowsRead.frame` sets a row at `Kit.world(x, y, Root.z + z)`).
//! - GUARD: the rect inside the two guards (their inner faces, and their run along x, forecourts included), the guard
//!   kerb's thickness as its shoe and the rail's top; DECK, POOL, STONES, PAVILION: the study's pieces.
//! - JEONGJA_ROUTE: [`super::route`]. POST and PICKUP: the kiosk's ([`super::kiosk`]), on the forecourt's paving.
//! - EDGES: each guard's centre line along x, outward away from the park, over the guards' run.
//! - BOX: the park's walk surfaces and guards' extent, from the old Sky Garden's box's floor and top over its own
//!   floor (`SkyGardenPlan`'s SLAB and CEIL less its Z, as `ProfileAreas` sized it).
//! - HUM: each guard's line at the guards' middle, `Kit.Detail.SOUND_Z` over the ledge (as WeatherSound placed the
//!   garden's); the first the -y (deck side, "south") guard's.
//! - SPILL: the centres of a [`SPILL_N`] x [`SPILL_N`] grid over the garden's ground (as `skyceiling_plan.py`'s
//!   `spill_points` over the old garden's plate).
//!
//! Every number is on the page's 3-decimal lattice ([`on_lattice`]), so the plan the tests read is the page's.

use std::path::Path;

use kit::Kit;
use luaupage::Number;
use seoul_core::facts::tower_key::TowerKey;
use seoul_towers::context::TowerContext;

use super::kiosk::{self, values::KioskValues};
use super::pavilion::pavilion;
use super::route::{route, stones};
use super::site::{Rect, Site, bounds, rect, top};
use crate::game::park::WALK_SITES;
use crate::lower::Placement;
use crate::page::park_plan::{
    Axis, Box3, Deck, Edge, Frame, Guard, ParkPlan, Pavilion, Point3, Pool, Post, Rect as PageRect, RouteStep, Side,
    Stone,
};
use crate::run::error::{Result, RunError};
use crate::run::place::{forms, placement};
use crate::study::park::{PY, site};

/// The spill grid's cells along each side (`skyceiling_plan.py`'s `SPILL_N`); the page holds its square's nine.
pub const SPILL_N: usize = 3;
/// Kit's height datum.
const KIT_Y0: [&str; 1] = ["Y0"];
/// `Kit.Detail.SOUND_Z`: a sound's ear height over its floor.
const SOUND_Z: [&str; 2] = ["Detail", "SOUND_Z"];
/// The old Sky Garden's plan module, the visit box's source.
const GARDEN_PLAN: &str = "studio/context/SkyGardenPlan.luau";
/// Its name in messages.
const GARDEN_PLAN_NAME: &str = "SkyGardenPlan";
/// Its floor's plan z, its slab's and its ceiling's.
const GARDEN_Z: [&str; 1] = ["Z"];
const GARDEN_SLAB: [&str; 1] = ["SLAB"];
const GARDEN_CEIL: [&str; 1] = ["CEIL"];
/// The garden's ground: the garden plan's pieces (`study::park::ground::plan` and the pool).
const GROUND_SITES: [u32; 6] = [
    site::BEDS,
    site::BODIES,
    site::PAVING,
    site::STAIRS,
    site::DECK,
    site::POOL_BED,
];
/// Why the plan can't be made.
const NO_PIECE: &str = "the park page: the study's park lacks a piece the page reads";

/// What the filler reads.
pub struct ParkInputs<'a> {
    /// SKY GATE's placement.
    pub place: &'a Placement,
    /// The study's park.
    pub site: &'a Site,
    /// The kiosk's house values.
    pub kiosk: &'a KioskValues,
    /// `Kit.Y0` plus `datum::GROUND_Z`: the world height of the street's plan z 0.
    pub street_y: f64,
    /// `Kit.Detail.SOUND_Z`.
    pub sound_z: f64,
    /// The old Sky Garden's box's floor and top over its floor.
    pub box_z: [f64; 2],
}

/// Loads the filler's inputs under `repo` (Kit, the towers' context and forms, the old garden's plan, the study's park)
/// and fills the page.
pub fn park_plan_at(repo: &Path) -> Result<ParkPlan> {
    let kit = Kit::load(repo)?;
    let cx = TowerContext::load(repo)?;
    let all = forms(&cx)?;
    let form = all
        .get(&TowerKey::SkyGate)
        .ok_or_else(|| RunError::Value("no placed form for SKY GATE".to_owned()))?;
    let place = placement(TowerKey::SkyGate, &form.form);
    let site = Site::build()?;
    let (values, _) = KioskValues::read(&kit)?;
    let garden = Kit::load_module(repo, GARDEN_PLAN, GARDEN_PLAN_NAME)?;
    let z = garden.number(&GARDEN_Z)?;
    park_plan(&ParkInputs {
        place: &place,
        site: &site,
        kiosk: &values,
        street_y: kit.number(&KIT_Y0)? + datum::GROUND_Z,
        sound_z: kit.number(&SOUND_Z)?,
        box_z: [garden.number(&GARDEN_SLAB)? - z, garden.number(&GARDEN_CEIL)? - z],
    })
}

/// A page rect of a park-local one.
fn page_rect(r: Rect) -> PageRect {
    PageRect {
        x0: r[0],
        y0: r[1],
        x1: r[2],
        y1: r[3],
    }
}

/// The page's content (module doc).
pub fn park_plan(i: &ParkInputs<'_>) -> Result<ParkPlan> {
    let s = i.site;
    let missing = || RunError::Value(NO_PIECE.to_owned());
    let guards: Vec<_> = s.at(site::GUARDS).collect();
    let guard_rects: Vec<Rect> = guards.iter().map(|b| rect(b)).collect();
    let run_x = bounds(&guard_rects).ok_or_else(missing)?;
    let side_of = |sign: f64| guard_rects.iter().filter(move |r| (r[1] + r[3]) * sign > 0.0);
    let south = side_of(-1.0).map(|r| r[3]).reduce(f64::max).ok_or_else(missing)?;
    let north = side_of(1.0).map(|r| r[1]).reduce(f64::min).ok_or_else(missing)?;
    let shoe = guard_rects
        .iter()
        .map(|r| r[3] - r[1])
        .reduce(f64::max)
        .ok_or_else(missing)?;
    let line = |sign: f64| {
        side_of(sign)
            .max_by(|a, b| (a[3] - a[1]).total_cmp(&(b[3] - b[1])))
            .map(|r| (r[1] + r[3]) / 2.0)
    };
    let (south_line, north_line) = (line(-1.0).ok_or_else(missing)?, line(1.0).ok_or_else(missing)?);
    let guard = Guard {
        rect: page_rect([run_x[0], south, run_x[2], north]),
        shoe,
        top: guards.iter().map(|b| top(b)).reduce(f64::max).ok_or_else(missing)?,
    };
    let deck = s.first(site::DECK).ok_or_else(missing)?;
    let pool = Pool {
        rect: page_rect(rect(s.first(site::POOL_BED).ok_or_else(missing)?)),
        landing: page_rect(rect(s.first(site::LANDING).ok_or_else(missing)?)),
    };
    let pav = pavilion(s).ok_or_else(missing)?;
    let fp = kiosk::footprint();
    let floor = s
        .level((fp[0] + fp[2]) / 2.0, (fp[1] + fp[3]) / 2.0)
        .ok_or_else(missing)?;
    let l = kiosk::layout(i.kiosk, floor);
    let (post_at, face) = kiosk::post(&l, i.kiosk);
    let pickup = kiosk::pickup(&l, i.kiosk);
    let walk: Vec<Rect> = s
        .boxes
        .iter()
        .filter(|b| WALK_SITES.contains(&b.site()))
        .map(rect)
        .collect();
    let all = bounds(walk.iter().chain(&guard_rects)).ok_or_else(missing)?;
    let ground: Vec<Rect> = s
        .boxes
        .iter()
        .filter(|b| GROUND_SITES.contains(&b.site()))
        .map(rect)
        .collect();
    let garden = bounds(&ground).ok_or_else(missing)?;
    let mid_x = (run_x[0] + run_x[2]) / 2.0;
    let edge = |line: f64, out: Side| Edge {
        axis: Axis::X,
        line,
        out,
        a0: run_x[0],
        a1: run_x[2],
    };
    let plan = ParkPlan {
        frame: Frame {
            plate_x: 0.0,
            plate_y: 0.0,
            site_x: i.place.centre[0],
            site_y: i.place.centre[1],
            yaw: i.place.yaw_deg,
            y0: i.street_y + PY,
        },
        guard,
        deck: Deck {
            rect: page_rect(rect(deck)),
            rise: top(deck),
        },
        pool,
        stones: stones(s).into_iter().map(|(st, _)| st).collect(),
        pavilion: Pavilion {
            plinth: page_rect(pav.plinth),
        },
        jeongja_route: route(s, &pav, [pickup[0], pickup[1]])?,
        edges: vec![edge(south_line, Side::Minus), edge(north_line, Side::Plus)],
        box_: Box3 {
            x0: all[0],
            y0: all[1],
            z0: i.box_z[0],
            x1: all[2],
            y1: all[3],
            z1: i.box_z[1],
        },
        post: Post {
            at: point3(post_at),
            face,
        },
        pickup: point3(pickup),
        hum: [south_line, north_line].map(|y| Point3 {
            x: mid_x,
            y,
            z: i.sound_z,
        }),
        spill: spill(garden),
    };
    on_lattice(plan)
}

/// A park-local point.
fn point3(p: [f64; 3]) -> Point3 {
    Point3 {
        x: p[0],
        y: p[1],
        z: p[2],
    }
}

/// The centres of the [`SPILL_N`] x [`SPILL_N`] cells over `r`, x then y.
fn spill(r: Rect) -> [[f64; 2]; 9] {
    let n = SPILL_N as f64;
    std::array::from_fn(|k| {
        let (i, j) = ((k / SPILL_N) as f64, (k % SPILL_N) as f64);
        [
            r[0] + (r[2] - r[0]) * (2.0 * i + 1.0) / (2.0 * n),
            r[1] + (r[3] - r[1]) * (2.0 * j + 1.0) / (2.0 * n),
        ]
    })
}

/// `v` on the page's lattice.
fn lat(v: f64) -> Result<f64> {
    Ok(Number::lattice(v)?.value())
}

/// A rect on the lattice.
fn lat_rect(r: PageRect) -> Result<PageRect> {
    Ok(PageRect {
        x0: lat(r.x0)?,
        y0: lat(r.y0)?,
        x1: lat(r.x1)?,
        y1: lat(r.y1)?,
    })
}

/// A pair on the lattice.
fn lat2(p: [f64; 2]) -> Result<[f64; 2]> {
    Ok([lat(p[0])?, lat(p[1])?])
}

/// A point on the lattice.
fn lat3(p: Point3) -> Result<Point3> {
    Ok(Point3 {
        x: lat(p.x)?,
        y: lat(p.y)?,
        z: lat(p.z)?,
    })
}

/// Every number of `p` on the page's lattice, as the page writes it.
pub fn on_lattice(p: ParkPlan) -> Result<ParkPlan> {
    let f = p.frame;
    let step = |s: RouteStep| -> Result<RouteStep> {
        Ok(RouteStep {
            x: lat(s.x)?,
            y: lat(s.y)?,
            level: lat(s.level)?,
            face: s.face.map(lat2).transpose()?,
            ..s
        })
    };
    let b = p.box_;
    Ok(ParkPlan {
        frame: Frame {
            plate_x: lat(f.plate_x)?,
            plate_y: lat(f.plate_y)?,
            site_x: lat(f.site_x)?,
            site_y: lat(f.site_y)?,
            yaw: lat(f.yaw)?,
            y0: lat(f.y0)?,
        },
        guard: Guard {
            rect: lat_rect(p.guard.rect)?,
            shoe: lat(p.guard.shoe)?,
            top: lat(p.guard.top)?,
        },
        deck: Deck {
            rect: lat_rect(p.deck.rect)?,
            rise: lat(p.deck.rise)?,
        },
        pool: Pool {
            rect: lat_rect(p.pool.rect)?,
            landing: lat_rect(p.pool.landing)?,
        },
        stones: p
            .stones
            .into_iter()
            .map(|s| {
                Ok(Stone {
                    c: lat2(s.c)?,
                    l: lat(s.l)?,
                    w: lat(s.w)?,
                    yaw: lat(s.yaw)?,
                })
            })
            .collect::<Result<_>>()?,
        pavilion: Pavilion {
            plinth: lat_rect(p.pavilion.plinth)?,
        },
        jeongja_route: p.jeongja_route.into_iter().map(step).collect::<Result<_>>()?,
        edges: p
            .edges
            .into_iter()
            .map(|e| {
                Ok(Edge {
                    line: lat(e.line)?,
                    a0: lat(e.a0)?,
                    a1: lat(e.a1)?,
                    ..e
                })
            })
            .collect::<Result<_>>()?,
        box_: Box3 {
            x0: lat(b.x0)?,
            y0: lat(b.y0)?,
            z0: lat(b.z0)?,
            x1: lat(b.x1)?,
            y1: lat(b.y1)?,
            z1: lat(b.z1)?,
        },
        post: Post {
            at: lat3(p.post.at)?,
            face: lat2(p.post.face)?,
        },
        pickup: lat3(p.pickup)?,
        hum: [lat3(p.hum[0])?, lat3(p.hum[1])?],
        spill: {
            let mut out = p.spill;
            for q in &mut out {
                *q = lat2(*q)?;
            }
            out
        },
    })
}
