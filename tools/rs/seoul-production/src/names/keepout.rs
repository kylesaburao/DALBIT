//! Production's own keep-out classes (`docs/detail-notes/62/rust-production-stadium.md` section 4), one table in the
//! shared row shape ([`seoul_core::keepouts::KeepOutRow`]): each class, the kinds that reserve it, the named clearance
//! its solid is grown by (a pointer to the value's one home, never a copy) and the kinds that must clear it. The
//! classes other sections read (`stadium-rig-clearance`, `stadium-rig-ring`) are seoul-core's
//! ([`seoul_core::keepouts::KEEP_OUT`]).

use keepout::KeepOutClass;
use seoul_core::keepouts::{CONTACT, ClearanceSource, KeepOutRow};

use crate::error::ProductionError;
use crate::names::kinds;

/// A compound's floor items: cabinets with `CAB_BASE`'s reveal, column base plates, the tray foot, fence feet.
pub const COMPOUND_FLOOR: &str = "compound-floor";
/// A ring-hung fixture's part boxes.
pub const RING_MOUNT: &str = "ring-mount";
/// A PA hang's carrier box.
pub const PA_CARRIER: &str = "pa-carrier";

/// The rig's part rows' module.
const RIG_PY: &str = "studio/context/seoul_production_rig.py";
/// The LED strips' module.
const STRIPS_PY: &str = "studio/context/seoul_production_strips.py";

/// The table, one row per class.
pub const KEEP_OUT: [KeepOutRow; 3] = [
    KeepOutRow {
        class: COMPOUND_FLOOR,
        reserved_by: &[kinds::COMPOUND_FLOOR],
        clearance: CONTACT,
        source: ClearanceSource::Contact,
        must_clear: &[kinds::RISER, kinds::COMPOUND],
    },
    KeepOutRow {
        class: RING_MOUNT,
        reserved_by: &[kinds::FIXTURE],
        // `LIT_CLEAR`, `seoul_production_rig.py:193`.
        clearance: "LIT_CLEAR",
        source: ClearanceSource::Datum {
            file: RIG_PY,
            name: "LIT_CLEAR",
        },
        must_clear: &[kinds::RING_LINES],
    },
    KeepOutRow {
        class: PA_CARRIER,
        reserved_by: &[kinds::PA],
        // `STRIP_BREAK_CLEAR`, `seoul_production_strips.py:59`.
        clearance: "STRIP_BREAK_CLEAR",
        source: ClearanceSource::Datum {
            file: STRIPS_PY,
            name: "STRIP_BREAK_CLEAR",
        },
        must_clear: &[kinds::STRIPS],
    },
];

/// The row of class `name`.
#[must_use]
pub fn row(name: &str) -> Option<&'static KeepOutRow> {
    KEEP_OUT.iter().find(|r| r.class == name)
}

/// The class `name` (this table's or seoul-core's) as a keep-out class; an error when neither table has it.
pub fn class(name: &str) -> Result<KeepOutClass, ProductionError> {
    let r = row(name)
        .or_else(|| seoul_core::keepouts::row(name))
        .ok_or_else(|| ProductionError::Name(format!("no keep-out class {name:?}")))?;
    Ok(KeepOutClass::new(r.class)?)
}
