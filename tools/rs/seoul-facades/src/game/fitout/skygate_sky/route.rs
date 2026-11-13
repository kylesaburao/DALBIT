//! The tea attendant's route (brief 67, `docs/detail-notes/67/sky-garden-move.md` section 4), from the kiosk's pickup
//! to the stand at the tea table, as JeongjaRoute walks it: walked legs (`walk` true) followed as straight segments
//! between fixed points, then scripted hops from the first stepping stone on.
//!
//! Walked, all on walk surfaces and at grade: the kiosk's pickup; the forecourt spine (plan section 4's route, its
//! middle) level with the pickup; the spine at the deck walk (its middle); across the oak deck's walk to the garden
//! walk's centre line; down the garden walk to the pool landing's middle line; the landing's middle. Scripted: each of
//! the 11 stepping stones' centres, in the order the stones are laid from the landing; the plinth; the railing's entry;
//! the stand (`pavilion`). Each point's level is the top of the walk surface under it (the stones', the plinth's and
//! the floor's for the hops), never a constant.

use super::layout::{DECK_WALK_Z, GARDEN_WALK_X, SPINE_X, local_y, mid};
use super::pavilion::Pavilion;
use super::site::{Site, centre, rect};
use crate::game::park::stones::stones as shaped_stones;
use crate::page::park_plan::{RouteStep, Stone};
use crate::run::error::{Result, RunError};
use crate::study::park::{PY, site};

/// The route's point names, in order.
pub mod names {
    /// The kiosk's pickup.
    pub const PICKUP: &str = "kiosk pickup";
    /// The forecourt spine, level with the pickup.
    pub const SPINE: &str = "forecourt spine";
    /// The spine at the deck walk.
    pub const SPINE_AT_DECK: &str = "forecourt at the deck walk";
    /// The deck walk at the garden walk.
    pub const DECK: &str = "deck at the garden walk";
    /// The garden walk beside the landing.
    pub const GARDEN_WALK: &str = "garden walk";
    /// The pool's landing.
    pub const LANDING: &str = "pool landing";
    /// The stepping stones, from the landing.
    pub const STONES: [&str; 11] = [
        "stone 1", "stone 2", "stone 3", "stone 4", "stone 5", "stone 6", "stone 7", "stone 8", "stone 9", "stone 10",
        "stone 11",
    ];
    /// The plinth.
    pub const PLINTH: &str = "plinth";
    /// The railing's entry.
    pub const ENTRY: &str = "maru entry";
    /// The stand at the tea table.
    pub const STAND: &str = "tea table";
}

/// Why the route can't be made: a point stands on no walk surface.
const NO_WALK: &str = "the tea attendant's route: a walked point stands on no walk surface";
/// Why the route can't be made: the park has no landing.
const NO_LANDING: &str = "the tea attendant's route: the park has no pool landing";
/// Why the route can't be made: the stones aren't the route's.
const STONE_COUNT: &str = "the tea attendant's route: the park's stepping stones aren't the route's 11";

/// The park's stepping stones, park-local, in the order they are laid from the landing: each centre, its length along
/// its turn, its width across and its turn (degrees, counter-clockwise from park-local +x), with its top.
pub fn stones(site: &Site) -> Vec<(Stone, f64)> {
    shaped_stones(&site.boxes)
        .into_iter()
        .map(|(l, _, _)| {
            // The study's turn runs from its x toward its z; park-local y is the study's -z.
            let yaw = -(l.axes[0].z.atan2(l.axes[0].x)).to_degrees();
            let stone = Stone {
                c: [l.centre.x, local_y(l.centre.z)],
                l: l.size[0],
                w: l.size[1],
                yaw,
            };
            (stone, l.centre.y + l.size[2] / 2.0 - PY)
        })
        .collect()
}

/// A route point.
fn step(name: &'static str, at: [f64; 2], level: f64, walk: bool, face: Option<[f64; 2]>) -> RouteStep {
    RouteStep {
        name,
        x: at[0],
        y: at[1],
        level,
        walk,
        face,
    }
}

/// The route from the kiosk's `pickup` (park-local x, y) to the stand at `pav`'s tea table.
pub fn route(site: &Site, pav: &Pavilion, pickup: [f64; 2]) -> Result<Vec<RouteStep>> {
    let landing = site.first(site::LANDING).map(rect).ok_or_else(|| value(NO_LANDING))?;
    let lc = centre(&landing);
    let spine = mid(SPINE_X);
    let deck = local_y(mid(DECK_WALK_Z));
    let walked = [
        (names::PICKUP, pickup),
        (names::SPINE, [spine, pickup[1]]),
        (names::SPINE_AT_DECK, [spine, deck]),
        (names::DECK, [GARDEN_WALK_X, deck]),
        (names::GARDEN_WALK, [GARDEN_WALK_X, lc[1]]),
        (names::LANDING, lc),
    ];
    let mut out = Vec::new();
    for (name, at) in walked {
        let level = site.level(at[0], at[1]).ok_or_else(|| value(NO_WALK))?;
        out.push(step(name, at, level, true, None));
    }
    let laid = stones(site);
    if laid.len() != names::STONES.len() {
        return Err(value(STONE_COUNT));
    }
    for (name, (s, top)) in names::STONES.into_iter().zip(laid) {
        out.push(step(name, s.c, top, false, None));
    }
    out.push(step(names::PLINTH, pav.plinth_point(), pav.plinth_top, false, None));
    let (entry, sidestep) = pav.entry_point();
    out.push(step(names::ENTRY, entry, pav.floor_top, false, Some(sidestep)));
    let (stand, facing) = pav.stand();
    out.push(step(names::STAND, stand, pav.floor_top, false, Some(facing)));
    Ok(out)
}

/// A value error.
fn value(why: &str) -> RunError {
    RunError::Value(why.to_owned())
}
