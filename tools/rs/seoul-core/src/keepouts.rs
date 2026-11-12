//! The keep-out table's row shape every Seoul section's `names` uses (`docs/detail-notes/62/rust-roof.md` section 4,
//! `docs/detail-notes/62/rust-production-stadium.md` section 4): each class, the node kinds that reserve it, the
//! named clearance its solid is grown by (a pointer to the value's one home, never a copy) and the consumers that must
//! clear it. A consumer's own setback is a constant of the consumer, applied in its rule.
//!
//! The classes more than one section reads live here ([`KEEP_OUT`], and the Roof's [`STRUCTURE`] and [`SHOE`], whose
//! rows the Roof's table holds); every other class is its section's, in its `names`.

/// Where a clearance's value lives.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum ClearanceSource {
    /// A datum constant (`seoul_core::consts`, or the owning section's constants), by the Python file and name it
    /// ports.
    Datum {
        /// The file.
        file: &'static str,
        /// The name.
        name: &'static str,
    },
    /// A Kit value by path.
    Kit(&'static [&'static str]),
    /// No clearance: contact counts within Kit.Detail's `JOINT_TOL`.
    Contact,
}

/// The clearance name of a [`ClearanceSource::Contact`] keep-out.
pub const CONTACT: &str = "CONTACT";

/// One keep-out class.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct KeepOutRow {
    /// The class name (a `keepout::KeepOutClass`).
    pub class: &'static str,
    /// The node kinds that reserve it.
    pub reserved_by: &'static [&'static str],
    /// The clearance's constant name, as the keep-out carries it.
    pub clearance: &'static str,
    /// Where its value lives.
    pub source: ClearanceSource,
    /// The consumers (node kinds) that must clear it.
    pub must_clear: &'static [&'static str],
}

// The cross-section classes (`docs/detail-notes/62/rust-production-stadium.md` section 4, the "(core)" rows): read
// by more than one section, so their names live here and each section's `names` uses them.

/// The drum wall: convex prisms on the drum line, from the street to the roof's top skin.
pub const DRUM_WALL: &str = "stadium-drum-wall";
/// The rig's envelopes and fixture part boxes, by `FIXTURE_CLEAR`.
pub const RIG_CLEARANCE: &str = "stadium-rig-clearance";
/// The rig rings' band pieces, by `RING_CLEAR` (Q1: a class of its own).
pub const RIG_RING: &str = "stadium-rig-ring";
/// A tower's joint block and its opening quad prism.
pub const JOINT_BLOCK: &str = "joint-block";
/// A tower's collar band strips.
pub const RING_BAND: &str = "ring-band";
/// The wall forks' foot, shoe, branches, node, tie and glass, as built.
pub const FORK: &str = "fork";
/// A mouth's light line, line fills and housings (additive: the same solids stay [`STRUCTURE`] for the Roof).
pub const MOUTH_TRIM: &str = "mouth-trim";
/// Each Soffit-lit strip's bottom face, swept down by `FRONT_DEPTH`.
pub const LINE_FRONT: &str = "line-front";
/// The Towers' SKY GATE tip bearer and knee brace, on uncut stone (S6; b6's).
pub const BEARER: &str = "bearer";
/// The Roof members' real solids (the Roof's table holds its row).
pub const STRUCTURE: &str = "structure";
/// The Towers' shoes (the Roof's table holds its row).
pub const SHOE: &str = "shoe";

const ROOF_DIMS_PY: &str = crate::consts::roof_dims::ROOF_DIMS_PY;
const FORKS_PY: &str = crate::consts::forks::FORKS_PY;
const COPLANAR_SET: &[&str] = &crate::consts::kit_refs::COPLANAR_SET_PATH;
const JOINT_TOL: &[&str] = &crate::consts::kit_refs::JOINT_TOL_PATH;

/// The cross-section classes' table, one row per class. `reserved_by` and `must_clear` name node id patterns
/// (`seoul.<section>.<kind>.<key>`, section 5) as the design writes them: each section's `names` owns its own kinds.
pub const KEEP_OUT: [KeepOutRow; 9] = [
    KeepOutRow {
        class: DRUM_WALL,
        reserved_by: &["stadium.drum_wall.main"],
        clearance: "COPLANAR_SET",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &["towers.* (but the roof-seat classes)"],
    },
    KeepOutRow {
        class: RIG_CLEARANCE,
        reserved_by: &[
            "production.rig_envelope.<id>",
            "production.fixture.<key>",
            "production.sensor.<id>",
        ],
        clearance: "FIXTURE_CLEAR",
        source: ClearanceSource::Datum {
            file: ROOF_DIMS_PY,
            name: "FIXTURE_CLEAR",
        },
        must_clear: &["towers.* (a housed column over its housed height exempt)"],
    },
    KeepOutRow {
        class: RIG_RING,
        reserved_by: &["production.ring.<id>"],
        clearance: "RING_CLEAR",
        source: ClearanceSource::Datum {
            file: ROOF_DIMS_PY,
            name: "RING_CLEAR",
        },
        must_clear: &["towers.*"],
    },
    KeepOutRow {
        class: JOINT_BLOCK,
        reserved_by: &["stadium.joint.<T>"],
        clearance: "COPLANAR_SET",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &["stadium.*", "towers.collar (subtracts the quad)"],
    },
    KeepOutRow {
        class: RING_BAND,
        reserved_by: &["stadium.joint_band.<T>"],
        clearance: "COPLANAR_SET",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &["towers stone (Q11)"],
    },
    KeepOutRow {
        class: FORK,
        reserved_by: &[
            "stadium.fork_foot.<n>",
            "stadium.fork_shoe.<k>",
            "stadium.fork_branches.<AB>",
            "stadium.fork_node.<k>",
            "stadium.fork_tie.<AB>",
            "stadium.fork_glass.<AB>.<cell>",
        ],
        clearance: "JOINT_TOL",
        source: ClearanceSource::Kit(JOINT_TOL),
        must_clear: &["towers.* (stadium.forks_vs_towers)", "stadium.fork_glass.<AB>.<cell>"],
    },
    KeepOutRow {
        class: MOUTH_TRIM,
        reserved_by: &["roof.mouth.<AB>"],
        clearance: "LINE_REVEAL",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &[
            "stadium.fork_shoe.<k>",
            "stadium.fork_node.<k> (top knuckles)",
            "stadium.fork_glass.<AB>.<cell>",
        ],
    },
    KeepOutRow {
        class: LINE_FRONT,
        reserved_by: &["roof.mouth.<AB>"],
        clearance: "FRONT_DEPTH",
        source: ClearanceSource::Datum {
            file: FORKS_PY,
            name: "FRONT_DEPTH",
        },
        must_clear: &[
            "stadium.fork_branches.<AB> (top rows)",
            "stadium.fork_glass.<AB>.<cell>",
        ],
    },
    KeepOutRow {
        class: BEARER,
        reserved_by: &["towers bearer and knee brace (b6's)"],
        clearance: "COPLANAR_SET",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &[
            "stadium.fork_branches.<AB> (give gaps)",
            "stadium.fork_glass.<AB>.<cell>",
        ],
    },
];

/// The cross-section row of class `name`.
#[must_use]
pub fn row(name: &str) -> Option<&'static KeepOutRow> {
    KEEP_OUT.iter().find(|r| r.class == name)
}
