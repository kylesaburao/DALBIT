//! Ports the study's plan polygons (html lines 80 to 133): `rot2`, `chamferRect` (line 81), `rect`, `edges`, `offset`,
//! `clipX`, `insidePoly` and `fpt`, and `stack` (line 411), the tiers between bands (wave 1, package F1).

use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `chamferRect(w, d, share, rotDeg)`: a w x d rectangle with its corners chamfered by `share`, turned `rot_deg`.
pub fn chamfer_rect(_w: f64, _d: f64, _share: f64, _rot_deg: f64) -> Result<()> {
    Err(FacadeError::Unported(StudyFn::ChamferRect))
}
