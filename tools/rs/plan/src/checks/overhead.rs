//! The ceiling and rig reports: render_plan.py:4005 `corona_report` (ECLIPSE's corona against every halo cable and
//! line-array point), :4019 `umbra_spine_report` (UMBRA's spine width) and :4045 `overhead_report` (HWA lower's
//! overhead pieces against each other, the duct, the walls and the columns).
//!
//! The corona and overhead reports read their rig inputs as arguments (`corona_report_with`, `overhead_report_with`),
//! which `corona_report` and `overhead_report` fill from the constants; a test passes an edited list where the Python's
//! mutation rebinds the global.
//!
//! Corona and overhead sort their gaps by value then name and take `bad` from the sorted list; the spine keeps the
//! first narrowest width.

use std::io::{self, Write};

use super::gap::{cmp_f, min_f, verdict};
use crate::consts::{
    _OVERHEAD, _WALLS, CLEAR_PRIMARY, CLUB_ARRAYS, CORONA, CORONA_CLEAR, GLASS_IN, HALO_INNER, HALO_INNER_CABLES,
    HALO_OUTER, HALO_OUTER_CABLES, HWA_CEILING_CLEAR, HWA_CEILING_SERVICES, HWA_DOWN_SEATING, HWA_DOWN_WALK, HWA_DUCT,
    HWA_EXIT_SIGNS, HWA_HOOD_RODS, INT_WALL, INT_X, PARTITION_Y, PLATE, ROOM_DOWNLIGHTS, SPEAK_DOOR, UMBRA_DOOR_LEAF,
    WALK_STEP, Walls, overhead_gap,
};
use crate::draw::eclipse::halo_point;
use crate::num::{Int, Num};
use crate::py;
use crate::pyfmt::{fixed_width, general};
use crate::registry::{Level, Registry};

/// `oval_gap`'s default sample count: the oval's line sampled every tenth of a degree.
const OVAL_SAMPLES: i64 = 3600;
/// How many tightest corona gaps print.
const TIGHTEST_CORONA: usize = 3;
/// How many tightest overhead gaps print.
const TIGHTEST_OVERHEAD: usize = 3;
/// Python's tolerance under a need (`need - 1e-6`).
const TOLERANCE: f64 = 1e-6;
/// The spine's west-wall name when no piece stands against the wall.
const WEST_WALL: &str = "west wall";
/// The spine's east end name when no piece stands east of the wall.
const GLASS: &str = "glass";

/// A measured piece: its gap and its name, as the Python's `(gap, name)` tuple sorts.
struct Named {
    /// The plan distance.
    g: f64,
    /// What it is.
    name: String,
}

/// Python's order of two `(gap, name)` tuples.
fn cmp_named(a: &Named, b: &Named) -> std::cmp::Ordering {
    cmp_f(a.g, b.g).then_with(|| a.name.cmp(&b.name))
}

/// Prints the `tightest` and `VIOLATION` lines of a sorted gap list: the first `tightest` entries, then every entry
/// under `min`.
fn print_sorted(gaps: &[Named], tightest: usize, min: Num, out: &mut impl Write) -> io::Result<()> {
    for n in gaps.iter().take(tightest) {
        writeln!(out, "  tightest  {}  {}", fixed_width(n.g, 5, 2), n.name)?;
    }
    for n in gaps.iter().filter(|n| n.g < (min - TOLERANCE).f()) {
        writeln!(out, "  VIOLATION {}  {}", fixed_width(n.g, 5, 2), n.name)?;
    }
    Ok(())
}

/// render_plan.py:4000 `oval_gap`: the plan distance from (x, y) to the oval's line, sampled every tenth of a degree.
fn oval_gap(o: &[Num; 4], x: Num, y: Num) -> f64 {
    min_f(py::upto(Int(OVAL_SAMPLES)).into_iter().map(|i| {
        let p = halo_point(o, Int(360) * i / Int(OVAL_SAMPLES));
        py::dist((x, y), (p[0], p[1]))
    }))
}

/// render_plan.py:4005 `corona_report`: the corona clears every halo cable and line-array point in plan by
/// `CORONA_CLEAR`.
///
/// # Errors
/// When `out` fails.
pub fn corona_report(out: &mut impl Write) -> io::Result<()> {
    corona_report_with(&CLUB_ARRAYS[..], out)
}

/// `corona_report` over the given line-array points (`CLUB_ARRAYS` when nothing rebinds it).
///
/// # Errors
/// When `out` fails.
pub fn corona_report_with(club_arrays: &[[Num; 2]], out: &mut impl Write) -> io::Result<()> {
    let mut pts: Vec<(String, [Num; 2])> = HALO_OUTER_CABLES
        .iter()
        .map(|&d| (format!("outer halo cable {}", general(d)), halo_point(&HALO_OUTER, d)))
        .collect();
    pts.extend(
        HALO_INNER_CABLES
            .iter()
            .map(|&d| (format!("inner halo cable {}", general(d)), halo_point(&HALO_INNER, d))),
    );
    pts.extend(
        club_arrays
            .iter()
            .enumerate()
            .map(|(i, &q)| (format!("line array {}", i + 1), q)),
    );
    let mut gaps: Vec<Named> = pts
        .into_iter()
        .map(|(name, q)| Named {
            g: oval_gap(&CORONA, q[0], q[1]),
            name,
        })
        .collect();
    gaps.sort_by(cmp_named);
    let bad = gaps.iter().filter(|n| n.g < (CORONA_CLEAR - TOLERANCE).f()).count();
    writeln!(
        out,
        "corona clearance (min {CORONA_CLEAR}): {} rig points checked, {bad} below minimum",
        gaps.len()
    )?;
    print_sorted(&gaps, TIGHTEST_CORONA, CORONA_CLEAR, out)
}

/// A registered footprint of the lower floor the spine measures.
struct SpineBox {
    /// x0, y0, x1, y1.
    rect: [Num; 4],
    /// The footprint's name.
    name: String,
}

/// The narrowest point found along the spine.
struct Worst {
    /// The clear width.
    gap: Num,
    /// Where along y.
    y: Num,
    /// The piece on the west side.
    west: String,
    /// The piece on the east side.
    east: String,
}

/// render_plan.py:4019 `umbra_spine_report`: UMBRA's spine (binding at `CLEAR_PRIMARY`): the least clear width, at
/// every `WALK_STEP` from the parked bar-lounge bookcase leaf to a door's width short of the partition (the speak
/// door's swing), between the west wall or the pieces against it and the nearest registered piece east of them.
/// Returns 0 when the spine is wide enough, else 1.
///
/// # Errors
/// When `out` fails.
///
/// # Panics
/// When the walk along the spine has no step, as the Python's unpacking of `None` raises `TypeError`.
pub fn umbra_spine_report(reg: &Registry, out: &mut impl Write) -> io::Result<usize> {
    let w = INT_X + INT_WALL;
    let (lo, hi) = (UMBRA_DOOR_LEAF[3], PARTITION_Y - (SPEAK_DOOR[1] - SPEAK_DOOR[0]));
    let boxes: Vec<SpineBox> = reg
        .obst
        .iter()
        .filter(|o| o.level == Level::Lower && o.rect[0] >= w - TOLERANCE && o.rect[1] < hi && o.rect[3] > lo)
        .map(|o| SpineBox {
            rect: o.rect,
            name: o.name.clone(),
        })
        .collect();
    let mut worst: Option<Worst> = None;
    for k in py::upto(py::int((hi - lo) / WALK_STEP) + 1) {
        let y = lo + k * WALK_STEP;
        let here: Vec<&SpineBox> = boxes.iter().filter(|b| b.rect[1] < y && y < b.rect[3]).collect();
        let wall: Vec<&SpineBox> = here.iter().copied().filter(|b| b.rect[0] <= w + TOLERANCE).collect();
        let left = py::max_from(w, wall.iter().map(|b| b.rect[2]));
        let mut right: Option<&SpineBox> = None;
        for b in here.iter().copied().filter(|b| b.rect[0] > left) {
            if right.is_none_or(|r| b.rect[0] < r.rect[0]) {
                right = Some(b);
            }
        }
        let gap = right.map_or(PLATE - GLASS_IN, |r| r.rect[0]) - left;
        if worst.as_ref().is_none_or(|ws| gap < ws.gap) {
            let mut widest: Option<&SpineBox> = None;
            for b in wall.iter().copied() {
                if widest.is_none_or(|m| b.rect[2] > m.rect[2]) {
                    widest = Some(b);
                }
            }
            worst = Some(Worst {
                gap,
                y,
                west: widest.map_or(WEST_WALL, |b| b.name.as_str()).to_owned(),
                east: right.map_or(GLASS, |r| r.name.as_str()).to_owned(),
            });
        }
    }
    let Some(Worst { gap, y, west, east }) = worst else {
        panic!("TypeError: cannot unpack non-iterable NoneType object");
    };
    let ok = gap >= CLEAR_PRIMARY - TOLERANCE;
    writeln!(
        out,
        "UMBRA spine (min {CLEAR_PRIMARY}): {} {} at y {y} ({west} ↔ {east})",
        verdict(ok),
        fixed_width(gap, 5, 2)
    )?;
    Ok(usize::from(!ok))
}

/// `(x, y)` as the Python's `{x:g}, {y:g}` shows a point.
fn point_text(x: Num, y: Num) -> String {
    format!("({}, {})", general(x), general(y))
}

/// render_plan.py:4045 `overhead_report`: HWA lower's overhead pieces (exit signs, ceiling services, room
/// downlights) clear every downlight, hood rod and the duct by `HWA_CEILING_CLEAR` in plan; the services and room
/// downlights also clear the walls and columns. Returns how many are below the minimum.
///
/// # Errors
/// When `out` fails.
pub fn overhead_report(out: &mut impl Write) -> io::Result<usize> {
    overhead_report_with(&Overhead::of_consts(), out)
}

/// The lists `overhead_report` reads as the Python's globals at the call: the exit signs, the ceiling services and the
/// room downlights (`_OVERHEAD`, which the services and room downlights are measured against, stays as imported).
#[derive(Clone, Debug)]
pub struct Overhead {
    /// `HWA_EXIT_SIGNS`: (x, y, facing).
    pub exit_signs: Vec<[Num; 3]>,
    /// `HWA_CEILING_SERVICES`.
    pub ceiling_services: Vec<[Num; 2]>,
    /// `ROOM_DOWNLIGHTS`.
    pub room_downlights: Vec<[Num; 2]>,
}

impl Overhead {
    /// The constants' values.
    #[must_use]
    pub fn of_consts() -> Overhead {
        Overhead {
            exit_signs: HWA_EXIT_SIGNS.to_vec(),
            ceiling_services: HWA_CEILING_SERVICES.clone(),
            room_downlights: ROOM_DOWNLIGHTS.clone(),
        }
    }
}

/// `overhead_report` over the given lists.
///
/// # Errors
/// When `out` fails.
pub fn overhead_report_with(lists: &Overhead, out: &mut impl Write) -> io::Result<usize> {
    let mut gaps: Vec<Named> = Vec::new();
    // an exit sign keeps clear of the downlights, hood rods and room downlights, and the duct alone
    let signs_clear: Vec<[Num; 2]> = HWA_DOWN_SEATING
        .iter()
        .chain(HWA_DOWN_WALK.iter())
        .chain(HWA_HOOD_RODS.iter())
        .chain(lists.room_downlights.iter())
        .copied()
        .collect();
    let duct: Walls = (vec![*HWA_DUCT], Vec::new());
    for &[x, y, _] in &lists.exit_signs {
        gaps.push(Named {
            g: overhead_gap(x, y, &signs_clear, &duct),
            name: format!("exit sign {}", point_text(x, y)),
        });
    }
    for &[x, y] in &lists.ceiling_services {
        gaps.push(Named {
            g: overhead_gap(x, y, &_OVERHEAD, &_WALLS),
            name: format!("ceiling service {}", point_text(x, y)),
        });
    }
    // each room downlight clears every hood rod, every other overhead piece, the walls and the columns
    for &[x, y] in &lists.room_downlights {
        let others: Vec<[Num; 2]> = _OVERHEAD.iter().filter(|q| **q != [x, y]).copied().collect();
        gaps.push(Named {
            g: overhead_gap(x, y, &others, &_WALLS),
            name: format!("room downlight {}", point_text(x, y)),
        });
    }
    gaps.sort_by(cmp_named);
    let min = *HWA_CEILING_CLEAR;
    let bad = gaps.iter().filter(|n| n.g < (min - TOLERANCE).f()).count();
    writeln!(
        out,
        "HWA overhead clearance (min {}): {} pieces checked, {bad} below minimum",
        general(min),
        gaps.len()
    )?;
    print_sorted(&gaps, TIGHTEST_OVERHEAD, min, out)?;
    Ok(bad)
}
