//! The Roof's keep-out classes (`docs/detail-notes/62/rust-roof.md` section 4), one table: each class, the node
//! kinds that reserve it, the named clearance its solid is grown by (a pointer to the value's one home, never a copy)
//! and the consumers that must clear it. A consumer's own setback is a constant of the consumer, applied in its rule.

use keepout::KeepOutClass;

use crate::error::RoofError;
use crate::names::kinds;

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

/// The class names.
pub const FIN: &str = "fin";
/// The slot between the roof's edge and a tower's glass.
pub const SLOT: &str = "slot";
/// Exposed member faces, by `BEAM_GAP`.
pub const BEAM_GAP: &str = "beam-gap";
/// Exposed member faces, by `FIXTURE_CLEAR`.
pub const FIXTURE: &str = "fixture";
/// The members' real solids.
pub const STRUCTURE: &str = "structure";
/// The crown hub.
pub const HUB: &str = "hub";
/// The lattice's nodes.
pub const NODE: &str = "node";
/// The lattice's pieces, caps, fills, mitres and pads.
pub const LATTICE: &str = "lattice";
/// Each skin plate's underside slab.
pub const SKIN_INNER: &str = "skin-inner";
/// Towers' shoes.
pub const SHOE: &str = "shoe";

const TOWERS_VALUES_PY: &str = "studio/context/seoul_towers_values.py";
const ROOF_SEAT_PY: &str = seoul_core::consts::seat::ROOF_SEAT_PY;
const ROOF_DIMS_PY: &str = seoul_core::consts::roof_dims::ROOF_DIMS_PY;
const DECK_BASE_PY: &str = "studio/context/seoul_roof_deck_base.py";
const COPLANAR_SET: &[&str] = &seoul_core::consts::kit_refs::COPLANAR_SET_PATH;
const JOINT_TOL: &[&str] = &seoul_core::consts::kit_refs::JOINT_TOL_PATH;

/// The table, one row per class.
pub const KEEP_OUT: [KeepOutRow; 10] = [
    KeepOutRow {
        class: FIN,
        reserved_by: &[kinds::FIN],
        clearance: "SET",
        source: ClearanceSource::Datum {
            file: TOWERS_VALUES_PY,
            name: "SET",
        },
        must_clear: &[
            kinds::SPINE_CURVE,
            kinds::TOWER_EDGE,
            kinds::SPINE_LIGHTS,
            kinds::RIB,
            kinds::NODES,
            kinds::CROSS,
            kinds::SKIN_LOW,
            kinds::SKIN_HIGH,
            kinds::DECK_RUN,
        ],
    },
    KeepOutRow {
        class: SLOT,
        reserved_by: &[kinds::SLOT],
        clearance: "SLOT_W",
        source: ClearanceSource::Datum {
            file: ROOF_SEAT_PY,
            name: "SLOT_W",
        },
        must_clear: &[kinds::SEAT, kinds::SKIN_DOMAIN, kinds::DECK_COVER, kinds::ENVELOPES],
    },
    KeepOutRow {
        class: BEAM_GAP,
        reserved_by: &[kinds::KEEPOFF],
        clearance: "BEAM_GAP",
        source: ClearanceSource::Datum {
            file: ROOF_DIMS_PY,
            name: "BEAM_GAP",
        },
        must_clear: &[kinds::SEAT, kinds::ARRIVAL],
    },
    KeepOutRow {
        class: FIXTURE,
        reserved_by: &[kinds::KEEPOFF],
        clearance: "FIXTURE_CLEAR",
        source: ClearanceSource::Datum {
            file: ROOF_DIMS_PY,
            name: "FIXTURE_CLEAR",
        },
        must_clear: &[kinds::SPINE_CURVE],
    },
    KeepOutRow {
        class: STRUCTURE,
        reserved_by: &[kinds::SPINE, kinds::MOUTH, kinds::ARRIVAL, kinds::TOWER_EDGE],
        clearance: "MEMBER_DEPTH",
        source: ClearanceSource::Datum {
            file: DECK_BASE_PY,
            name: "MEMBER_DEPTH",
        },
        must_clear: &[
            kinds::RIB,
            kinds::NODES,
            kinds::CROSS,
            kinds::SKIN_LOW,
            kinds::SKIN_HIGH,
            kinds::DECK_RUN,
            kinds::CURB,
        ],
    },
    KeepOutRow {
        class: HUB,
        reserved_by: &[kinds::SPINE_CROWN],
        clearance: "HUB_CLEAR",
        source: ClearanceSource::Datum {
            file: ROOF_DIMS_PY,
            name: "HUB_CLEAR",
        },
        must_clear: &[kinds::RIB, kinds::DECK_COVER, kinds::SKIN_DOMAIN],
    },
    KeepOutRow {
        class: NODE,
        reserved_by: &[kinds::NODES],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[kinds::RIB, kinds::CROSS],
    },
    KeepOutRow {
        class: LATTICE,
        reserved_by: &[kinds::RIB, kinds::CROSS],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[kinds::RIB, kinds::DECK_RUN, kinds::SKIN_LOW, kinds::SKIN_HIGH],
    },
    KeepOutRow {
        class: SKIN_INNER,
        reserved_by: &[kinds::SKIN_LOW, kinds::SKIN_HIGH, kinds::SKIN_CAP, kinds::SKIN_CROWN],
        clearance: "COPLANAR_SET",
        source: ClearanceSource::Kit(COPLANAR_SET),
        must_clear: &[kinds::DECK_RUN],
    },
    KeepOutRow {
        class: SHOE,
        reserved_by: &[],
        clearance: "JOINT_TOL",
        source: ClearanceSource::Kit(JOINT_TOL),
        must_clear: &[kinds::ENVELOPES],
    },
];

/// The row of class `name`.
#[must_use]
pub fn row(name: &str) -> Option<&'static KeepOutRow> {
    KEEP_OUT.iter().find(|r| r.class == name)
}

/// The class `name` as a keep-out class; an error when the table has no such class.
pub fn class(name: &str) -> Result<KeepOutClass, RoofError> {
    let r = row(name).ok_or_else(|| RoofError::Name(format!("no keep-out class {name:?}")))?;
    Ok(KeepOutClass::new(r.class)?)
}
