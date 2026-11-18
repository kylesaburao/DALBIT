//! render_plan.py's UMBRA, the speakeasy (lines 1374 to 1571): its banquettes, seating clusters, chandeliers, potted
//! trees, library and fireplace, humidor, piano, gramophone, card table, art, coffers and fans, the tinted glass and
//! the VIP rail.

use super::furniture::NOOK_DISPLAY_D;
use super::hwa_extras::{BANQUETTE_REACH, C1_CLEAR_Y, CLUB_CHAIR_OFF, FACE_N, FACE_S, FACE_W};
use super::hwa_seating::{SPEAK_DOOR_LEAF, UMBRA_DOOR_LEAF, UMBRA_SPINE};
use super::lazy;
use super::lower::{
    BAR_STOOL_SET, BOOTH, BOOTH_ARM, INT_WALL, STOOL_HALF, UMBRA_AISLE, UMBRA_BACK, UMBRA_BANQUETTE_PITCH, UMBRA_BAR,
    UMBRA_BOOTH_X, UMBRA_BOOTH_Y, UMBRA_FRONT,
};
use super::settled::{COL_R, COLS, GLASS_IN, INT_X, PARTITION_Y, PLATE, SPEAK_DOOR, UMBRA_DOOR};
use super::shapes::{pitch_row, vip_rails};
use crate::num::{Float, Int, Num};
use crate::py;

/// render_plan.py:1391 `UMBRA_TILT_S`: a small off-axis turn (degrees) of an UMBRA seating cluster.
pub const UMBRA_TILT_S: Num = Int(12);
/// render_plan.py:1391 `UMBRA_TILT_M`: a medium one.
pub const UMBRA_TILT_M: Num = Int(20);
/// render_plan.py:1391 `UMBRA_TILT_L`: a large one.
pub const UMBRA_TILT_L: Num = Int(25);
/// render_plan.py:1393 `UMBRA_CHAIR_TWIST`: a chair turned this far toward its neighbour.
pub const UMBRA_CHAIR_TWIST: Num = Int(10);
/// render_plan.py:1394 `UMBRA_CHAIR_PUSH`: a chair set this much further from or closer to its table.
pub const UMBRA_CHAIR_PUSH: Num = Float(0.3);
/// render_plan.py:1414 `ts`: UMBRA_TILT_S, short for the cluster table.
pub const TS: Num = UMBRA_TILT_S;
/// render_plan.py:1414 `tm`: UMBRA_TILT_M.
pub const TM: Num = UMBRA_TILT_M;
/// render_plan.py:1414 `tl`: UMBRA_TILT_L.
pub const TL: Num = UMBRA_TILT_L;
/// render_plan.py:1414 `cp`: UMBRA_CHAIR_PUSH.
pub const CP: Num = UMBRA_CHAIR_PUSH;
/// render_plan.py:1414 `ct`: UMBRA_CHAIR_TWIST.
pub const CT: Num = UMBRA_CHAIR_TWIST;
/// render_plan.py:1450 `UMBRA_POT`: the pot size of UMBRA's two potted trees.
pub const UMBRA_POT: Num = Float(2.4);
/// render_plan.py:1456 `UMBRA_LIBRARY_D`: the library wall's shelves off the west wall.
pub const UMBRA_LIBRARY_D: Num = Float(1.5);
/// render_plan.py:1461 `UMBRA_FIREPLACE_W`: the fireplace surround's width along its wall.
pub const UMBRA_FIREPLACE_W: Num = Int(6);
/// render_plan.py:1462 `UMBRA_HEARTH_D`: the raised stone hearth in front of it.
pub const UMBRA_HEARTH_D: Num = Float(1.5);
/// render_plan.py:1470 `UMBRA_PIANO_W`: a baby grand's case across the keyboard.
pub const UMBRA_PIANO_W: Num = Float(4.5);
/// render_plan.py:1471 `UMBRA_PIANO_L`: its case, keyboard to tail.
pub const UMBRA_PIANO_L: Num = Float(5.5);
/// render_plan.py:1472 `UMBRA_LAMP_S`: a floor lamp's base.
pub const UMBRA_LAMP_S: Num = Float(0.8);
/// render_plan.py:1494 `UMBRA_GRAMOPHONE_S`: the gramophone's record console.
pub const UMBRA_GRAMOPHONE_S: Num = Int(2);
/// render_plan.py:1508 `UMBRA_COFFER_PITCH`: UMBRA's coffer grid.
pub const UMBRA_COFFER_PITCH: Num = Int(12);
/// render_plan.py:1509 `UMBRA_CHANDELIER_CLEAR`: a coffer beam stops this far from a chandelier's centre.
pub const UMBRA_CHANDELIER_CLEAR: Num = Int(3);
/// render_plan.py:1510 `UMBRA_COFFER_W`: a coffer beam's width.
pub const UMBRA_COFFER_W: Num = Int(1);
/// render_plan.py:1515 `UMBRA_FAN_COUNT`: wicker ceiling fans in UMBRA's coffer bays.
pub const UMBRA_FAN_COUNT: Num = Int(4);
/// render_plan.py:1516 `UMBRA_FAN_R`: a fan's blade radius.
pub const UMBRA_FAN_R: Num = Int(2);

/// A seat round a club table (render_plan.py `club_seats`' tuples): (angle, dist, seats, twist).
pub type ClubSeat = [Num; 4];
/// A seating cluster (render_plan.py UMBRA_CLUSTERS' tuples): (cx, cy, yaw, seats).
pub type Cluster = (Num, Num, Num, Vec<ClubSeat>);

/// render_plan.py:1374 `umbra_banquettes`: UMBRA's banquette runs (x0, y0, x1, y1, the yaw the seats face), the east
/// glass's then the partition's.
#[must_use]
pub fn umbra_banquettes() -> [[Num; 5]; 2] {
    let (t, e) = (BOOTH_ARM, PLATE - GLASS_IN);
    let north = [UMBRA_BACK[2] + UMBRA_AISLE, PARTITION_Y - t, e, PARTITION_Y, FACE_S];
    let east = [
        e - t,
        *C1_CLEAR_Y,
        e,
        py::floor(PARTITION_Y - t - *BANQUETTE_REACH - UMBRA_AISLE),
        FACE_W,
    ];
    [east, north]
}

/// render_plan.py:1397 `club_seats`: the seats round a club table: `n` armchairs evenly round it (2, 3 or 4), or
/// `n` 0 for a two-seat sofa south with an armchair at each end. `push` moves the second chair out and the last in;
/// `twist` turns the first chair one way and the last the other.
#[must_use]
pub fn club_seats(n: Num, push: Num, twist: Num) -> Vec<ClubSeat> {
    let d = *CLUB_CHAIR_OFF;
    if n == 0 {
        return vec![
            [Int(270), d, Int(2), Int(0)],
            [Int(0), d, Int(1), twist],
            [Int(180), d, Int(1), -twist],
        ];
    }
    let step = 360 / n;
    let start = if n == 3 { Int(90) } else { Int(0) };
    py::upto(n)
        .into_iter()
        .map(|k| {
            let dk = d + if k == 1 {
                push
            } else if k == n - 1 && n > 2 {
                -push
            } else {
                Int(0)
            };
            let tk = if k == 0 {
                twist
            } else if k == n - 1 {
                -twist
            } else {
                Int(0)
            };
            [start + k * step, py::round_to(dk, 2), Int(1), tk]
        })
        .collect()
}

/// render_plan.py:1519 `umbra_fans`: the fan centres, the UMBRA_FAN_COUNT whole coffer bays farthest from any
/// chandelier among those that hold none and clear every column's face.
#[must_use]
pub fn umbra_fans() -> Vec<[Num; 2]> {
    let [x0, y0, x1, y1] = *UMBRA_COFFER_FIELD;
    let p = UMBRA_COFFER_PITCH;
    let zero = Int(0);
    let rows = py::upto(py::int((y1 - y0).floordiv(p)));
    let bays: Vec<[Num; 4]> = py::upto(py::int((x1 - x0).floordiv(p)))
        .into_iter()
        .flat_map(|i| {
            rows.iter()
                .map(move |&j| [x0 + i * p, y0 + j * p, x0 + (i + 1) * p, y0 + (j + 1) * p])
        })
        .collect();
    let mut far: Vec<([Num; 4], f64)> = bays
        .into_iter()
        .filter(|b| {
            !UMBRA_CHANDELIERS
                .iter()
                .any(|&[x, y]| b[0] <= x && x <= b[2] && b[1] <= y && y <= b[3])
                && COLS.iter().all(|&[x, y]| {
                    py::hypot(
                        py::max_from(b[0] - x, [zero, x - b[2]]),
                        py::max_from(b[1] - y, [zero, y - b[3]]),
                    ) >= COL_R.f()
                })
        })
        .map(|b| {
            let nearest = UMBRA_CHANDELIERS
                .iter()
                .map(|&[x, y]| py::hypot((b[0] + b[2]) / 2 - x, (b[1] + b[3]) / 2 - y))
                .fold(f64::INFINITY, f64::min);
            (b, -nearest)
        })
        .collect();
    far.sort_by(|a, b| a.1.partial_cmp(&b.1).unwrap_or(std::cmp::Ordering::Equal));
    let count = UMBRA_FAN_COUNT
        .as_int()
        .and_then(|n| usize::try_from(n).ok())
        .unwrap_or_default();
    let mut centres: Vec<[Num; 2]> = far
        .iter()
        .take(count)
        .map(|(b, _)| [(b[0] + b[2]) / 2, (b[1] + b[3]) / 2])
        .collect();
    centres.sort_by(|a, b| py::order_seq(a, b));
    centres
}

/// render_plan.py:1536 `umbra_coffers`: the coffer beams' centre lines, a grid at UMBRA_COFFER_PITCH over the seating
/// field, each broken within UMBRA_CHANDELIER_CLEAR of a chandelier and stopped at any column's face.
#[must_use]
pub fn umbra_coffers() -> Vec<[Num; 4]> {
    let [x0, y0, x1, y1] = *UMBRA_COFFER_FIELD;
    let obstacles: Vec<[Num; 4]> = UMBRA_CHANDELIERS
        .iter()
        .map(|&[x, y]| [x, y, UMBRA_CHANDELIER_CLEAR, Int(0)])
        .chain(COLS.iter().map(|&[x, y]| [x, y, COL_R, UMBRA_COFFER_W / 2]))
        .collect();
    let mut beams = Vec::new();
    for (horizontal, lo, hi, a0, a1) in [(true, y0, y1, x0, x1), (false, x0, x1, y0, y1)] {
        let mut c = lo + UMBRA_COFFER_PITCH;
        while c < hi {
            let mut cuts: Vec<[Num; 2]> = Vec::new();
            for &[px, py_, rad, edge] in &obstacles {
                let off = py::max((if horizontal { py_ - c } else { px - c }).abs() - edge, Int(0));
                if off < rad {
                    let h = Float(py::sqrt(py::pow(rad, Int(2)) - py::pow(off, Int(2))));
                    let m = if horizontal { px } else { py_ };
                    if m + h > a0 && m - h < a1 {
                        cuts.push([m - h, m + h]);
                    }
                }
            }
            cuts.sort_by(|a, b| py::order_seq(a, b));
            cuts.push([a1, a1]);
            let mut pos = a0;
            for [u, w] in cuts {
                let u = py::min(u, a1);
                if u > pos {
                    let seg = if horizontal { [pos, c, u, c] } else { [c, pos, c, u] };
                    beams.push(seg.map(|v| py::round_to(v, 2)));
                }
                pos = py::max(pos, w);
            }
            c = c + UMBRA_COFFER_PITCH;
        }
    }
    beams
}

lazy! {
    /// render_plan.py:1385 `UMBRA_BANQUETTES`: UMBRA's banquette runs.
    UMBRA_BANQUETTES: [[Num; 5]; 2] = umbra_banquettes();
    /// render_plan.py:1386 `UMBRA_BANQUETTE_TABLES`: the small tables along each run, in order.
    UMBRA_BANQUETTE_TABLES: Vec<Vec<Num>> = UMBRA_BANQUETTES
        .iter()
        .map(|&[x0, y0, x1, y1, side]| {
            if side == FACE_W {
                pitch_row(y0, y1, UMBRA_BANQUETTE_PITCH)
            } else {
                pitch_row(x0, x1, UMBRA_BANQUETTE_PITCH)
            }
        })
        .collect();
    /// render_plan.py:1416 `UMBRA_CLUSTERS`: (cx, cy, yaw, seats) UMBRA's authored seating clusters.
    UMBRA_CLUSTERS: Vec<Cluster> = vec![
        (Float(164.5), Float(28.5), Int(0), club_seats(Int(4), CP, CT)),
        (Float(180.0), Float(27.6), TS, club_seats(Int(3), Int(0), Int(0))),
        (Float(192.7), Float(28.5), FACE_W + TS, club_seats(Int(2), Int(0), Int(0))),
        (Float(201.0), Float(28.5), FACE_W, club_seats(Int(2), Int(0), Int(0))),
        (Float(165.0), Float(44.5), TM, club_seats(Int(3), Int(0), CT)),
        (Float(181.0), Float(43.5), Int(0), club_seats(Int(0), Int(0), Int(0))),
        (Float(197.0), Float(44.2), TS, club_seats(Int(4), Int(0), Int(0))),
        (Float(216.0), Float(41.0), -TS, club_seats(Int(4), Int(0), CT)),
        (Float(216.0), Float(58.0), TL, club_seats(Int(3), Int(0), Int(0))),
    ];
    /// render_plan.py:1447 `UMBRA_CHANDELIERS`: over clusters of three or more seats, and over the booth tables.
    UMBRA_CHANDELIERS: Vec<[Num; 2]> = UMBRA_CLUSTERS
        .iter()
        .filter(|c| py::sum(c.3.iter().map(|s| s[2])) >= 3)
        .map(|c| [c.0, c.1])
        .chain(UMBRA_BOOTH_X.iter().map(|&x0| [x0 + BOOTH / 2, UMBRA_BOOTH_Y + (BOOTH_ARM + BOOTH) / 2]))
        .collect();
    /// render_plan.py:1451 `UMBRA_PLANTS`: the two potted trees in the glazed south corners.
    UMBRA_PLANTS: [[Num; 2]; 2] = [
        [INT_X + INT_WALL + UMBRA_POT / 2, UMBRA_BOOTH_Y + BOOTH / 2],
        [PLATE - GLASS_IN - UMBRA_POT / 2, UMBRA_BOOTH_Y + BOOTH / 2],
    ];
    /// render_plan.py:1459 `UMBRA_LIBRARY`: the library wall along the spine.
    UMBRA_LIBRARY: [Num; 4] = [INT_X + INT_WALL, UMBRA_DOOR_LEAF[3], INT_X + INT_WALL + UMBRA_LIBRARY_D, PARTITION_Y];
    /// render_plan.py:1463 `UMBRA_FIREPLACE`: the fireplace set into the library, with its hearth.
    UMBRA_FIREPLACE: [Num; 4] = [
        UMBRA_LIBRARY[0],
        (UMBRA_LIBRARY[1] + UMBRA_LIBRARY[3] - UMBRA_FIREPLACE_W) / 2,
        UMBRA_LIBRARY[2] + UMBRA_HEARTH_D,
        (UMBRA_LIBRARY[1] + UMBRA_LIBRARY[3] + UMBRA_FIREPLACE_W) / 2,
    ];
    /// render_plan.py:1467 `UMBRA_HUMIDOR`: the lit glass humidor and whisky case on the partition.
    UMBRA_HUMIDOR: [Num; 4] = [SPEAK_DOOR_LEAF[2], PARTITION_Y - NOOK_DISPLAY_D, UMBRA_BACK[0], PARTITION_Y];
    /// render_plan.py:1473 `UMBRA_PIANO`: (x, y, yaw) the piano case's centre and the way its keyboard faces.
    UMBRA_PIANO: [Num; 3] = [
        (INT_X + INT_WALL + UMBRA_BOOTH_X[0]) / 2,
        UMBRA_PLANTS[0][1] + UMBRA_POT / 2 + UMBRA_PIANO_L / 2,
        FACE_N,
    ];
    /// render_plan.py:1495 `UMBRA_GRAMOPHONE`: by the south-east corner's tree.
    UMBRA_GRAMOPHONE: [Num; 4] = [
        PLATE - GLASS_IN - UMBRA_GRAMOPHONE_S,
        UMBRA_PLANTS[1][1] + UMBRA_POT / 2,
        PLATE - GLASS_IN,
        UMBRA_PLANTS[1][1] + UMBRA_POT / 2 + UMBRA_GRAMOPHONE_S,
    ];
    /// render_plan.py:1498 `UMBRA_CARD_TABLE`: (x, y) the cluster whose round table is the square card table.
    UMBRA_CARD_TABLE: [Num; 2] = [UMBRA_CLUSTERS[0].0, UMBRA_CLUSTERS[0].1];
    /// render_plan.py:1500 `UMBRA_ART`: wall lines for salon-hung art.
    UMBRA_ART: [[Num; 4]; 5] = [
        [INT_X + INT_WALL, UMBRA_PLANTS[0][1] + UMBRA_POT / 2, INT_X + INT_WALL, UMBRA_DOOR[0]],
        [INT_X + INT_WALL, PARTITION_Y, SPEAK_DOOR[0], PARTITION_Y],
        [UMBRA_BACK[0], PARTITION_Y, UMBRA_BAR[0], PARTITION_Y],
        [UMBRA_BAR[2], PARTITION_Y, UMBRA_BACK[2], PARTITION_Y],
        [UMBRA_BANQUETTES[1][0], PARTITION_Y, UMBRA_BANQUETTES[1][2], PARTITION_Y],
    ];
    /// render_plan.py:1511 `UMBRA_COFFER_FIELD`: the seating field under the coffers.
    UMBRA_COFFER_FIELD: [Num; 4] = [
        UMBRA_SPINE[1],
        UMBRA_BOOTH_Y + BOOTH,
        UMBRA_BANQUETTES[0][0] - *BANQUETTE_REACH,
        UMBRA_FRONT - BAR_STOOL_SET - STOOL_HALF,
    ];
    /// render_plan.py:1533 `UMBRA_FANS`: the wicker ceiling fans.
    UMBRA_FANS: Vec<[Num; 2]> = umbra_fans();
    /// render_plan.py:1566 `UMBRA_COFFERS`: the coffer beams.
    UMBRA_COFFERS: Vec<[Num; 4]> = umbra_coffers();
    /// render_plan.py:1567 `TINTED_GLASS`: the lower facade east of INT_X as lines (north, east, south).
    TINTED_GLASS: [[Num; 4]; 3] = [
        [INT_X, PLATE - GLASS_IN, PLATE - GLASS_IN, PLATE - GLASS_IN],
        [PLATE - GLASS_IN, GLASS_IN, PLATE - GLASS_IN, PLATE - GLASS_IN],
        [INT_X, GLASS_IN, PLATE - GLASS_IN, GLASS_IN],
    ];
    /// render_plan.py:1571 `VIP_RAILS`: the VIP rail strips.
    VIP_RAILS: [[Num; 4]; 4] = vip_rails();
}
