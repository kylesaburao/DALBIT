//! `studio/context/seoul_site.py`'s values the skeleton needs ([`SITE_PY`]; lines cited there). The S5 fallbacks
//! (`S5_RAMP_FALLBACK`, `S5_OPENINGS_FALLBACK`, `YARD_STAIR_SIZE`) are dead (Below's page gives all four openings) and
//! not ported; the district block's derivation (`district`, `yard`, `service_road`) isn't ported: the block is held
//! from the committed page.

use crate::consts::{PyNumber, py};

/// The file.
pub const SITE_PY: &str = "studio/context/seoul_site.py";

/// `ENTRY_PLAZA_DEPTH` (`seoul_site.py:72`).
pub const ENTRY_PLAZA_DEPTH: f64 = 45.0;
/// `BAMBOO_PRISM` (`seoul_site.py:74`): the context tower whose slot the service road passes east of.
pub const BAMBOO_PRISM: &str = "ESE-mid";
/// `RAMP_OPENING` (`seoul_site.py:75`).
pub const RAMP_OPENING: &str = "TruckRamp";
/// `RAMP_HEAD_KEY` (`seoul_site.py:80`).
pub const RAMP_HEAD_KEY: &str = "head";
/// `HEAD_TOL` (`seoul_site.py:81`).
pub const HEAD_TOL: f64 = 1e-6;
/// `STADIUM_RADIUS` (`seoul_site.py:82`): scene.json's constant, the drum's outer radius in metres.
pub const STADIUM_RADIUS: &str = "stadium_outer_radius";
/// `FOOTING_ROLE` (`seoul_site.py:83`).
pub const FOOTING_ROLE: &str = "portal_footing";
/// `YARD_SIZE` (`seoul_site.py:84`), along plan x and y.
pub const YARD_SIZE: [f64; 2] = [100.0, 90.0];
/// `DISTRICT_KEY` (`seoul_site.py:90`).
pub const DISTRICT_KEY: &str = "District";
/// `YARD_STAIR` (`seoul_site.py:101`).
pub const YARD_STAIR: &str = "Yard service stair";
/// `DOOR_KEY` (`seoul_site.py:104`).
pub const DOOR_KEY: &str = "door";
/// `OPENING_DOORS` (`seoul_site.py:105`): the door face of an opening that gives none (GoodsLiftPlaza's page entry
/// gives none, so its `E` is live).
pub const OPENING_DOORS: [(&str, &str); 2] = [("GoodsLiftPlaza", "E"), (YARD_STAIR, "N")];

/// The numeric values, for the drift test.
pub const NUMBERS: [PyNumber; 2] = [
    py("ENTRY_PLAZA_DEPTH", 72, ENTRY_PLAZA_DEPTH),
    py("HEAD_TOL", 81, HEAD_TOL),
];
