//! The plan's checks (render_plan.py's reports): they read the [`Registry`] the floors' drawing filled and write their
//! lines. The body is stage 3's; `plan render` calls [`run`] after it writes the SVG.

use std::io::{self, Write};

use crate::registry::Registry;

/// Writes every check's lines for the registries `registry` holds, in the order the Python prints them.
///
/// # Errors
/// When writing to `out` fails.
pub fn run(registry: &Registry, out: &mut impl Write) -> io::Result<()> {
    let _ = (registry, out);
    Ok(())
}
