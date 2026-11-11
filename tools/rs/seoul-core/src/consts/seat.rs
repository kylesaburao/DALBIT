//! The roof seat's constants (spec 3d; `docs/detail-notes/62/rust-roof.md` section 3.2): the Python's literals as named
//! constants, and the two values it derives from Kit and context_plan, computed at run time in its order with their
//! sources' fingerprints (a reader's code hash covers the constants and the formulas). `tests/datum.rs` holds each
//! constant and formula to its Python text, and [`DATUMS`]' rows are `tests/consts.rs`'.

use cache::{Fingerprint, FingerprintBuilder};
use datum::{Datum, Item, TIER};
use kit::Kit;

use crate::consts::kit_refs::{GLASS_T_PATH, SEAM_W_PATH};
use crate::consts::source::{PyDatum, PyValue};
use crate::error::Result;

/// The roof seat's module.
pub const ROOF_SEAT_PY: &str = "studio/context/seoul_towers_roof_seat.py";

/// The roof shoes' house id role, Meta component and envelope role (`seoul_towers_roof_seat.py:213`).
pub const SHOE_ROLE: &str = "roofseat_shoe";

/// The lit glass slot between the roof's oak edge and the tower's glass (answer 127): `SLOT_W`
/// (`studio/context/seoul_towers_roof_seat.py:180`).
pub const SLOT_W: f64 = 2.0;
/// The shoe's lip round the member's section, each side and above and below: `SHOE_MARGIN`, defined twice with one
/// value (`studio/context/seoul_towers_roof_seat.py:182`, Roof's `landing_margin`;
/// `studio/context/seoul_roof_dims.py:100`, the drum's joint line through `PIER_SHOE_MARGIN`, so the towers'
/// placement depends on it). One constant here.
pub const SHOE_MARGIN: f64 = 1.0;
/// On a kit tower's stone the shoe has no recess (b2's ruling, brief 60): `STONE_SHOE_DEPTH`
/// (`studio/context/seoul_towers_roof_seat.py:185`).
pub const STONE_SHOE_DEPTH: f64 = 0.0;
/// `SET`'s factor (`SET = 2 * SEAM_W / 10`, `studio/context/seoul_towers_values.py:44`: COPLANAR_SET is twice
/// COPLANAR_TOL, which is a tenth of SEAM_W).
pub const SET_TIMES: f64 = 2.0;
/// `SET`'s divisor (the same line).
pub const SET_PER: f64 = 10.0;
/// The domain of the derived values' fingerprints.
pub const SEAT_DOMAIN: &str = "seoul.facts.seat";
/// `SHOE_DEPTH`'s name in its fingerprint.
const SHOE_DEPTH_NAME: &str = "SHOE_DEPTH";
/// `SET`'s.
const SET_NAME: &str = "SET";

/// The datum rows of this module's string constants (its numbers are held by `tests/datum.rs`).
pub const DATUMS: &[PyDatum] = &[PyDatum {
    name: "SHOE_ROLE",
    file: ROOF_SEAT_PY,
    line: 213,
    item: None,
    value: PyValue::Str(SHOE_ROLE),
}];

/// A value computed at run time and the fingerprint of what it read.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Derived {
    /// The value.
    pub value: f64,
    /// The fingerprint of its sources.
    pub fingerprint: Fingerprint,
}

/// The seat's derived values.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct SeatDerived {
    /// `SHOE_DEPTH` (`seoul_towers_roof_seat.py:183`, `RF.DEEP`, `seoul_towers_roof_fill.py:54`): the shoe's depth back
    /// from the bearing face, to the glass's inner face: `TIER.glass_in + Kit.Detail.GLASS_T`.
    pub shoe_depth: Derived,
    /// `SET` (`seoul_towers_values.py:44`): `Kit.Detail.COPLANAR_SET` as the towers compute it, `2 * SEAM_W / 10`.
    pub set: Derived,
}

impl SeatDerived {
    /// From Kit and the datum (`TIER`'s fingerprint is the datum's source item's).
    pub fn new(kit: &Kit, datum: &Datum) -> Result<Self> {
        let tier = datum.source(Item::Tier)?.fingerprint;
        Ok(Self {
            shoe_depth: Derived {
                value: shoe_depth(TIER.glass_in, kit.number(&GLASS_T_PATH)?),
                fingerprint: FingerprintBuilder::new(SEAT_DOMAIN)
                    .str(SHOE_DEPTH_NAME)
                    .fingerprint(&tier)
                    .fingerprint(&kit.fingerprint(&GLASS_T_PATH)?)
                    .finish(),
            },
            set: Derived {
                value: set(kit.number(&SEAM_W_PATH)?),
                fingerprint: FingerprintBuilder::new(SEAT_DOMAIN)
                    .str(SET_NAME)
                    .fingerprint(&kit.fingerprint(&SEAM_W_PATH)?)
                    .finish(),
            },
        })
    }
}

/// `SHOE_DEPTH` = `DEEP` = `GLASS_IN + GLASS_T`.
#[must_use]
pub fn shoe_depth(glass_in: f64, glass_t: f64) -> f64 {
    glass_in + glass_t
}

/// `SET` = `2 * SEAM_W / 10`, in that order.
#[must_use]
pub fn set(seam_w: f64) -> f64 {
    SET_TIMES * seam_w / SET_PER
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn set_follows_the_python() {
        // python3 -I -c 'print(repr(2 * 0.1 / 10))'
        assert_eq!(set(0.1), 0.02);
    }
}
