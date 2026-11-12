//! `studio/context/seoul_landscape.py`'s values the skeleton needs ([`LANDSCAPE_PY`]). `LINK_STEPS` isn't ported: the
//! boulevard link's line is placed by its rule, not found by passes (design section 5). `JOINT_TOL` is Kit's
//! (`seoul_core::consts::kit_refs::JOINT_TOL_PATH`).

/// The file.
pub const LANDSCAPE_PY: &str = "studio/context/seoul_landscape.py";

/// `YARD_LINK` (`seoul_landscape.py:91`): the path from the yard to the east tower's walk.
pub const YARD_LINK: &str = "yard_needle";
