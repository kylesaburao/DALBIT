//! `studio/context/seoul_landscape.py`'s values the skeleton needs ([`LANDSCAPE_PY`]). `LINK_STEPS` isn't ported: the
//! boulevard link's line is placed by its rule, not found by passes (design section 5). `JOINT_TOL` is Kit's
//! (`seoul_core::consts::kit_refs::JOINT_TOL_PATH`).

/// The file.
pub const LANDSCAPE_PY: &str = "studio/context/seoul_landscape.py";

/// `YARD_LINK` (`seoul_landscape.py:91`): the path from the yard to the east tower's walk.
pub const YARD_LINK: &str = "yard_needle";

/// The fewest pieces a ring holds (`ring_pieces`' `max(4, ...)`, `seoul_landscape.py:98`).
pub const RING_MIN_PIECES: usize = 4;
/// The joint bed's rings stop this short of the plaza's edge (`plaza_bed`'s `D["plaza_r"] - 1e-6`,
/// `seoul_landscape.py:173`): a ring ending on the edge is the last.
pub const BED_EDGE_EPS: f64 = 1e-6;
/// A lawn run shorter than this is done (`lawn`'s `while b - a > 1e-6`, `seoul_landscape.py:1050`).
pub const LAWN_RUN_EPS: f64 = 1e-6;
