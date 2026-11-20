//! `plan approaches`: `plans/npc_approaches.py`, the NPC approach survey (offline, plan geometry only).
//!
//! For every seat group the plan registers, is it reached from its floor's arrival point at the NPC agent widths, and
//! is the stair route wide enough? It uses the plan's obstacles, targets and walk rule ([`crate::checks::walk`]): a
//! grid point is walkable at a width when its exact distance to every obstacle is at least half the width, and a
//! target is reached when one of the grid points round it is in the flood from the arrival point.
//!
//! [`survey`] returns the text the Python prints, line for line. The first line names the plan file the Python
//! imported, `plans/render_plan.py`, as an absolute path from the checkout the tool runs in ([`plan_path`]).
//!
//! - [`groups`]: the seat groups and the other targets.
//! - [`floor`]: a floor's named obstacles, clearances, bottleneck search and the grid points round a target.

pub mod floor;
pub mod groups;

use std::collections::BTreeSet;

use floor::{Cell, Floor};
use groups::{SeatGroup, seat_groups};

use crate::checks::gap::{min_f, tuple_repr};
use crate::checks::walk::{need, snap};
use crate::consts::{ARRIVAL_LOWER, ARRIVAL_MAIN, FLIGHT_W, INT_X, LANDING_N, LANDING_Y, PARTITION_Y, PORTAL_X1, VOID};
use crate::num::{Float, Int, Num};
use crate::py;
use crate::pyfmt::{fixed, general, repr};
use crate::registry::{Level, Registry, TargetReg};

/// npc_approaches.py:20 `NPC_WIDTH`: customers and staff (AgentRadius 2).
pub const NPC_WIDTH: i64 = 4;
/// npc_approaches.py:21 `UMBRA_NPC_WIDTH`: UMBRA's seat groups (AgentRadius 1.5; README section 4, U10).
pub const UMBRA_NPC_WIDTH: i64 = 3;
/// npc_approaches.py:22 `STAIR_NAVMESH_WIDTH`: the cross-floor stair route passes the navmesh at radius 5 or less
/// (G1).
pub const STAIR_NAVMESH_WIDTH: i64 = 10;
/// The label `survey` gets by default (npc_approaches.py's `--label` default).
pub const DEFAULT_LABEL: &str = "this checkout";
/// The plan file the first line names, from the repository's top.
const PLAN_FILE: &str = "plans/render_plan.py";
/// The floors in the order the survey walks them.
const LEVELS: [Level; 2] = [Level::Main, Level::Lower];
/// The slack under a width's half and under a clearance's cap (`1e-6` and `1e-9` in the Python).
const CAP_SLACK: f64 = 1e-9;

/// A target no agent of its width reached: what the "not reached" section lists.
struct Blocked {
    /// The floor.
    level: Level,
    /// The group's name, or the target's own for an "other" target.
    name: String,
    /// The zone.
    zone: &'static str,
    /// The agent width tried.
    width: i64,
    /// The target's index in the registry.
    target: usize,
    /// The grid point round the target with the widest bottleneck.
    at: Cell,
}

/// npc_approaches.py:85 `zone`: the part of a floor a plan point is in.
#[must_use]
pub fn zone(level: Level, x: Num, y: Num) -> &'static str {
    if level == Level::Main {
        if x < INT_X {
            "HWA main"
        } else if x < PORTAL_X1 {
            "portal"
        } else {
            "east wing"
        }
    } else if x < INT_X {
        "HWA lower"
    } else if y < PARTITION_Y {
        "UMBRA"
    } else {
        "ECLIPSE"
    }
}

/// npc_approaches.py:253 `fmt_w`: a bottleneck as a width: `>=` the cap's width when uncapped, `none` when no path.
#[must_use]
pub fn fmt_w(b: f64, cap: f64) -> String {
    if b >= cap - CAP_SLACK {
        format!(">={}", general(Float(2.0 * cap)))
    } else if b >= 0.0 {
        fixed(Float(2.0 * b), 1)
    } else {
        "none".to_owned()
    }
}

/// The widths the survey uses, `sorted({4, 3, 10} | {t[3] for t in TARGETS})`: a width keeps the int or float it was
/// first written as (the literals win over a target's equal width).
fn widths(reg: &Registry) -> Vec<Num> {
    let mut all: Vec<Num> = vec![Int(NPC_WIDTH), Int(UMBRA_NPC_WIDTH), Int(STAIR_NAVMESH_WIDTH)];
    for t in &reg.targets {
        if !all.contains(&t.width) {
            all.push(t.width);
        }
    }
    py::sorted(all)
}

/// A count as the int Python's `len` gives.
fn count(n: usize) -> i64 {
    i64::try_from(n).unwrap_or(i64::MAX)
}

/// The first line of the survey.
fn header(label: &str, plan_path: &str) -> String {
    format!("== NPC approach survey: {label} ({plan_path})")
}

/// The absolute path of `plans/render_plan.py` in the checkout the tool runs in: the working directory or the nearest
/// folder above it that holds it (the Python printed the absolute path of its own file).
///
/// # Panics
/// When no folder from the working directory upwards holds `plans/render_plan.py`.
#[must_use]
pub fn plan_path() -> String {
    let cwd = std::env::current_dir().unwrap_or_else(|e| panic!("no working directory: {e}"));
    cwd.ancestors()
        .map(|dir| dir.join(PLAN_FILE))
        .find(|p| p.is_file())
        .unwrap_or_else(|| panic!("no {PLAN_FILE} in {} or above it", cwd.display()))
        .display()
        .to_string()
}

/// The line of a group's row in a floor's table.
struct Row<'a> {
    /// The group.
    group: &'a SeatGroup,
    /// Its zone.
    zone: &'static str,
    /// Targets reached at width 4, and at width 3.
    ok: (usize, usize),
    /// How many targets the group has.
    targets: usize,
    /// The worst side's bottleneck at its registered point.
    max_width: f64,
    /// The mean of its target points.
    centre: (Num, Num),
}

impl Row<'_> {
    /// The row as the table prints it.
    fn text(&self, cap: f64) -> String {
        let umbra = self.zone == "UMBRA";
        let seats = match self.group.seats {
            Some(s) if s != 0 => repr(s),
            _ => "-".to_owned(),
        };
        let c3 = if umbra {
            format!("{}/{}", self.ok.1, self.targets)
        } else {
            String::new()
        };
        format!(
            "{:34.34} {:10} {:>5} {:>3}/{:<2} {:>6} {:>6}  ({}, {})",
            self.group.name,
            self.zone,
            seats,
            self.ok.0,
            self.targets,
            c3,
            fmt_w(self.max_width, cap),
            fixed(self.centre.0, 1),
            fixed(self.centre.1, 1)
        )
    }
}

/// The survey of one plan's registry: the text `npc_approaches.py` prints, ending in a newline.
///
/// # Panics
/// Where the Python raises: no `stair top` target on the main floor, a target's widest path ending off the grid on
/// the stair route, or a flood and the bottleneck search disagreeing.
#[must_use]
pub fn survey(reg: &Registry, label: &str, plan_path: &str) -> String {
    let all_widths = widths(reg);
    let cap = py::max_from(all_widths[0], all_widths.iter().copied()).f() / 2.0;
    let mut main = Floor::new(reg, Level::Main, cap);
    let mut lower = Floor::new(reg, Level::Lower, cap);
    let grouping = seat_groups(reg);
    let mut lines: Vec<String> = vec![header(label, plan_path)];

    // the max-bottleneck search agrees with the walk rule's flood at every width used, and every target is reached
    // at its own registered width (what render_plan's walk_report asserts)
    let mut native_bad = 0;
    for (level, floor) in [(Level::Main, &mut main), (Level::Lower, &mut lower)] {
        floor.widest();
        for &w in &all_widths {
            let flood = floor.field().flood(w, floor.start());
            for i in 0..=floor.side() {
                for j in 0..=floor.side() {
                    assert!(
                        flood.contains(i, j) == (floor.best_at((i, j)) >= need(w)),
                        "flood/bottleneck mismatch on {} at width {w}",
                        level.as_str()
                    );
                }
            }
        }
        native_bad += reg
            .targets
            .iter()
            .filter(|t| t.level == level && !floor.reached(&t.points, t.width, t.width).0)
            .count();
    }
    let shown: Vec<String> = all_widths.iter().map(|&w| repr(w)).collect();
    lines.push(format!(
        "self-check: flood == bottleneck search at widths [{}]; targets unreached at their own width: {native_bad} \
         (render_plan's walk_report)",
        shown.join(", ")
    ));

    let floor_of = |level: Level| if level == Level::Main { &main } else { &lower };
    let mut blocked: Vec<Blocked> = Vec::new();
    for level in LEVELS {
        let fl = floor_of(level);
        let rows: Vec<&SeatGroup> = grouping.groups.iter().filter(|g| g.level == level).collect();
        lines.push(format!(
            "\n-- {} floor, from {}: seat groups",
            level.as_str(),
            tuple_repr(&fl.start())
        ));
        lines.push(format!(
            "{:34} {:10} {:>5} {:>6} {:>6} {:>6}  centre",
            "seat group", "zone", "seats", "@4", "@3", "max w"
        ));
        let (mut full4, mut full3, mut n_umbra) = (0, 0, 0);
        for g in &rows {
            let tgts: Vec<&TargetReg> = g.targets.iter().map(|&i| &reg.targets[i]).collect();
            let allpts: Vec<[Num; 2]> = tgts.iter().flat_map(|t| t.points.iter().copied()).collect();
            let n = Int(count(allpts.len()));
            let centre = (
                py::sum(allpts.iter().map(|p| p[0])) / n,
                py::sum(allpts.iter().map(|p| p[1])) / n,
            );
            let zn = zone(level, centre.0, centre.1);
            let umbra = zn == "UMBRA";
            let res4: Vec<_> = tgts
                .iter()
                .map(|t| fl.reached(&t.points, t.width, Int(NPC_WIDTH)))
                .collect();
            let res3: Vec<_> = tgts
                .iter()
                .map(|t| fl.reached(&t.points, t.width, Int(UMBRA_NPC_WIDTH)))
                .collect();
            let ok = (res4.iter().filter(|r| r.0).count(), res3.iter().filter(|r| r.0).count());
            let row = Row {
                group: g,
                zone: zn,
                ok,
                targets: tgts.len(),
                max_width: min_f(tgts.iter().map(|t| fl.target_best(&t.points, 0.0).0)),
                centre,
            };
            full4 += usize::from(ok.0 == tgts.len());
            if umbra {
                n_umbra += 1;
                full3 += usize::from(ok.1 == tgts.len());
            }
            lines.push(row.text(cap));
            let mut tried = vec![(NPC_WIDTH, res4.as_slice())];
            if umbra {
                tried.push((UMBRA_NPC_WIDTH, res3.as_slice()));
            }
            for (width, res) in tried {
                for (&i, &(good, _, at)) in g.targets.iter().zip(res) {
                    if !good {
                        blocked.push(Blocked {
                            level,
                            name: g.name.clone(),
                            zone: zn,
                            width,
                            target: i,
                            at,
                        });
                    }
                }
            }
        }
        lines.push(format!(
            "   {}: groups fully reached at width {NPC_WIDTH}: {full4}/{}{}",
            level.as_str(),
            rows.len(),
            if n_umbra > 0 {
                format!("; UMBRA groups at width {UMBRA_NPC_WIDTH}: {full3}/{n_umbra}")
            } else {
                String::new()
            }
        ));
        let others: Vec<usize> = grouping
            .other
            .iter()
            .copied()
            .filter(|&i| reg.targets[i].level == level)
            .collect();
        let missed: Vec<(usize, Cell)> = others
            .iter()
            .filter_map(|&i| {
                let t = &reg.targets[i];
                let (good, _, at) = fl.reached(&t.points, t.width, Int(NPC_WIDTH));
                (!good).then_some((i, at))
            })
            .collect();
        lines.push(format!(
            "   {}: other targets (doors, rooms, zones, staff points) reached at width {NPC_WIDTH}: {}/{}",
            level.as_str(),
            others.len() - missed.len(),
            others.len()
        ));
        for (i, at) in missed {
            let t = &reg.targets[i];
            blocked.push(Blocked {
                level,
                name: t.name.clone(),
                zone: zone(level, t.points[0][0], t.points[0][1]),
                width: NPC_WIDTH,
                target: i,
                at,
            });
        }
    }

    lines.push(
        "\n-- not reached (floor, group, zone, agent width, target point, max width there, narrowest point on the \
         widest path and its two nearest obstacles)"
            .to_owned(),
    );
    if blocked.is_empty() {
        lines.push("   none".to_owned());
    }
    for b in &blocked {
        lines.push(blocked_line(reg, floor_of(b.level), b, cap));
    }
    lines.extend(stair_route(reg, &main, &lower, cap));
    let unknown: BTreeSet<&str> = grouping.other.iter().map(|&i| reg.targets[i].name.as_str()).collect();
    let unknown: Vec<&str> = unknown.into_iter().collect();
    lines.push(format!(
        "\nother target names (not seat groups): {}",
        unknown.join("; ")
    ));
    lines.push(String::new());
    lines.join("\n")
}

/// One line of the "not reached" section.
fn blocked_line(reg: &Registry, fl: &Floor, b: &Blocked, cap: f64) -> String {
    let t = &reg.targets[b.target];
    let note = match fl.narrowest_at(b.at) {
        None => "no grid point round it is walkable at any width".to_owned(),
        Some(bq) => {
            let ((x, y), near) = fl.gap_at(bq);
            format!(
                "narrowest at ({}, {}), clearance {}: {near}",
                general(Float(x)),
                general(Float(y)),
                fixed(Float(fl.clearance(bq)), 2)
            )
        }
    };
    let first = t.points[0].map(|v| py::round_to(v, 1));
    format!(
        "   {} {} [{}] @{}: target {} (registered width {}), max width {}; {note}",
        b.level.as_str(),
        b.name,
        b.zone,
        b.width,
        tuple_repr(&first),
        general(t.width),
        fmt_w(fl.best_at(b.at), cap)
    )
}

/// The stair route section: main spawn to stair top (main grid), the flights and landing (in neither grid), and the
/// stair foot (the lower floor's arrival point).
fn stair_route(reg: &Registry, fm: &Floor, flo: &Floor, cap: f64) -> Vec<String> {
    let mut lines = vec!["\n-- stair route (main spawn -> stair top -> flights -> stair foot)".to_owned()];
    let st = reg
        .targets
        .iter()
        .find(|t| t.level == Level::Main && t.name == "stair top")
        .unwrap_or_else(|| panic!("IndexError: no main target named stair top"));
    let (b, q) = fm.target_best(&st.points, 0.0);
    for w in [STAIR_NAVMESH_WIDTH, NPC_WIDTH] {
        lines.push(format!(
            "   main: stair top {} from spawn {} at width {w}: {}",
            tuple_repr(&st.points[0]),
            tuple_repr(&ARRIVAL_MAIN[..]),
            if b >= need(Int(w)) { "reached" } else { "NOT reached" }
        ));
    }
    let narrow = fm
        .narrowest_at(q)
        .unwrap_or_else(|| panic!("KeyError: {q:?} is off the main grid"));
    let ((x, y), near) = fm.gap_at(narrow);
    let tail = if b >= cap - CAP_SLACK {
        String::new()
    } else {
        format!(
            "; its narrowest point ({}, {}): {near}",
            general(Float(x)),
            general(Float(y))
        )
    };
    lines.push(format!(
        "   main: widest spawn->stair-top path passes width {}{tail}",
        fmt_w(b, cap)
    ));
    let [[w0, w1], [e0, e1]] = *FLIGHT_W;
    lines.push(format!(
        "   flights: west {} wide, east {} wide; landing {} wide, {} deep at the flight heads and {} deep between the \
         flights ({}..{}) (plan only; neither walk grid models the flights)",
        general(w1 - w0),
        general(e1 - e0),
        general(VOID[2] - VOID[0]),
        general(LANDING_Y - VOID[1]),
        general(LANDING_N - VOID[1]),
        general(w1),
        general(e0)
    ));
    let c = flo.clearance(snap(*ARRIVAL_LOWER));
    for w in [STAIR_NAVMESH_WIDTH, NPC_WIDTH] {
        lines.push(format!(
            "   lower: stair foot {} clearance {}: width {w} {}",
            tuple_repr(&ARRIVAL_LOWER[..]),
            fixed(Float(c), 2),
            if c >= need(Int(w)) { "fits" } else { "does NOT fit" }
        ));
    }
    if let Some(lobby) = reg
        .targets
        .iter()
        .find(|t| t.level == Level::Lower && t.name == "lower lift lobby")
    {
        let (b2, _) = flo.target_best(&lobby.points, 0.0);
        lines.push(format!(
            "   lower: stair foot -> lower lift lobby {} widest path width {}",
            tuple_repr(&lobby.points[0]),
            fmt_w(b2, cap)
        ));
    }
    lines
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_width_is_a_cap_below_which_the_walk_is_none() {
        assert_eq!(fmt_w(6.0, 6.0), ">=12");
        assert_eq!(fmt_w(2.25, 6.0), "4.5");
        assert_eq!(fmt_w(-1.0, 6.0), "none");
    }

    #[test]
    fn zones_split_the_floors_at_the_interior_the_portal_and_the_partition() {
        assert_eq!(zone(Level::Main, Int(10), Int(10)), "HWA main");
        assert_eq!(zone(Level::Main, Int(150), Int(10)), "portal");
        assert_eq!(zone(Level::Main, Int(210), Int(10)), "east wing");
        assert_eq!(zone(Level::Lower, Int(10), Int(10)), "HWA lower");
        assert_eq!(zone(Level::Lower, Int(150), Int(10)), "UMBRA");
        assert_eq!(zone(Level::Lower, Int(150), Int(200)), "ECLIPSE");
    }

    #[test]
    fn the_widths_keep_the_literals_and_sort() {
        let mut reg = Registry::new();
        let group = crate::registry::Group::of("test");
        reg.target_w(Level::Main, "a", &[[Int(1), Int(1)]], Float(10.0), group.clone());
        reg.target_w(Level::Main, "b", &[[Int(1), Int(1)]], Int(6), group.clone());
        reg.target_w(Level::Main, "c", &[[Int(1), Int(1)]], Float(6.0), group);
        let shown: Vec<String> = widths(&reg).iter().map(|&w| repr(w)).collect();
        assert_eq!(shown, ["3", "4", "6", "10"]);
    }
}
