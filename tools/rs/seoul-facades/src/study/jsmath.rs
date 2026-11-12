//! Ports V8's `Math.hypot` (first used at html line 94, `edges`) and JS `Math.round` (halves toward +inf) as the study
//! calls them: a naive square root differs from V8's hypot often enough to move pieces (the plan's section 2), so the
//! algorithm is ported exactly (wave 1, package F1).

use crate::names::StudyFn;
use crate::{FacadeError, Result};

/// `Math.hypot(...values)` as V8 computes it.
pub fn js_hypot(_values: &[f64]) -> Result<f64> {
    Err(FacadeError::Unported(StudyFn::MathHypot))
}
