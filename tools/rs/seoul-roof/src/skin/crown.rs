//! Where the spine caps start and the crown cap's radius (`seoul_roof_skin._Crown`, `_crown`): the caps start clear
//! of each other at the root and the crown covers their square ends; no raised tile goes under a cap or the crown.

use geom::Vec2;
use geom::pymath::dist;
use poly::locate::point_segment_distance;
use seoul_core::facts::shell::ShellData;
use seoul_roofshell::ShellEval;
use seoul_roofshell::turn::{ccw_from, wrap};

use crate::error::RoofError;
use crate::skin::consts::{CAP_W, SkinRules};

/// The caps' start, the crown's radius and each spine's plan line (root to foot).
#[derive(Clone, Debug, PartialEq)]
pub struct Crown {
    /// The spine caps start this far from the root.
    pub start: f64,
    /// The crown cap's radius.
    pub hub_r: f64,
    /// Each spine's line from the root to its foot.
    pub spines: Vec<(Vec2, Vec2)>,
}

impl Crown {
    /// `clear(p, reach)`: whether a raised tile at p, `reach` round, stays off the caps and the crown.
    #[must_use]
    pub fn clear(&self, p: Vec2, reach: f64) -> bool {
        if let Some(&(root, _)) = self.spines.first()
            && dist(p, root) < self.hub_r + reach
        {
            return false;
        }
        self.spines
            .iter()
            .all(|&(a, b)| point_segment_distance(p, a, b) >= CAP_W / 2.0 + reach)
    }
}

/// `_crown(shell)`: where the caps start (clear of each other at the root) and the crown's radius.
pub fn crown(shell: &ShellData, rules: &SkinRules) -> Result<Crown, RoofError> {
    let n = shell.seats.len();
    let mut bearings: Vec<f64> = shell.seats.iter().map(|s| wrap(s.truss.angle)).collect();
    bearings.sort_by(f64::total_cmp);
    let least = (0..n)
        .map(|m| ccw_from(bearings[m], bearings[(m + 1) % n]))
        .fold(f64::INFINITY, f64::min);
    let start = CAP_W / 2.0 / (least / 2.0).tan() + rules.coplanar_set;
    let mut spines = Vec::with_capacity(n);
    for i in 0..n {
        spines.push((shell.root, shell.spine_foot(i)?));
    }
    Ok(Crown {
        start,
        hub_r: start.hypot(CAP_W / 2.0) + rules.coplanar_set,
        spines,
    })
}
