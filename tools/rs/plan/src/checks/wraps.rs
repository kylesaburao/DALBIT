//! The lower floor's wrap and door-plate reports: render_plan.py:4290 `wraps_report` (every lower furniture piece to
//! each column wrap's bench or ledge, and the tea alcove's and the art screen's lanes) and :4333
//! `door_plates_report` (each booked room's door plate against its jamb, its run's end, the coat rack and the way in
//! front of it). `door_plates_report_with` takes the coat racks as an argument (the Python's `ROOM_COAT_RACKS` global),
//! which `door_plates_report` fills from the constant.

use std::io::{self, Write};

use super::gap::{cmp_f, max_num, min_f, min_num, rect_gap, verdict};
use crate::consts::{
    _DOOR_SPOTS_NORTH, _DOOR_SPOTS_WEST, A1_LOUNGE_CHAIRS, ART_SCREEN, BAR_GLASS, CLEAR_AISLE, CLEAR_PRIMARY,
    CLUB_CHAIR_HALF, CORE, CORE_DOOR, DOOR_PLATE_GAP, DOOR_PLATE_W, FLIGHT_W, FLOOR_CUSHION, LOWER_WALL,
    NORTH_DOOR_PLATES, NORTH_ROOM_Y, PlateSpot, ROOM_COAT_RACKS, SpotKind, TEA_ALCOVE, TEA_CUSHIONS, VOID,
    WEST_DOOR_PLATES, WEST_NOOK_FLOAT, WEST_ROOM_X,
};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::{fixed, fixed_width, general, width};
use crate::registry::{Kind, Level, Registry};
use crate::sector::{Sector, sector_dist, sector_outline, sector_rect_gap};

/// The name prefix of a column wrap's footprint.
const WRAP_PREFIX: &str = "column wrap";
/// The door plate's own footprint name, left out of the plates' way-in-front search.
const DOOR_PLATE: &str = "door plate";
/// How many tightest wrap gaps print.
const TIGHTEST_WRAPS: usize = 4;
/// The outline step round a round wrap, in degrees.
const WRAP_OUTLINE_STEP: f64 = 0.25;
/// Python's tolerance under a need (`need - 1e-6`).
const TOLERANCE: f64 = 1e-6;

/// A column wrap's shape: a rect or a round footprint.
enum Shape {
    /// A bench or ledge rect.
    Rect([Num; 4]),
    /// A round bench or ledge.
    Round(Sector),
}

/// One measured pair, as the Python's `(gap, piece, wrap)` tuple sorts.
struct Pair {
    /// The plan distance.
    g: f64,
    /// The furniture piece.
    piece: String,
    /// The wrap, with its place.
    wrap: String,
}

/// Python's order of two `(gap, piece, wrap)` tuples.
fn cmp_pair(a: &Pair, b: &Pair) -> std::cmp::Ordering {
    cmp_f(a.g, b.g)
        .then_with(|| a.piece.cmp(&b.piece))
        .then_with(|| a.wrap.cmp(&b.wrap))
}

/// The lower floor's column wraps with their labels (rects first, then round ones).
fn wraps(reg: &Registry) -> Vec<(String, Shape)> {
    let lower = |level: Level, name: &str| level == Level::Lower && name.starts_with(WRAP_PREFIX);
    let rects = reg.obst.iter().filter(|o| lower(o.level, &o.name)).map(|o| {
        (
            format!("{} {},{}", o.name, general(o.rect[0]), general(o.rect[1])),
            Shape::Rect(o.rect),
        )
    });
    let rounds = reg.sectors.iter().filter(|s| lower(s.level, &s.name)).map(|s| {
        let sec = s.sector;
        (
            format!(
                "{} {},{} {}-{}",
                s.name,
                general(sec[0]),
                general(sec[1]),
                general(sec[4]),
                general(sec[5])
            ),
            Shape::Round(sec),
        )
    });
    rects.chain(rounds).collect()
}

/// Every lower piece of furniture to each column wrap, in the Python's order.
fn wrap_pairs(reg: &Registry) -> Vec<Pair> {
    let items = |level: Level, kind: Kind| level == Level::Lower && kind == Kind::Item;
    let rects: Vec<(&str, [Num; 4])> = reg
        .obst
        .iter()
        .filter(|o| items(o.level, o.kind))
        .map(|o| (o.name.as_str(), o.rect))
        .collect();
    let secs: Vec<(&str, Sector)> = reg
        .sectors
        .iter()
        .filter(|s| items(s.level, s.kind))
        .map(|s| (s.name.as_str(), s.sector))
        .collect();
    let mut gaps = Vec::new();
    for (label, shape) in wraps(reg) {
        for (name, r) in &rects {
            let g = match &shape {
                Shape::Round(w) => sector_rect_gap(w, r),
                Shape::Rect(w) => rect_gap(w, r),
            };
            gaps.push(Pair {
                g,
                piece: (*name).to_owned(),
                wrap: label.clone(),
            });
        }
        for (name, s) in &secs {
            let g = match &shape {
                Shape::Round(w) => min_f(
                    sector_outline(w, Float(WRAP_OUTLINE_STEP))
                        .iter()
                        .map(|&[x, y]| sector_dist(x, y, s)),
                ),
                Shape::Rect(w) => {
                    let corners = [[w[0], w[1]], [w[0], w[3]], [w[2], w[1]], [w[2], w[3]]];
                    let corner = min_f(corners.iter().map(|&[x, y]| sector_dist(x, y, s)));
                    // the round footprint's outline against the rect, too
                    corner.min(sector_rect_gap(s, w))
                }
            };
            gaps.push(Pair {
                g,
                piece: (*name).to_owned(),
                wrap: label.clone(),
            });
        }
    }
    gaps
}

/// The named lane rows `(label, gap, need)`: the tea alcove's and the art screen's lanes.
fn lane_rows() -> Vec<(&'static str, Num, Num)> {
    let (p, a) = (CLEAR_PRIMARY, CLEAR_AISLE);
    vec![
        (
            "walk-under lane (west flight) ↔ tea alcove",
            TEA_ALCOVE[0] - FLIGHT_W[0][0],
            p,
        ),
        ("tea alcove ↔ bar glass (walkway)", TEA_ALCOVE[1] - BAR_GLASS[3], p),
        (
            "tea cushions ↔ the alcove's sides (room behind them)",
            min_num(TEA_CUSHIONS.iter().map(|c| c[0])) - FLOOR_CUSHION / 2 - TEA_ALCOVE[0],
            a,
        ),
        ("east flight's foot ↔ art screen", ART_SCREEN[1] - VOID[3], p),
        ("core door ↔ art screen", ART_SCREEN[0] - CORE_DOOR[1], Int(0)),
        (
            "art screen ↔ core's east face (the corridor to B2)",
            CORE[2] - ART_SCREEN[2],
            Int(0),
        ),
        (
            "A1 lounge chairs ↔ bar glass (room off the glass)",
            BAR_GLASS[0] - max_num(A1_LOUNGE_CHAIRS.iter().map(|c| c[0])) - CLUB_CHAIR_HALF,
            WEST_NOOK_FLOAT,
        ),
        (
            "A1 lounge south chair ↔ south wall",
            min_num(A1_LOUNGE_CHAIRS.iter().map(|c| c[1])) - CLUB_CHAIR_HALF - LOWER_WALL[1],
            a / 2,
        ),
    ]
}

/// render_plan.py:4290 `wraps_report`: every lower piece of furniture (rects and round footprints, kind item) to each
/// column wrap's bench or ledge, at least `CLEAR_AISLE` (the people sitting and standing there), as ECLIPSE's drink
/// rings; and the tea alcove's and the art screen's lanes.
///
/// # Errors
/// When `out` fails.
pub fn wraps_report(reg: &Registry, out: &mut impl Write) -> io::Result<()> {
    let gaps = wrap_pairs(reg);
    let bad: Vec<&Pair> = gaps.iter().filter(|p| p.g < (CLEAR_AISLE - TOLERANCE).f()).collect();
    writeln!(
        out,
        "column wraps (min {CLEAR_AISLE}): {} pairs checked, {} below minimum",
        gaps.len(),
        bad.len()
    )?;
    let mut sorted: Vec<&Pair> = gaps.iter().collect();
    sorted.sort_by(|a, b| cmp_pair(a, b));
    for p in sorted.into_iter().take(TIGHTEST_WRAPS) {
        writeln!(out, "  tightest  {}  {} ↔ {}", fixed_width(p.g, 5, 2), p.piece, p.wrap)?;
    }
    for p in bad {
        writeln!(out, "  VIOLATION {}  {} ↔ {}", fixed_width(p.g, 5, 2), p.piece, p.wrap)?;
    }
    for (label, g, need) in lane_rows() {
        writeln!(
            out,
            "  {} {} (need {})  {label}",
            verdict(g >= need - TOLERANCE),
            fixed_width(g, 5, 2),
            width(need, 2)
        )?;
    }
    Ok(())
}

/// Whether a rect is on the corridor side of a north room's front (the plate's way in front is measured to it).
fn north_front(r: &[Num; 4]) -> bool {
    r[3] <= NORTH_ROOM_Y
}

/// Whether a rect is on the corridor side of a west room's front.
fn west_front(r: &[Num; 4]) -> bool {
    r[0] >= WEST_ROOM_X
}

/// One room's plates: its label, spots, plates, the axis its front runs along (0 for x, 1 for y) and its corridor
/// side test.
struct Room<'a> {
    /// `north room 1`.
    label: String,
    /// Where each plate goes.
    spots: &'a [PlateSpot],
    /// Each plate's rect and face.
    plates: &'a [[Num; 5]],
    /// 0 or 1.
    axis: usize,
    /// The corridor side.
    front: fn(&[Num; 4]) -> bool,
}

/// render_plan.py:4333 `door_plates_report`: each booked room's door plate (`_plate_spot`): `DOOR_PLATE_GAP` clear
/// of the gap's jamb (on a screen run) and of its run's or stub's ends, its span clear of the room's coat rack, and
/// the clear way in front of it to the nearest lower footprint on the corridor side: a primary route.
///
/// # Errors
/// When `out` fails.
///
/// # Panics
/// When no lower footprint stands on a room's corridor side, as `min()` of nothing raises.
pub fn door_plates_report(reg: &Registry, out: &mut impl Write) -> io::Result<()> {
    door_plates_report_with(reg, &ROOM_COAT_RACKS, out)
}

/// `door_plates_report` over the given coat racks (`ROOM_COAT_RACKS` when nothing rebinds it).
///
/// # Errors
/// When `out` fails.
///
/// # Panics
/// As `door_plates_report`.
pub fn door_plates_report_with(reg: &Registry, coat_racks: &[[Num; 4]], out: &mut impl Write) -> io::Result<()> {
    writeln!(
        out,
        "door plates ({} wide, gap {DOOR_PLATE_GAP} to the jamb and the run's end):",
        fixed(*DOOR_PLATE_W, 2)
    )?;
    let obst: Vec<[Num; 4]> = reg
        .obst
        .iter()
        .filter(|o| o.level == Level::Lower && (o.kind == Kind::Item || o.kind == Kind::Solid) && o.name != DOOR_PLATE)
        .map(|o| o.rect)
        .collect();
    let north = _DOOR_SPOTS_NORTH
        .iter()
        .zip(NORTH_DOOR_PLATES.iter())
        .enumerate()
        .filter(|(_, (_, plates))| !plates.is_empty())
        .map(|(i, (spots, plates))| Room {
            label: format!("north room {}", i + 1),
            spots,
            plates,
            axis: 0,
            front: north_front,
        });
    let west = _DOOR_SPOTS_WEST
        .iter()
        .zip(WEST_DOOR_PLATES.iter())
        .enumerate()
        .filter(|(_, (_, plates))| !plates.is_empty())
        .map(|(k, (spots, plates))| Room {
            label: format!("west room {}", k + 1),
            spots,
            plates,
            axis: 1,
            front: west_front,
        });
    for room in north.chain(west) {
        for (spot, pl) in room.spots.iter().zip(room.plates) {
            let (a0, a1, [s0, s1], side, j) = (spot.a0, spot.a1, spot.span, spot.side, spot.jamb);
            let jamb = py::min((a0 - j).abs(), (a1 - j).abs());
            // a stub's nearer end, a screen run's far end (its other end is the jamb)
            let end = if spot.kind == SpotKind::Stub {
                py::min(a0 - s0, s1 - a1)
            } else {
                py::max(a0 - s0, s1 - a1)
            };
            let ax = room.axis;
            // a rack whose span overlaps
            let rack = coat_racks.iter().any(|r| {
                !(room.front)(r)
                    && r[ax] < a1
                    && a0 < r[ax + 2]
                    && ((r[ax] + r[ax + 2]) / 2 - (a0 + a1) / 2).abs() < CLEAR_PRIMARY
            });
            let plate = [pl[0], pl[1], pl[2], pl[3]];
            let ahead = Float(min_f(
                obst.iter().filter(|r| (room.front)(r)).map(|r| rect_gap(&plate, r)),
            ));
            let ok = jamb >= DOOR_PLATE_GAP - TOLERANCE
                && end >= DOOR_PLATE_GAP - TOLERANCE
                && !rack
                && ahead >= CLEAR_PRIMARY - TOLERANCE;
            let place = if spot.kind == SpotKind::Screen {
                "screen run"
            } else {
                "wall stub"
            };
            writeln!(
                out,
                "  {} {}: plate {}-{} on the {place} {}-{} ({} the gap), jamb {}, end {}, coat rack {}, way in front {} (need {CLEAR_PRIMARY})",
                verdict(ok),
                room.label,
                fixed(a0, 2),
                fixed(a1, 2),
                fixed(s0, 1),
                fixed(s1, 1),
                if side < 0 { "below" } else { "above" },
                fixed(jamb, 2),
                fixed(end, 2),
                if rack { "OVERLAPS" } else { "clear" },
                fixed(ahead, 2)
            )?;
        }
    }
    Ok(())
}
