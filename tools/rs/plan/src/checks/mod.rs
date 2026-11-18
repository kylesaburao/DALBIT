//! The checks and reports `render_plan.py OUT.svg` prints after it writes the sheet, in `__main__`'s order.
//!
//! [`run`] prints them all: the clearance report (with the restroom pairs and the lobby vitrine), the extras, the
//! corona, UMBRA's spine, the HWA overhead pieces, the column wraps, the door plates and the walkability lines.
//! Where the Python raises, a report panics with the Python's error. The Python always exits 0, so a violation is a
//! printed line, never a status.
//!
//! [`run_with`] is [`run`] over [`Inputs`]: the module globals the Python's reports read that are not registry rows
//! (Kit's values, `CLUB_ARRAYS`, the overhead lists, `ROOM_COAT_RACKS`), which `tests/mutations.rs` edits where a mutated
//! Python rebinds them.

use std::io::{self, Write};

use crate::consts::{CLUB_ARRAYS, ROOM_COAT_RACKS};
use crate::num::Num;
use crate::registry::Registry;

pub mod clearance;
pub mod extras;
pub mod gap;
pub mod kit;
pub mod overhead;
pub mod walk;
pub mod wraps;

/// The report inputs that are module globals in the Python rather than registry rows: Kit's values and the lists a
/// mutated plan rebinds (`CLUB_ARRAYS`, the overhead lists, `ROOM_COAT_RACKS`). [`Inputs::of_consts`] is the plan as
/// it is; the mutation tests (`tests/mutations.rs`) edit a copy.
#[derive(Clone, Debug)]
pub struct Inputs {
    /// What the checks read of Kit.
    pub kit: kit::Kit,
    /// `CLUB_ARRAYS`: the line-array points the corona report measures.
    pub club_arrays: Vec<[Num; 2]>,
    /// The overhead report's lists.
    pub overhead: overhead::Overhead,
    /// `ROOM_COAT_RACKS`: the door plates' coat racks.
    pub coat_racks: Vec<[Num; 4]>,
}

impl Inputs {
    /// The constants' values and the given Kit.
    #[must_use]
    pub fn of_consts(kit: kit::Kit) -> Inputs {
        Inputs {
            kit,
            club_arrays: CLUB_ARRAYS.to_vec(),
            overhead: overhead::Overhead::of_consts(),
            coat_racks: ROOM_COAT_RACKS.clone(),
        }
    }
}

/// Every report after the sheet's size line, as `__main__` prints them.
///
/// # Errors
/// When `out` fails.
pub fn run(reg: &Registry, kit: &kit::Kit, out: &mut impl Write) -> io::Result<()> {
    run_with(reg, &Inputs::of_consts(*kit), out)
}

/// [`run`] over the given inputs.
///
/// # Errors
/// When `out` fails.
pub fn run_with(reg: &Registry, inputs: &Inputs, out: &mut impl Write) -> io::Result<()> {
    clearance::clearance_report(reg, &inputs.kit, out)?;
    extras::extras_report(reg, out)?;
    overhead::corona_report_with(&inputs.club_arrays, out)?;
    overhead::umbra_spine_report(reg, out)?;
    overhead::overhead_report_with(&inputs.overhead, out)?;
    wraps::wraps_report(reg, out)?;
    wraps::door_plates_report_with(reg, &inputs.coat_racks, out)?;
    walk::walk_report(reg, out)?;
    Ok(())
}
