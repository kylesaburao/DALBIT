//! The seat groups of `npc_approaches.py` (`GROUP_LOCALS`, `GROUP_ALIAS`, `PER_SEAT` and `seat_groups`): which
//! registered targets are one group, from the target's name and the caller locals the registry kept for it.
//!
//! A `table` call's targets group by the table's centre (`cx` and `cy` rounded to two places, equal as numbers); a
//! name in [`GROUP_LOCALS`] groups by the `repr` of its named locals (an absent local makes the target a group of its
//! own); every other target is an "other" target (a door, a room, a staff point).

use crate::num::{Int, Num};
use crate::py;
use crate::registry::{Level, Local, Registry};

/// The calling function whose targets group by the table's centre.
const TABLE_FN: &str = "table";
/// The decimals `cx` and `cy` are rounded to in a table's key.
const CENTRE_DECIMALS: i32 = 2;
/// A table seats two sides, each with a target: a target stands for `seats // SIDES` seats.
const SIDES: i64 = 2;

/// npc_approaches.py:48 `GROUP_LOCALS`: the caller locals that identify one seat group, by target name.
const GROUP_LOCALS: &[(&str, &[&str])] = &[
    ("standing table", &["sx", "sy"]),
    ("lounge group", &["ty"]),
    ("cabana", &["cy"]),
    ("garden lounge (south)", &[]),
    ("garden lounge (north)", &[]),
    ("club high-top stool", &["x", "y"]),
    ("club standing top", &["x", "y"]),
    ("club banquette", &["x0", "y0"]),
    ("club lounge sofa group", &["g"]),
    ("VIP rail stools", &["t"]),
    ("club VIP booth", &["x0"]),
    ("service bar", &[]),
    ("speakeasy bar", &[]),
    ("speakeasy cluster seat", &["k"]),
    ("speakeasy banquette", &["x0", "y0"]),
    ("speakeasy booth", &["x0"]),
    ("floor-seating cushion", &[]),
    ("communal counter (south side)", &[]),
    ("communal counter (north side)", &[]),
    ("glass bar (inside, at the stools)", &[]),
    ("bar lounge seat", &["tx", "ty"]),
    ("nook reading chairs", &[]),
    ("nook bench", &[]),
    ("waiting lounge", &[]),
    ("lawn game table", &["gx", "gy"]),
    ("dining booth", &["cx", "cy"]),
    ("window ledge", &["box"]),
    ("floor cushions", &["box"]),
    ("lobby bench", &["r"]),
];

/// npc_approaches.py:79 `GROUP_ALIAS`: the group name a target name reports under.
const GROUP_ALIAS: &[(&str, &str)] = &[
    ("communal counter (south side)", "communal counter"),
    ("communal counter (north side)", "communal counter"),
    ("glass bar (inside, at the stools)", "glass bar stools"),
];

/// npc_approaches.py:81 `PER_SEAT`: names with one target per seat (banquettes: per cocktail table).
const PER_SEAT: &[&str] = &[
    "club high-top stool",
    "speakeasy cluster seat",
    "floor-seating cushion",
    "bar lounge seat",
    "club banquette",
    "speakeasy banquette",
];

/// What identifies a group: Python's key tuple, compared as Python compares it (numbers by value).
#[derive(Clone, Debug, PartialEq)]
enum Key {
    /// `(level, name, round(cx, 2), round(cy, 2))`.
    Table(Level, String, f64, f64),
    /// `(level, name, "#", i)`: a target whose named locals are not all present.
    Alone(Level, String, usize),
    /// `(level, alias or name) + tuple(repr(local) ...)`.
    Named(Level, String, Vec<String>),
}

/// One seat group: `[level, group name, target indices, seats or None]`.
#[derive(Clone, Debug, PartialEq)]
pub struct SeatGroup {
    /// The floor.
    pub level: Level,
    /// The group's name (the aliased name for a named group).
    pub name: String,
    /// The indices of its targets in the registry.
    pub targets: Vec<usize>,
    /// Its seats; `None` once any target's seat count is unknown.
    pub seats: Option<Num>,
}

/// The groups in registration order, and the indices of the targets that are no seat group.
#[derive(Clone, Debug, PartialEq)]
pub struct Grouping {
    /// The seat groups.
    pub groups: Vec<SeatGroup>,
    /// The other targets' indices.
    pub other: Vec<usize>,
}

/// npc_approaches.py:93 `seat_groups`.
///
/// # Panics
/// When a `table` target lacks `cx`, `cy` or `seats` (Python's `KeyError`).
#[must_use]
pub fn seat_groups(reg: &Registry) -> Grouping {
    let mut keys: Vec<Key> = Vec::new();
    let mut groups: Vec<SeatGroup> = Vec::new();
    let mut other: Vec<usize> = Vec::new();
    for (i, t) in reg.targets.iter().enumerate() {
        let (key, name, per) = if t.group.func == TABLE_FN {
            let local = |k: &str| match t.group.local(k) {
                Some(Local::Num(n)) => *n,
                found => panic!("KeyError or not a number: table's local {k} is {found:?}"),
            };
            let key = Key::Table(
                t.level,
                t.name.clone(),
                py::round_to(local("cx"), CENTRE_DECIMALS).f(),
                py::round_to(local("cy"), CENTRE_DECIMALS).f(),
            );
            (key, t.name.clone(), Some(local("seats").floordiv(SIDES)))
        } else if let Some((_, names)) = GROUP_LOCALS.iter().find(|(n, _)| *n == t.name) {
            let per = PER_SEAT.contains(&t.name.as_str()).then_some(Int(1));
            let locals: Option<Vec<String>> = names.iter().map(|n| t.group.local(n).map(Local::repr)).collect();
            match locals {
                None => (Key::Alone(t.level, t.name.clone(), i), t.name.clone(), per),
                Some(locals) => {
                    let shown = GROUP_ALIAS
                        .iter()
                        .find(|(n, _)| *n == t.name)
                        .map_or(t.name.as_str(), |(_, alias)| *alias)
                        .to_owned();
                    (Key::Named(t.level, shown.clone(), locals), shown, per)
                }
            }
        } else {
            other.push(i);
            continue;
        };
        let at = if let Some(at) = keys.iter().position(|k| *k == key) {
            at
        } else {
            keys.push(key);
            groups.push(SeatGroup {
                level: t.level,
                name,
                targets: Vec::new(),
                seats: Some(Int(0)),
            });
            keys.len() - 1
        };
        let group = &mut groups[at];
        group.targets.push(i);
        group.seats = match (group.seats, per) {
            (Some(have), Some(add)) => Some(have + add),
            _ => None,
        };
    }
    Grouping { groups, other }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::num::Float;
    use crate::registry::Group;

    /// A point list holding one point.
    fn at(x: i64, y: i64) -> [[Num; 2]; 1] {
        [[Int(x), Int(y)]]
    }

    #[test]
    fn a_tables_targets_group_by_its_centre_and_count_seats() {
        let mut reg = Registry::new();
        for pt in [at(1, 1), at(1, 9)] {
            let group = Group::of("table")
                .with("cx", Float(23.5))
                .with("cy", Int(4))
                .with("seats", Int(6));
            reg.target(Level::Main, "dining table", &pt, group);
        }
        let group = Group::of("table")
            .with("cx", Int(30))
            .with("cy", Int(4))
            .with("seats", Int(4));
        reg.target(Level::Main, "dining table", &at(5, 5), group);
        let g = seat_groups(&reg);
        assert_eq!(g.groups.len(), 2);
        assert_eq!(g.groups[0].targets, vec![0, 1]);
        assert_eq!(g.groups[0].seats, Some(Int(6)));
        assert_eq!(g.groups[1].seats, Some(Int(2)));
    }

    #[test]
    fn a_named_group_is_keyed_by_its_locals_and_a_missing_local_stands_alone() {
        let mut reg = Registry::new();
        let with_ty = |ty: i64| Group::of("lounge").with("ty", Int(ty));
        reg.target(Level::Main, "lounge group", &at(1, 1), with_ty(10));
        reg.target(Level::Main, "lounge group", &at(2, 1), with_ty(10));
        reg.target(Level::Main, "lounge group", &at(3, 1), with_ty(12));
        reg.target(Level::Main, "lounge group", &at(4, 1), Group::of("lounge"));
        reg.target(Level::Main, "stair top", &at(5, 1), Group::of("main_plan"));
        let g = seat_groups(&reg);
        assert_eq!(g.groups.len(), 3);
        assert_eq!(g.groups[0].targets, vec![0, 1]);
        assert_eq!(g.groups[0].seats, None);
        assert_eq!(g.other, vec![4]);
    }

    #[test]
    fn per_seat_names_count_one_each_and_the_alias_names_the_group() {
        let mut reg = Registry::new();
        reg.target(
            Level::Lower,
            "bar lounge seat",
            &at(1, 1),
            Group::of("f").with("tx", Int(1)).with("ty", Int(2)),
        );
        reg.target(
            Level::Lower,
            "bar lounge seat",
            &at(2, 1),
            Group::of("f").with("tx", Int(1)).with("ty", Int(2)),
        );
        reg.target(Level::Main, "communal counter (south side)", &at(1, 1), Group::of("f"));
        reg.target(Level::Main, "communal counter (north side)", &at(1, 2), Group::of("f"));
        let g = seat_groups(&reg);
        assert_eq!(g.groups[0].seats, Some(Int(2)));
        assert_eq!(g.groups[1].name, "communal counter");
        assert_eq!(g.groups[1].targets, vec![2, 3]);
    }
}
