//! Ports the towers' sites and the stadium's envelope (html lines 134 to 241): `clipHP` (line 134), the half-plane clip;
//! `roofIn`, `roofS`, `envTop` and `envHits` (lines 174 to 195), the envelope over a plan point from the study's
//! `STADIUM` data (line 155); `siteEnv` (line 196), a tower's site from `SITES` (line 150), mapping the study frame to
//! the plan and back; and `stadiumBay` (line 207), where a tower's collar meets the stadium (wave 1, package F2). Both
//! data blocks are cut into `data/site.json` as `{"sites": SITES, "stadium": STADIUM}`; a malformed file is
//! [`FacadeError::Data`].

use crate::names::{StudyFn, StudyTower};
use crate::{FacadeError, Result};

/// `siteEnv(key)`: `tower`'s site and the stadium's envelope in its frame.
pub fn site_env(_tower: StudyTower) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::SiteEnv))
}
