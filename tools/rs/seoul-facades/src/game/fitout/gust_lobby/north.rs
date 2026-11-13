//! The hall's north side, re-laid round the fixed elements b6's and Below's rows give (gust-lobby's north re-layout,
//! items 1 and 2): the walks north of the north cross aisle and the zones between them, each placed from the stadium
//! doorways and their leaf tracks, the Below stair's arrival edge and guard, and the service shaft, never from copied
//! numbers.
//!
//! - **Door walks:** each stadium doorway has a walk `Plan.CLEAR_PRIMARY` wide centred on it, from the cross aisle to
//!   its tracks' line. A walk that would cross a floor keep-out on the way (the shaft, the guard) turns instead along
//!   the tracks' line toward the nearest straight door walk and joins it.
//! - **The Below walk** is centred on the stair's arrival edge and runs from the cross aisle to the first floor
//!   keep-out across it (the guard's south line).
//! - **Zones** stand [`MARGIN`] off the walks either side (where post lanterns and totems stand), and
//!   `Plan.CLEAR_AISLE` short of the shaft and the guard; the glass strips between the doors' tracks stand
//!   [`MARGIN`] off the tracks.

use super::layout::{NORTH_AISLE_Z1, Rect, Route, Zone, Zoned};
use super::values::HallValues;
use crate::{FacadeError, Result};

/// Half: a middle.
const HALF: f64 = 0.5;
/// A zone's margin off a route's or a track's edge (the plan's 2, where post lanterns and totems stand).
pub const MARGIN: f64 = 2.0;
/// Where the cloakroom and transit start, north of the cross aisle (the plan's zone table).
const ZONE_Z0: f64 = 52.0;
/// Where the concourse and the column bay start (the plan's zone table).
const BAY_Z0: f64 = 50.0;
/// The glass strips' north side, 2 inside the junction-bay glass (the plan's zone table).
const GLASS_STRIP_Z1: f64 = 195.0;
/// The column bay between the concourse and the wind bar (the plan's open floor), with the point it is reached at.
const COLUMN_BAY: Rect = Rect::new([84.0, 110.0], [BAY_Z0, 197.0]);
const COLUMN_BAY_REACH: [f64; 2] = [97.0, 160.0];
/// The stadium doors the layout is drawn for: west, middle and east (b6's three per tower).
const DOORS: usize = 3;

/// A door walk.
pub const DOOR_ROUTE: &str = "a stadium door's walk";
/// A door walk that turns along the tracks' line to join another.
pub const TURNED_ROUTE: &str = "a stadium door's walk along the tracks";
/// The Below walk.
pub const BELOW_ROUTE: &str = "the Below walk";
/// The table [`missing`] names.
const NORTH_INPUTS: &str = "the north side's fixed elements";

/// A stadium doorway: its centre's x and its leaves' tracks' bounds.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Door {
    /// The centre's x.
    pub x: f64,
    /// Its tracks' bounds.
    pub tracks: Rect,
}

/// What the north side is placed from, in the study frame.
#[derive(Clone, Debug, PartialEq)]
pub struct Fixed {
    /// The stadium doorways, west to east.
    pub doors: Vec<Door>,
    /// The Below stair's arrival edge's x span.
    pub arrival: [f64; 2],
    /// The stair's guard's bounds.
    pub guard: Rect,
    /// The service shaft's bounds.
    pub shaft: Rect,
    /// The service walk.
    pub service: Rect,
    /// The garden court's east edge.
    pub garden_x1: f64,
    /// The keep-outs the floor's finish stays out of (the routes stop at them).
    pub holes: Vec<Rect>,
}

/// The north side's walks and zones.
#[derive(Clone, Debug, PartialEq)]
pub struct North {
    /// The walks: the Below walk, then each door's, west to east.
    pub routes: Vec<Route>,
    /// The zones: the cloakroom, transit, the concourse and the open floor.
    pub zones: Vec<Zoned>,
}

/// The north side placed from `f` with the clearances of `v`.
pub fn north(f: &Fixed, v: &HallValues) -> Result<North> {
    let half = v.clear_primary * HALF;
    let [west, middle, east] =
        <[Door; DOORS]>::try_from(f.doors.clone()).map_err(|_| missing("three stadium doors"))?;
    let mid = (f.arrival[0] + f.arrival[1]) * HALF;
    let below_x = [mid - half, mid + half];
    let below = Rect::new(below_x, [NORTH_AISLE_Z1, first_hole(f, below_x, f64::INFINITY)]);
    let straight = |d: &Door| Rect::new([d.x - half, d.x + half], [NORTH_AISLE_Z1, d.tracks.z[0]]);
    let clear = |d: &Door| first_hole(f, straight(d).x, d.tracks.z[0]) >= d.tracks.z[0];
    let mut walks = vec![Route {
        what: BELOW_ROUTE,
        rect: below,
    }];
    let straights: Vec<Rect> = [west, middle, east].iter().filter(|d| clear(d)).map(straight).collect();
    for d in [west, middle, east] {
        let own = straight(&d);
        if clear(&d) {
            walks.push(Route {
                what: DOOR_ROUTE,
                rect: own,
            });
            continue;
        }
        let line = [d.tracks.z[0] - v.clear_primary, d.tracks.z[0]];
        let to = straights
            .iter()
            .min_by(|a, b| (a.centre()[0] - d.x).abs().total_cmp(&(b.centre()[0] - d.x).abs()))
            .ok_or_else(|| missing("a straight door walk"))?;
        let x = if to.x[0] > own.x[1] {
            [own.x[0], to.x[0]]
        } else {
            [to.x[1], own.x[1]]
        };
        walks.push(Route {
            what: TURNED_ROUTE,
            rect: Rect::new(x, line),
        });
    }
    let walk_of = |d: &Door| {
        walks
            .iter()
            .skip(1)
            .find(|w| w.rect.x[0] <= d.x && d.x <= w.rect.x[1])
            .map(|w| w.rect)
            .ok_or_else(|| missing("a door walk"))
    };
    let (w3, w2, w1) = (walk_of(&west)?, straight(&middle), straight(&east));
    let track_line = middle.tracks.z[0];
    let zones = vec![
        zoned(
            Zone::Cloakroom,
            vec![Rect::new(
                [f.service.x[1] + MARGIN, below.x[0] - MARGIN],
                [ZONE_Z0, f.shaft.z[0] - v.clear_aisle],
            )],
            None,
        ),
        zoned(
            Zone::Transit,
            vec![Rect::new(
                [below.x[1] + MARGIN, w2.x[0] - MARGIN],
                [ZONE_Z0, f.guard.z[0] - v.clear_aisle],
            )],
            None,
        ),
        zoned(
            Zone::Concourse,
            vec![
                Rect::new([w2.x[1] + MARGIN, w1.x[0] - MARGIN], [BAY_Z0, track_line]),
                Rect::new(
                    [middle.tracks.x[1] + MARGIN, east.tracks.x[0] - MARGIN],
                    [track_line, GLASS_STRIP_Z1],
                ),
                Rect::new([w1.x[1] + MARGIN, COLUMN_BAY.x[0]], [BAY_Z0, track_line]),
            ],
            None,
        ),
        zoned(
            Zone::OpenFloor,
            vec![
                COLUMN_BAY,
                Rect::new(
                    [east.tracks.x[1] + MARGIN, COLUMN_BAY.x[0]],
                    [track_line, GLASS_STRIP_Z1],
                ),
                Rect::new([f.garden_x1, w2.x[0]], [f.shaft.z[0], w3.z[0]]),
                Rect::new(
                    [west.tracks.x[1] + MARGIN, middle.tracks.x[0] - MARGIN],
                    [track_line, GLASS_STRIP_Z1],
                ),
            ],
            Some(COLUMN_BAY_REACH),
        ),
    ];
    Ok(North { routes: walks, zones })
}

/// A zone of `rects`, reached at `reach`, or at its first rect's middle.
fn zoned(zone: Zone, rects: Vec<Rect>, reach: Option<[f64; 2]>) -> Zoned {
    let reach = reach.or_else(|| rects.first().map(Rect::centre)).unwrap_or_default();
    Zoned { zone, rects, reach }
}

/// The south side of the first floor keep-out north of the cross aisle across the x span `x`, below `below` (none:
/// `below`).
fn first_hole(f: &Fixed, x: [f64; 2], below: f64) -> f64 {
    let span = Rect::new(x, [NORTH_AISLE_Z1, below]);
    f.holes
        .iter()
        .filter(|h| h.overlaps(&span))
        .map(|h| h.z[0])
        .fold(below, f64::min)
}

/// The error of a fixed element the north side needs and the inputs don't give.
fn missing(what: &str) -> FacadeError {
    FacadeError::UnknownKey {
        table: NORTH_INPUTS,
        key: what.to_owned(),
    }
}
