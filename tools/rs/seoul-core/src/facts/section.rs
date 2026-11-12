//! [`MemberSection`]: a member's cross-section, the `section` field of the springs, spine curves and the return
//! (`seoul_roof.K_SECTION`, a `(w, h)` pair).

use serde::{Deserialize, Serialize};

/// A member's cross-section: its width across and its depth (studs).
#[derive(Clone, Copy, Debug, PartialEq, Serialize, Deserialize)]
pub struct MemberSection {
    /// Across the member, studs.
    pub w: f64,
    /// Deep (down from S for a hanging member), studs.
    pub h: f64,
}
