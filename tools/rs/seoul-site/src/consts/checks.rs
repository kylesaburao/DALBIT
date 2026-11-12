//! The checks' values (package S8b): `studio/context/seoul_landscape_checks.py`'s ([`CHECKS_PY`]), the literals inside
//! its functions and `seoul_site.py`'s check functions, each under a name with its `file:line`, and the part budget of
//! `seoul_landscape_base.py` the part count reads. The drift test (`tests/consts.rs`) holds each module-level value to
//! its Python statement ([`NUMBERS`]) and each literal to the text of its cited line ([`LITERALS`]).

use crate::consts::base::BASE_PY;
use crate::consts::district::DISTRICT_PY;
use crate::consts::site::SITE_PY;
use crate::consts::{PyNumber, py};

/// The file.
pub const CHECKS_PY: &str = "studio/context/seoul_landscape_checks.py";

/// The grow `check_owners` tests a part against an owner's outline with (`overlap(poly, op, -1e-3)`,
/// `seoul_landscape_checks.py:57`), and the slack inside the drum's radius a part's corner may reach (`:59`).
pub const OWNER_GROW: f64 = -1e-3;
/// `check_bounds`' margin past the grounds' edges a part's corner may lie (`e = 1e-3`, `seoul_landscape_checks.py:85`).
pub const BOUNDS_EPS: f64 = 1e-3;
/// The cell of the checks' grid of tops (`Index(..., 16)`, `seoul_landscape_checks.py:98`).
pub const INDEX_CELL: f64 = 16.0;
/// How far past the drum's face an exit's paving is first sampled (`frange(s.drum + 1, ...)`,
/// `seoul_landscape_checks.py:103`).
pub const ROUTE_START: f64 = 1.0;
/// The step an exit's paving is sampled at (`frange(..., reach, 2)`, `seoul_landscape_checks.py:103`).
pub const ROUTE_STEP: f64 = 2.0;
/// The sample grid's step for the plaza, the plate's cuts and a door's approach, studs (`frange(..., 1.0)`,
/// `seoul_landscape_checks.py:150`, `:185`, `:258`); the plaza's and the cuts' first sample is half a step in.
pub const COVER_STEP: f64 = 1.0;
/// The plate cuts' closing tolerance in joints (`tol = JOINT * 1.5`, `seoul_landscape_checks.py:181`).
pub const CUT_TOL_JOINTS: f64 = 1.5;
/// How far past an exit's threshold its walk target stands (`s.drum + D["threshold"] + 2`,
/// `seoul_landscape_checks.py:236`).
pub const TARGET_PAST: f64 = 2.0;
/// The district checks' equality tolerance (`abs(...) < 1e-6`, `seoul_site.py:410` and `:413`).
pub const DISTRICT_EPS: f64 = 1e-6;
/// `overlaps`' least overlap each way (`district_plan.overlaps`' `eps` default, `district_plan.py:577`).
pub const OVERLAPS_EPS: f64 = 1e-6;
/// The decimal places DistrictPlan writes its rects to (`r1`'s `round(v, 2)`, `district_plan.py:6865`): a rect's edge on
/// the page stands at most half a step off the Python's.
pub const DISTRICT_DIGITS: i32 = 2;
/// The parts a placed piece adds, by piece kind (`PIECE_PARTS`, `seoul_landscape_base.py:110`), in
/// `names::rows::PIECE_KINDS` order.
pub const PIECE_PARTS: [usize; 7] = [60, 5, 11, 15, 3, 4, 12];
/// The site's aimed share of the place's parts, low and high (`SITE_SHARE`, `seoul_landscape_base.py:112`).
pub const SITE_SHARE: [usize; 2] = [12_000, 25_000];
/// The plaza, boulevard and landscaping budget's top (`BUDGET_TOP`, `seoul_landscape_base.py:113`).
pub const BUDGET_TOP: usize = 35_000;

/// The module-level numbers, for the drift test.
#[allow(clippy::cast_precision_loss)]
pub const NUMBERS: [PyNumber; 1] = [py("BUDGET_TOP", 113, BUDGET_TOP as f64)];

/// A literal the drift test finds on its cited line: the file, the line and the text the line holds.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub struct Literal {
    /// The file.
    pub file: &'static str,
    /// The line (1-based).
    pub line: usize,
    /// The text.
    pub text: &'static str,
}

const fn lit(file: &'static str, line: usize, text: &'static str) -> Literal {
    Literal { file, line, text }
}

/// Each literal above at its line.
pub const LITERALS: [Literal; 16] = [
    lit(DISTRICT_PY, 6865, "round(v, 2)"),
    lit(CHECKS_PY, 57, "overlap(poly, op, -1e-3)"),
    lit(CHECKS_PY, 59, "s.drum - 1e-3"),
    lit(CHECKS_PY, 85, "e = 1e-3"),
    lit(CHECKS_PY, 98, ", 16)"),
    lit(CHECKS_PY, 103, "frange(s.drum + 1, reach, 2)"),
    lit(CHECKS_PY, 150, "frange(s.cx - R + 0.5, s.cx + R, 1.0)"),
    lit(CHECKS_PY, 181, "tol = JOINT * 1.5"),
    lit(CHECKS_PY, 185, "frange(c[0] + 0.5, c[2] - 0.5, 1.0)"),
    lit(CHECKS_PY, 236, "s.drum + D[\"threshold\"] + 2"),
    lit(CHECKS_PY, 258, "frange(x - w / 2, x + w / 2, 1.0)"),
    lit(SITE_PY, 410, "< 1e-6"),
    lit(SITE_PY, 413, "< 1e-6"),
    lit(DISTRICT_PY, 577, "eps=1e-6"),
    lit(
        BASE_PY,
        110,
        "PIECE_PARTS = {TREE: 60, GRATE: 5, LAMP: 11, BENCH: 15, BOLLARD: 3, BIN: 4, PLANTER: 12}",
    ),
    lit(BASE_PY, 112, "SITE_SHARE = (12000, 25000)"),
];
