//! The checks and reports `render_plan.py OUT.svg` prints after it writes the sheet, in `__main__`'s order.
//!
//! [`run`] prints them all: the clearance report (with the restroom pairs and the lobby vitrine), the extras, the
//! corona, UMBRA's spine, the HWA overhead pieces, the column wraps, the door plates and the walkability lines.
//! Where the Python raises, a report panics with the Python's error. The Python always exits 0, so a violation is a
//! printed line, never a status.

use std::io::{self, Write};

use crate::registry::Registry;

pub mod clearance;
pub mod extras;
pub mod gap;
pub mod kit;
pub mod overhead;
pub mod walk;
pub mod wraps;

/// Every report after the sheet's size line, as `__main__` prints them.
///
/// # Errors
/// When `out` fails.
pub fn run(reg: &Registry, kit: &kit::Kit, out: &mut impl Write) -> io::Result<()> {
    clearance::clearance_report(reg, kit, out)?;
    extras::extras_report(reg, out)?;
    overhead::corona_report(out)?;
    overhead::umbra_spine_report(reg, out)?;
    overhead::overhead_report(out)?;
    wraps::wraps_report(reg, out)?;
    wraps::door_plates_report(reg, out)?;
    walk::walk_report(reg, out)?;
    Ok(())
}
