//! The Towers checks (the plan's section 9): one function per check id ([`crate::names::check`]), each an assertion
//! over the lowered rows (given as `(element, rows)` pairs, [`Rows`]) that should never fire, local through an index
//! (`docs/ops/rules.md` "Construction architecture" points 1 and 3). Each returns `checks::Outcome`s; the run adds them
//! to a `checks::Report` over the tier table [`TIER_TABLE`], which gives each check its tier ([`report`]).
//!
//! - [`envelope`]: `towers.clear-stadium-envelope`; [`study_map`]: `towers.study-map`; [`junction`]:
//!   `towers.junction-roofed`; [`lift_paths`]: `towers.lift-paths`; [`coplanar`]: `towers.coplanar`; [`walks`] and
//!   [`guards`]: `towers.walks` and `towers.guards`, the Sky Garden's own checks ported ([`grid`]);
//! - [`values`]: the Kit and Plan values they read.

pub mod coplanar;
pub mod envelope;
pub mod grid;
pub mod guards;
pub mod joint;
pub mod junction;
pub mod lift_paths;
pub mod study_map;
pub mod values;
pub mod walks;

use std::fmt::Write as _;

use ::checks::{CheckId, Outcome, Report, TierTable};
use geom::frame::{Frame, RowAngles};
use geom::{Solid, Vec3};
use seoul_core::facts::tower_key::TowerKey;

use crate::keep::peers::shaped;
use crate::keep::{KeepError, Result};
use crate::lower::PartRow;
use crate::names::ElementId;

pub use values::Values;

/// The tier table the Towers checks' rows live in (b4's), from the repo root.
pub const TIER_TABLE: &str = "tools/rs/checks/tables/seoul.tiers";
/// The offenders a message names at most (b3's `LIST_MAX`, `seoul_towers_stadium_checks.py`).
pub const LIST_MAX: usize = 8;

/// The rows a check reads: each element with its parts.
pub type Rows<'a> = [(ElementId, &'a [PartRow])];

/// A lowered part's solid (`crate::keep::peers::solid_of`'s rule, from the row's centre, angles and size).
pub fn row_solid(r: &PartRow) -> Result<Solid> {
    let [yaw, pitch, roll] = r.angles;
    let frame = Frame::from_row(r.centre, RowAngles { yaw, pitch, roll });
    shaped(r.shape, frame, [r.size.x, r.size.y, r.size.z])
}

/// The check id `id` (one of [`crate::names::check`]).
pub fn check_id(id: &str) -> Result<CheckId> {
    Ok(CheckId::new(id)?)
}

/// An element's id as a check line's element.
pub fn element(e: &ElementId) -> Result<::checks::ElementId> {
    Ok(::checks::ElementId::new(&e.to_string())?)
}

/// A tower's own id as a check line's element: its container, `towers.<tower>`.
pub fn tower_element(t: TowerKey) -> Result<::checks::ElementId> {
    element(&ElementId::container(t))
}

/// A part's name in a message: its piece's builder, html line and call.
#[must_use]
pub fn row_name(r: &PartRow) -> String {
    format!("{} {}.{}", r.tag.builder, r.tag.site, r.tag.call)
}

/// Up to [`LIST_MAX`] of `found` (a name and a value), the largest value first, as `name value, ...`.
#[must_use]
pub fn worst(found: &[(String, f64)]) -> String {
    let mut sorted: Vec<&(String, f64)> = found.iter().collect();
    sorted.sort_by(|a, b| b.1.total_cmp(&a.1).then_with(|| a.0.cmp(&b.0)));
    let mut out = String::new();
    for (k, (name, v)) in sorted.into_iter().take(LIST_MAX).enumerate() {
        let sep = if k == 0 { "" } else { ", " };
        let _ = write!(out, "{sep}{name} {v:.3}");
    }
    out
}

/// A plan point as a message names it.
#[must_use]
pub fn point_name(p: Vec3) -> String {
    format!("({:.1}, {:.1}, {:.1})", p.x, p.y, p.z)
}

/// The outcomes in a report over `table` (each check's tier from it).
pub fn report(table: &TierTable, outcomes: Vec<Outcome>) -> Result<Report<'_>> {
    let mut r = Report::new(table);
    for o in outcomes {
        r.add(o).map_err(KeepError::Check)?;
    }
    Ok(r)
}
