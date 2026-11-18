//! render_plan.py's ECLIPSE rig and sound (lines 1951 to 2142): the halo rings and their fixtures and cables, the
//! wash, the corona, the line arrays and speakers, the LED wall, lasers and haze, the laser rig (brief 51) and the
//! acoustic panel runs.

use super::eclipse::{CLUB_E, CLUB_HIGHTOPS, VIP_CHAMPAGNE_WALL, VIP_RESTROOM_DOOR};
use super::furniture::{DJ_PLINTH, SPEAKER_H};
use super::hwa_extras::{FACE_E, FACE_N, FACE_S};
use super::lazy;
use super::levels::{AVATAR_H, Z_LOWER};
use super::lower::{CLUB_RIG_GRID, DJ_CLUB_SPEAKERS, INT_WALL, PARTITION_T, SERVICE_BACK, SERVICE_BAR, VIP_LEDGE};
use super::settled::{CLUB_AXIS_Y, DANCE, DJ_CLUB, INT_X, PARTITION_Y, PIT_DEPTH, SPEAK_DOOR, VESTIBULE, VIP_RISE};
use crate::num::{Float, Int, Num, ints};
use crate::py;

/// render_plan.py:1957 `HALO_OUTER_HEADS`: the outer ring's moving heads (parametric degrees).
pub const HALO_OUTER_HEADS: [Num; 4] = ints([0, 90, 180, 270]);
/// render_plan.py:1958 `HALO_OUTER_STROBES`: the outer ring's strobes.
pub const HALO_OUTER_STROBES: [Num; 4] = ints([45, 135, 225, 315]);
/// render_plan.py:1959 `HALO_INNER_HEADS`: the inner ring's moving heads.
pub const HALO_INNER_HEADS: [Num; 4] = ints([45, 135, 225, 315]);
/// render_plan.py:1960 `HALO_INNER_STROBES`: the inner ring's strobes.
pub const HALO_INNER_STROBES: [Num; 2] = ints([90, 270]);
/// render_plan.py:1965 `HALO_INNER_CABLES`: the inner ring's cables.
pub const HALO_INNER_CABLES: [Num; 4] = ints([0, 90, 180, 270]);
/// render_plan.py:2008 `CLUB_SW_SPEAKER_BAY`: the break in the west wall's acoustic panels round each SW speaker.
pub const CLUB_SW_SPEAKER_BAY: Num = Int(2);
/// render_plan.py:2014 `CLUB_SW_CORNER_REACH`: the corner speaker's sound point out from the wall.
pub const CLUB_SW_CORNER_REACH: Num = Int(4);
/// render_plan.py:2019 `CLUB_LED_WALL_T`: the LED panel wall behind the DJ.
pub const CLUB_LED_WALL_T: Num = Int(1);
/// render_plan.py:2024 `CLUB_HAZE_SET`: a haze machine's centre off the DJ platform's front edge.
pub const CLUB_HAZE_SET: Num = Int(1);
/// render_plan.py:2086 `laser_booth_slots`: Kit.ShowVenues.eclipse.Rig's Booth Count, which the plan can't read.
pub const LASER_BOOTH_SLOTS: Num = Int(4);
/// render_plan.py:2104 `CLUB_LASER_STANDOFF`: a wall laser's lens centre off its wall's face line.
pub const CLUB_LASER_STANDOFF: Num = Int(2);
/// `laser_partners`' yaw match tolerance (degrees).
const YAW_MATCH: f64 = 1e-6;
/// A full turn (degrees).
const TURN: i64 = 360;
/// Half a turn: `laser_bearing`'s range ends at it.
const HALF_TURN: f64 = 180.0;

/// render_plan.py:2051 `laser_bearing`: degrees counter-clockwise from plan +x, from (x0, y0) toward (x1, y1), in
/// (-180, 180].
#[must_use]
pub fn laser_bearing(x0: Num, y0: Num, x1: Num, y1: Num) -> Num {
    let a = py::degrees(py::atan2(y1 - y0, x1 - x0));
    Float(if a <= -HALF_TURN { HALF_TURN } else { a + 0.0 })
}

/// render_plan.py:2057 `laser_face_yaw`: the yaw a wall's inner face looks along, its inward normal.
#[must_use]
pub fn laser_face_yaw(face: Num) -> Num {
    let (nx, ny) = if face == FACE_N {
        (0, 1)
    } else if face == FACE_S {
        (0, -1)
    } else if face == FACE_E {
        (1, 0)
    } else {
        (-1, 0)
    };
    laser_bearing(Int(0), Int(0), Int(nx), Int(ny))
}

/// render_plan.py:2063 `laser_mirror`: (x, y, yaw) reflected across the line through the stage point and the floor's
/// centre.
#[must_use]
pub fn laser_mirror(x: Num, y: Num, yaw: Num) -> [Num; 3] {
    let (ax, ay) = (CLUB_LASER_STAGE[0], CLUB_LASER_STAGE[1]);
    let (bx, by) = (CLUB_LASER_FLOOR[0], CLUB_LASER_FLOOR[1]);
    let ux = (bx - ax) / py::dist((ax, ay), (bx, by));
    let uy = (by - ay) / py::dist((ax, ay), (bx, by));
    let t = (x - ax) * ux + (y - ay) * uy;
    let (rx, ry) = (2 * (ax + t * ux) - x, 2 * (ay + t * uy) - y);
    let axis = py::degrees(py::atan2(uy, ux));
    let turned = py::radians(2 * Float(axis) - yaw);
    [
        rx,
        ry,
        laser_bearing(Int(0), Int(0), Float(py::cos(turned)), Float(py::sin(turned))),
    ]
}

/// render_plan.py:2073 `laser_partners`: each row (x, y, z, yaw, ...) with its mirror partner's 1-based place inserted
/// after the yaw: of the rows whose yaw is its mirrored yaw, the one nearest its mirrored point (the first of equals).
/// The Python's mutual-partners assert is a test here.
#[must_use]
pub fn laser_partners(rows: &[Vec<Num>]) -> Vec<Vec<Num>> {
    rows.iter()
        .map(|row| {
            let [mx, my, myaw] = laser_mirror(row[0], row[1], row[3]);
            let mut best: Option<(usize, f64)> = None;
            for (k, r) in rows.iter().enumerate() {
                if py::remainder(r[3] - myaw, Int(TURN)).abs() < YAW_MATCH {
                    let d = py::dist((mx, my), (r[0], r[1]));
                    if best.is_none_or(|(_, b)| d < b) {
                        best = Some((k, d));
                    }
                }
            }
            let partner = best.and_then(|(k, _)| i64::try_from(k + 1).ok()).unwrap_or_default();
            let mut out = row[..4].to_vec();
            out.push(Int(partner));
            out.extend_from_slice(&row[4..]);
            out
        })
        .collect()
}

/// render_plan.py:2111 `laser_off_face`: (x, y) on a wall's face line moved CLUB_LASER_STANDOFF in along the face's
/// inward normal.
#[must_use]
pub fn laser_off_face(x: Num, y: Num, face: Num) -> [Num; 2] {
    let t = py::radians(laser_face_yaw(face));
    [
        x + CLUB_LASER_STANDOFF * py::round(Float(py::cos(t))),
        y + CLUB_LASER_STANDOFF * py::round(Float(py::sin(t))),
    ]
}

lazy! {
    /// render_plan.py:1951 `CLUB_RIG_MIN_Z`: nothing in the rig hangs lower than this over a walkable floor.
    CLUB_RIG_MIN_Z: Num = 2 * AVATAR_H;
    /// render_plan.py:1952 `HALO_OUTER`: (cx, cy, rx, ry) the halo's outer oval over the pit's centre.
    HALO_OUTER: [Num; 4] = [(DANCE[0] + DANCE[2]) / 2, (DANCE[1] + DANCE[3]) / 2, Int(15), Int(30)];
    /// render_plan.py:1955 `HALO_INNER`: the inner ring, a circle on the same centre.
    HALO_INNER: [Num; 4] = [HALO_OUTER[0], HALO_OUTER[1], Int(8), Int(8)];
    /// render_plan.py:1961 `halo_fix`: the outer ring's fixtures in order.
    HALO_FIX: Vec<Num> = py::sorted(HALO_OUTER_HEADS.iter().chain(HALO_OUTER_STROBES.iter()).copied().collect());
    /// render_plan.py:1962 `HALO_OUTER_CABLES`: the outer ring's cables, midway between its fixtures.
    HALO_OUTER_CABLES: Vec<Num> = HALO_FIX
        .iter()
        .zip(HALO_FIX.iter().skip(1).copied().chain(std::iter::once(HALO_FIX[0] + TURN)))
        .map(|(&a, b)| (a + b) / 2)
        .collect();
    /// render_plan.py:1968 `WASH_PARS`: the colour wash's par cans, on the outer cables nearest the pit's ends.
    WASH_PARS: Vec<Num> = HALO_OUTER_CABLES
        .iter()
        .copied()
        .filter(|&a| py::sin(py::radians(a)).abs() > py::cos(py::radians(a)).abs())
        .collect();
    /// render_plan.py:1972 `CORONA`: (cx, cy, rx, ry) the thin LED oval under the ceiling round the halo.
    CORONA: [Num; 4] = [
        (DANCE[0] + DANCE[2]) / 2,
        (DANCE[1] + DANCE[3]) / 2,
        (DANCE[2] - DANCE[0]) / 2,
        (DANCE[3] - DANCE[1]) / 2,
    ];
    /// render_plan.py:1975 `CORONA_LIGHTS`: the corona's lights at parametric angles.
    CORONA_LIGHTS: Vec<Num> = py::range(Int(0), Int(TURN), Int(45));
    /// render_plan.py:1985 `club_grid`: the rig grid's lines inside the pit, from its west edge.
    CLUB_GRID: Vec<Num> = py::range(Int(1), py::int((DANCE[2] - DANCE[0]).floordiv(CLUB_RIG_GRID)), Int(1))
        .into_iter()
        .map(|k| py::float(DANCE[0] + k * CLUB_RIG_GRID))
        .collect();
    /// render_plan.py:1989 `club_tx`: the outer rig grid lines a grid in from the pit's ends (x).
    CLUB_TX: [Num; 2] = [CLUB_GRID[0], CLUB_GRID[CLUB_GRID.len() - 1]];
    /// render_plan.py:1989 `club_ty`: (y).
    CLUB_TY: [Num; 2] = [DANCE[1] + CLUB_RIG_GRID, DANCE[3] - CLUB_RIG_GRID];
    /// render_plan.py:1990 `CLUB_ARRAYS`: the flown line arrays, SW, SE, NW, NE.
    CLUB_ARRAYS: [[Num; 2]; 4] = [
        [CLUB_TX[0], CLUB_TY[0]],
        [CLUB_TX[1], CLUB_TY[0]],
        [CLUB_TX[0], CLUB_TY[1]],
        [CLUB_TX[1], CLUB_TY[1]],
    ];
    /// render_plan.py:1994 `CLUB_SPEAKER_PAIR`: the VIP's ceiling pair's spacing.
    CLUB_SPEAKER_PAIR: Num = 3 * CLUB_RIG_GRID;
    /// render_plan.py:1998 `CLUB_VIP_SPEAKERS`: (x, y) the VIP's ceiling pair about its sound point.
    CLUB_VIP_SPEAKERS: [[Num; 2]; 2] = [Int(-1), Int(1)].map(|s| {
        [(VIP_LEDGE[0] + VIP_LEDGE[2]) / 2 + s * *CLUB_SPEAKER_PAIR / 2, (VIP_LEDGE[1] + VIP_LEDGE[3]) / 2]
    });
    /// render_plan.py:2000 `CLUB_BAR_SPEAKER`: the wall speaker over the back-bar.
    CLUB_BAR_SPEAKER: [Num; 2] = [INT_X + INT_WALL, (SERVICE_BAR[1] + SERVICE_BAR[3]) / 2];
    /// render_plan.py:2003 `CLUB_SW_SPEAKER`: the wall speaker between the two southern high-tops.
    CLUB_SW_SPEAKER: [Num; 2] = [INT_X + INT_WALL, (CLUB_HIGHTOPS[0][1] + CLUB_HIGHTOPS[1][1]) / 2];
    /// render_plan.py:2006 `CLUB_SW_SOUND`: its sound point.
    CLUB_SW_SOUND: [Num; 2] = [CLUB_HIGHTOPS[0][0], CLUB_SW_SPEAKER[1]];
    /// render_plan.py:2011 `CLUB_SW_CORNER_SPEAKER`: the corner's own wall speaker.
    CLUB_SW_CORNER_SPEAKER: [Num; 2] = [INT_X + INT_WALL, (PARTITION_Y + PARTITION_T + CLUB_HIGHTOPS[0][1]) / 2];
    /// render_plan.py:2016 `CLUB_SW_CORNER_SOUND`: its sound point.
    CLUB_SW_CORNER_SOUND: [Num; 2] = [CLUB_SW_CORNER_SPEAKER[0] + CLUB_SW_CORNER_REACH, CLUB_SW_CORNER_SPEAKER[1]];
    /// render_plan.py:2020 `CLUB_LED_WALL`: the LED wall against the east glass.
    CLUB_LED_WALL: [Num; 4] = [*CLUB_E - CLUB_LED_WALL_T, DJ_CLUB[1], *CLUB_E, DJ_CLUB[3]];
    /// render_plan.py:2022 `CLUB_LASERS`: the violet laser emitters on the DJ's speakers.
    CLUB_LASERS: [[Num; 2]; 2] = DJ_CLUB_SPEAKERS.map(|s| [(s[0] + s[2]) / 2, (s[1] + s[3]) / 2]);
    /// render_plan.py:2026 `CLUB_HAZE_FLOOR`: the haze machine on the club floor.
    CLUB_HAZE_FLOOR: [[Num; 2]; 1] =
        [[DJ_CLUB[0] - CLUB_HAZE_SET, (DJ_CLUB_SPEAKERS[0][1] + DJ_CLUB_SPEAKERS[0][3]) / 2]];
    /// render_plan.py:2029 `CLUB_HAZE`: the haze machine on the platform.
    CLUB_HAZE: [[Num; 2]; 1] = [[DJ_CLUB[0] + CLUB_HAZE_SET, (DJ_CLUB[3] + DJ_CLUB_SPEAKERS[1][1]) / 2]];
    /// render_plan.py:2035 `laser_z`: every new emitter's lens height.
    LASER_Z: Num = *CLUB_RIG_MIN_Z + py::max(VIP_RISE, DJ_PLINTH);
    /// render_plan.py:2038 `CLUB_LASER_CEILING`: the laser ceiling's plane.
    CLUB_LASER_CEILING: Num = *LASER_Z;
    /// render_plan.py:2040 `CLUB_LASER_STAGE`: (x, y, z) the star's point over the console.
    CLUB_LASER_STAGE: [Num; 3] =
        [(DJ_CLUB[0] + DJ_CLUB[2]) / 2, (DJ_CLUB[1] + DJ_CLUB[3]) / 2, Z_LOWER + DJ_PLINTH + SPEAKER_H];
    /// render_plan.py:2044 `CLUB_LASER_FLOOR`: (x, y, z) the dance floor's centre.
    CLUB_LASER_FLOOR: [Num; 3] = [(DANCE[0] + DANCE[2]) / 2, (DANCE[1] + DANCE[3]) / 2, Z_LOWER - PIT_DEPTH];
    /// render_plan.py:2046 `CLUB_LASER_HALO`: (cx, cy, rx, ry, z) the ring round the floor in the lens plane.
    CLUB_LASER_HALO: [Num; 5] = [CORONA[0], CORONA[1], CORONA[2], CORONA[3], *LASER_Z];
    /// render_plan.py:2087 `CLUB_LASERS_BOOTH`: (x, y, z, yaw, partner) behind the DJ booth.
    CLUB_LASERS_BOOTH: Vec<Vec<Num>> = laser_partners(
        &py::upto(LASER_BOOTH_SLOTS)
            .into_iter()
            .map(|k| {
                vec![
                    (DJ_CLUB[2] + CLUB_LED_WALL[0]) / 2,
                    DJ_CLUB[1] + (k + 0.5) * (DJ_CLUB[3] - DJ_CLUB[1]) / LASER_BOOTH_SLOTS,
                    *LASER_Z,
                    laser_bearing(CLUB_LASER_STAGE[0], CLUB_LASER_STAGE[1], CLUB_LASER_FLOOR[0], CLUB_LASER_FLOOR[1]),
                ]
            })
            .collect::<Vec<_>>(),
    );
    /// render_plan.py:2094 `laser_west`: the west wall's inner face.
    LASER_WEST: Num = INT_X + INT_WALL;
    /// render_plan.py:2095 `laser_west_off`: the west pair's offset from the axis.
    LASER_WEST_OFF: Num = (VESTIBULE[3] + SERVICE_BACK[1]) / 2 - CLUB_AXIS_Y;
    /// render_plan.py:2099 `laser_south`: the south partition's ECLIPSE face.
    LASER_SOUTH: Num = PARTITION_Y + PARTITION_T;
    /// render_plan.py:2100 `laser_ns_x`: the north and south pairs' x.
    LASER_NS_X: [Num; 2] =
        [(SPEAK_DOOR[0] + SPEAK_DOOR[1]) / 2, (VIP_RESTROOM_DOOR[0] + VIP_RESTROOM_DOOR[1]) / 2];
    /// render_plan.py:2117 `CLUB_LASERS_WALL`: (x, y, z, yaw, partner, face) the wall lasers.
    CLUB_LASERS_WALL: Vec<Vec<Num>> = {
        let row = |[x, y]: [Num; 2], face: Num| vec![x, y, *LASER_Z, laser_face_yaw(face), face];
        let rows: Vec<Vec<Num>> = [Int(-1), Int(1)]
            .into_iter()
            .map(|s| row(laser_off_face(*LASER_WEST, CLUB_AXIS_Y + s * *LASER_WEST_OFF, FACE_E), FACE_E))
            .chain(LASER_NS_X.iter().map(|&x| row(laser_off_face(x, *CLUB_E, FACE_S), FACE_S)))
            .chain(LASER_NS_X.iter().map(|&x| row(laser_off_face(x, *LASER_SOUTH, FACE_N), FACE_N)))
            .collect();
        laser_partners(&rows)
    };
    /// render_plan.py:2129 `CLUB_ACOUSTIC_RUNS`: (x0, y0, x1, y1, face) black fabric panels on the wall faces.
    CLUB_ACOUSTIC_RUNS: [[Num; 5]; 8] = {
        let (w, s) = (INT_X + INT_WALL, PARTITION_Y + PARTITION_T);
        let bay = CLUB_SW_SPEAKER_BAY / 2;
        [
            [w, s, w, CLUB_SW_CORNER_SPEAKER[1] - bay, FACE_E],
            [w, CLUB_SW_CORNER_SPEAKER[1] + bay, w, CLUB_SW_SPEAKER[1] - bay, FACE_E],
            [w, CLUB_SW_SPEAKER[1] + bay, w, VESTIBULE[1], FACE_E],
            [w, VESTIBULE[3], w, SERVICE_BACK[1], FACE_E],
            [w, SERVICE_BACK[3], w, *CLUB_E, FACE_E],
            [w, s, SPEAK_DOOR[0], s, FACE_N],
            [SPEAK_DOOR[1], s, VIP_RESTROOM_DOOR[0], s, FACE_N],
            [VIP_CHAMPAGNE_WALL[1], s, *CLUB_E, s, FACE_N],
        ]
    };
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::consts::hwa_extras::FACE_W;

    /// render_plan.py:2082's assert: the laser partners are mutual.
    #[test]
    fn laser_partners_are_mutual() {
        for rows in [&*CLUB_LASERS_BOOTH, &*CLUB_LASERS_WALL] {
            for (i, r) in rows.iter().enumerate() {
                let k = usize::try_from(r[4].as_int().unwrap()).unwrap();
                assert_eq!(rows[k - 1][4], Int(i64::try_from(i + 1).unwrap()));
            }
        }
    }

    #[test]
    fn west_faces_use_the_west_normal() {
        assert_eq!(laser_face_yaw(FACE_W).f(), HALF_TURN);
    }
}
