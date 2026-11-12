//! The venue's run contract both show sections write (`studio/context/seoul_show_runs.py`, s3's): the run ids'
//! parts, the domain rows' fixed fields and the stadium wall's roles and runs, under the Python's names. Production's
//! rig runs and the towers' runs keep their own tables.

use crate::consts::source::{PyDatum, PyValue};

/// The show runs' module.
pub const SHOW_RUNS_PY: &str = "studio/context/seoul_show_runs.py";

/// The separator between a run id's parts (`ID_SEP`).
pub const ID_SEP: &str = ".";
/// A house-added object's id prefix (`HOUSE`; rows.md: `house.<group>.<role>.<nnn>`).
pub const HOUSE: &str = "house";
/// A run's number within its (group, role), from [`NUMBER_MIN`] (`NUMBER`).
pub const NUMBER: &str = "%03d";
/// [`NUMBER`]'s width (`NUMBER_DIGITS`).
pub const NUMBER_DIGITS: usize = 3;
/// A run's first number (`NUMBER_MIN`).
pub const NUMBER_MIN: u32 = 1;
/// The archive group the stadium wall's runs belong to (`STADIUM_GROUP`, `seoul_stadium_wall_forks.GROUP`).
pub const STADIUM_GROUP: &str = "stadium";

/// A domain's open-line topology, u from its first sample to its last (`TOPOLOGY_PATH`,
/// RoomNames.DomainTopology.Path).
pub const TOPOLOGY_PATH: &str = "path";
/// A domain's closed-loop topology (`TOPOLOGY_RING`, RoomNames.DomainTopology.Ring).
pub const TOPOLOGY_RING: &str = "ring";
/// u of sample 1 (`DOMAIN_ORIGIN`).
pub const DOMAIN_ORIGIN: u32 = 0;
/// u rises with the sample number (`DOMAIN_DIRECTION`).
pub const DOMAIN_DIRECTION: u32 = 1;
/// A radius is a share of the venue's widest run, in (0, 1] (`RADIUS_MAX`).
pub const RADIUS_MAX: f64 = 1.0;
/// Every stadium wall run's radius share: the wall stands outside the rig's widest ring (`STADIUM_RADIUS`).
pub const STADIUM_RADIUS: f64 = RADIUS_MAX;
/// Every run has a sample (`SAMPLE_MIN`).
pub const SAMPLE_MIN: u32 = 1;

/// The forks' Tower white show lines' role (`FORK_ROLE`).
pub const FORK_ROLE: &str = "fork_line";
/// The forks' runs: three mouth edge beams, two branch families each (`FORK_RUNS`).
pub const FORK_RUNS: u32 = 6;
/// The lit flutes in the outer base (`BASE_GROOVE_ROLE`, brief 56 item 50).
pub const BASE_GROOVE_ROLE: &str = "base_groove";
/// The chasing band at the concourse roof line (`BAND_ROLE`, item 51).
pub const BAND_ROLE: &str = "band";
/// Each louvre's inner edge (`LOUVRE_EDGE_ROLE`, item 52).
pub const LOUVRE_EDGE_ROLE: &str = "louvre_edge";
/// The ring beam's underside (`RING_LINE_ROLE`, item 55).
pub const RING_LINE_ROLE: &str = "ring_beam_line";
/// The arch's broad line (`ARCH_LINE_ROLE`, item 56).
pub const ARCH_LINE_ROLE: &str = "arch_line";
/// Up the inner piers, facing the crowd (`INNER_PIER_ROLE`, item 58).
pub const INNER_PIER_ROLE: &str = "inner_pier_line";
/// The white band round each tower's collar (`RING_BAND_ROLE`, item 59).
pub const RING_BAND_ROLE: &str = "tower_ring_band";
/// A drum role's runs: one per drum sector, the rig's sectors (`WALL_SECTORS`).
pub const WALL_SECTORS: u32 = 6;
/// The arrival arch's line: one run (`WALL_ARCHES`).
pub const WALL_ARCHES: u32 = 1;
/// The ring role's runs: one per tower's collar band (`WALL_TOWERS`).
pub const WALL_TOWERS: u32 = 3;

/// A role's runs: its topology and how many (`(topology, count)` in `WALL_LINE_RUNS`).
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct RoleRuns {
    /// The role.
    pub role: &'static str,
    /// Its runs' topology.
    pub topology: &'static str,
    /// Its runs, numbered from [`NUMBER_MIN`].
    pub count: u32,
}

const fn runs(role: &'static str, count: u32) -> RoleRuns {
    RoleRuns {
        role,
        topology: TOPOLOGY_PATH,
        count,
    }
}

/// The wall's white show lines' runs in their export order (`WALL_LINE_RUNS`).
pub const WALL_LINE_RUNS: [RoleRuns; 7] = [
    runs(BASE_GROOVE_ROLE, WALL_SECTORS),
    runs(BAND_ROLE, WALL_SECTORS),
    runs(LOUVRE_EDGE_ROLE, WALL_SECTORS),
    runs(RING_LINE_ROLE, WALL_SECTORS),
    runs(ARCH_LINE_ROLE, WALL_ARCHES),
    runs(INNER_PIER_ROLE, WALL_SECTORS),
    runs(RING_BAND_ROLE, WALL_TOWERS),
];

/// The forks' runs, which export before the wall's lines (`STADIUM_RUNS`' first entry).
pub const FORK_LINE_RUNS: RoleRuns = runs(FORK_ROLE, FORK_RUNS);

/// Every stadium run's role in export order: the forks', then the wall's lines (`STADIUM_RUNS[STADIUM_GROUP]`).
pub fn stadium_runs() -> impl Iterator<Item = RoleRuns> {
    std::iter::once(FORK_LINE_RUNS).chain(WALL_LINE_RUNS)
}

/// A stadium run's id, `house.stadium.<role>.NNN` (`STADIUM_RUN_ID % (role, n)`).
#[must_use]
pub fn stadium_run_id(role: &str, n: u32) -> String {
    format!("{HOUSE}{ID_SEP}{STADIUM_GROUP}{ID_SEP}{role}{ID_SEP}{n:0NUMBER_DIGITS$}")
}

const fn at(name: &'static str, line: usize, value: PyValue) -> PyDatum {
    PyDatum {
        name,
        file: SHOW_RUNS_PY,
        line,
        item: None,
        value,
    }
}

/// The datum rows of this module's constants with their Python lines.
pub const DATUMS: &[PyDatum] = &[
    at("ID_SEP", 61, PyValue::Str(ID_SEP)),
    at("HOUSE", 62, PyValue::Str(HOUSE)),
    at("NUMBER", 65, PyValue::Str(NUMBER)),
    at("NUMBER_DIGITS", 66, PyValue::Int(NUMBER_DIGITS as i64)),
    at("NUMBER_MIN", 67, PyValue::Int(NUMBER_MIN as i64)),
    at("STADIUM_GROUP", 70, PyValue::Str(STADIUM_GROUP)),
    at(
        "STADIUM_RUN_ID",
        71,
        PyValue::Expr("ID_SEP.join((HOUSE, STADIUM_GROUP, \"%s\", NUMBER))"),
    ),
    at("TOPOLOGY_PATH", 79, PyValue::Str(TOPOLOGY_PATH)),
    at("TOPOLOGY_RING", 80, PyValue::Str(TOPOLOGY_RING)),
    at("DOMAIN_ORIGIN", 84, PyValue::Int(DOMAIN_ORIGIN as i64)),
    at("DOMAIN_DIRECTION", 85, PyValue::Int(DOMAIN_DIRECTION as i64)),
    at("RADIUS_MAX", 86, PyValue::Float(RADIUS_MAX)),
    at("STADIUM_RADIUS", 88, PyValue::Expr("RADIUS_MAX")),
    at("SAMPLE_MIN", 89, PyValue::Int(SAMPLE_MIN as i64)),
    at("FORK_ROLE", 104, PyValue::Str(FORK_ROLE)),
    at("FORK_RUNS", 105, PyValue::Int(FORK_RUNS as i64)),
    at("BASE_GROOVE_ROLE", 111, PyValue::Str(BASE_GROOVE_ROLE)),
    at("BAND_ROLE", 112, PyValue::Str(BAND_ROLE)),
    at("LOUVRE_EDGE_ROLE", 113, PyValue::Str(LOUVRE_EDGE_ROLE)),
    at("RING_LINE_ROLE", 114, PyValue::Str(RING_LINE_ROLE)),
    at("ARCH_LINE_ROLE", 115, PyValue::Str(ARCH_LINE_ROLE)),
    at("INNER_PIER_ROLE", 116, PyValue::Str(INNER_PIER_ROLE)),
    at("RING_BAND_ROLE", 117, PyValue::Str(RING_BAND_ROLE)),
    at("WALL_SECTORS", 118, PyValue::Int(WALL_SECTORS as i64)),
    at("WALL_ARCHES", 119, PyValue::Int(WALL_ARCHES as i64)),
    at("WALL_TOWERS", 120, PyValue::Int(WALL_TOWERS as i64)),
    at(
        "WALL_LINE_RUNS",
        121,
        PyValue::Expr(
            "MappingProxyType({BASE_GROOVE_ROLE: (TOPOLOGY_PATH, WALL_SECTORS), BAND_ROLE: (TOPOLOGY_PATH, \
             WALL_SECTORS), LOUVRE_EDGE_ROLE: (TOPOLOGY_PATH, WALL_SECTORS), RING_LINE_ROLE: (TOPOLOGY_PATH, \
             WALL_SECTORS), ARCH_LINE_ROLE: (TOPOLOGY_PATH, WALL_ARCHES), INNER_PIER_ROLE: (TOPOLOGY_PATH, \
             WALL_SECTORS), RING_BAND_ROLE: (TOPOLOGY_PATH, WALL_TOWERS),})",
        ),
    ),
    at(
        "STADIUM_RUNS",
        131,
        PyValue::Expr(
            "MappingProxyType({STADIUM_GROUP: MappingProxyType({FORK_ROLE: (TOPOLOGY_PATH, FORK_RUNS), \
             **WALL_LINE_RUNS}),})",
        ),
    ),
];

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_stadium_run_id() {
        assert_eq!(stadium_run_id(FORK_ROLE, NUMBER_MIN), "house.stadium.fork_line.001");
        assert_eq!(stadium_runs().map(|r| r.count).sum::<u32>(), 6 + 5 * 6 + 1 + 3);
    }
}
