//! The datum constants (`docs/detail-notes/62/rust-roof.md` section 3.2): the Python module values the Seoul sections
//! read, each a Rust constant under its Python name citing its file and line, one module per Python file. Constants
//! are code: a node reading one keys on the crate's code hash, and the tool never reads a `.py` file. A drift test
//! holds each to the Python text: a [`PyDatum`] row (`tests/consts.rs`), or an assertion in `tests/datum.rs` or the
//! reading crate's drift test. Kit values are read through the kit crate at run time ([`kit_refs`]), never copied.
//!
//! - [`roof_dims`]: `seoul_roof_dims.py`, its deck line functions in [`roof_line`]; [`seat`]: the roof seat's
//!   (`seoul_towers_roof_seat.py`, `SET`);
//! - [`stadium`]: `seoul_stadium_dims.py`; [`drum`]: `seoul_stadium_drum.py` and `seoul_towers_drum_line.py`;
//!   [`wall`]: `seoul_stadium_wall_dims.py`; [`wall_lines`]: `seoul_stadium_wall_lines.py`'s line contract;
//!   [`forks`]: `seoul_stadium_wall_forks.py`;
//! - [`needle`]: NEEDLE's shaft (`seoul_tower_needle_spec.py`);
//! - [`towers`], [`production`], [`plan`]: the towers', production's and plan core's values the Roof reads;
//! - [`show_runs`]: the venue's run contract (`seoul_show_runs.py`): run ids, domain fields, the stadium's roles;
//! - [`edges`]: the roof edges' values the forks share (`seoul_roof_edges.py`);
//! - [`skin`]: the roof skin's shared values (`seoul_roof_skin.py`);
//! - [`kit_refs`]: Kit's paths.

pub mod drum;
pub mod edges;
pub mod forks;
pub mod kit_refs;
pub mod needle;
pub mod plan;
pub mod production;
pub mod roof_dims;
pub mod roof_line;
pub mod seat;
pub mod show_runs;
pub mod skin;
pub mod source;
pub mod stadium;
pub mod towers;
pub mod wall;
pub mod wall_lines;

pub use roof_dims::RoofDims;
pub use source::{PyDatum, PyValue};

/// Every datum row of this module, in file order.
pub fn datums() -> impl Iterator<Item = &'static PyDatum> {
    RoofDims::DATUMS
        .iter()
        .chain(roof_line::DATUMS)
        .chain(stadium::DATUMS)
        .chain(wall::DATUMS)
        .chain(forks::DATUMS)
        .chain(seat::DATUMS)
        .chain(towers::DATUMS)
        .chain(production::DATUMS)
        .chain(kit_refs::DATUMS)
        .chain(plan::DATUMS)
        .chain(show_runs::DATUMS)
        .chain(skin::DATUMS)
        .chain(drum::DATUMS)
        .chain(wall_lines::DATUMS)
        .chain(edges::DATUMS)
}
