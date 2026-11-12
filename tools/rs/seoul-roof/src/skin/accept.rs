//! The head joints' verdict (`roof.skin-head-joints`, a warning; `seoul_roof_skin_checks.py`'s hairline): a head joint
//! whose widest opening passes twice `COVER_JOINT_TOL` is open, unless it is an accepted entry, matched exactly (its
//! strip, its point and its opening at their places). An entry whose joint is gone or whose figure changed fails, so an
//! entry never covers a different joint. [`ACCEPTED`] holds none (the director's answer A, brief 62 "P15 stop gate"):
//! the joints past the hairline at SKY GATE's step stand as the check's warnings.

use geom::Vec2;

use crate::skin::bay::HeadJoint;
use crate::skin::part::StripId;

/// `COVER_JOINT_TOL` (`seoul_roof_skin_checks.py:31`): a head joint's widest opening is a hairline at most twice it.
pub const COVER_JOINT_TOL: f64 = 0.05;
/// The hairline: twice [`COVER_JOINT_TOL`].
pub const HAIRLINE: f64 = 2.0 * COVER_JOINT_TOL;

/// An accepted head joint: its strip, its plan point and its opening, each matched at its places.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct AcceptedJoint {
    /// The strip.
    pub strip: StripId,
    /// The joint point, to [`POINT_PLACES`].
    pub at: Vec2,
    /// The opening, to [`OPENING_PLACES`].
    pub opening: f64,
}

/// The places an accepted joint's point is matched to.
pub const POINT_PLACES: i32 = 2;
/// The places an accepted joint's opening is matched to.
pub const OPENING_PLACES: i32 = 3;

/// The accepted head joints (module doc).
pub const ACCEPTED: [AcceptedJoint; 0] = [];

/// `x` rounded to `places`.
fn rounded(x: f64, places: i32) -> f64 {
    let k = 10f64.powi(places);
    (x * k).round() / k
}

/// Whether two values agree at `places`.
fn same(a: f64, b: f64, places: i32) -> bool {
    (rounded(a, places) - rounded(b, places)).abs() < 0.5 / 10f64.powi(places)
}

/// The head joints judged: those accepted, those open, and the entries whose joint is gone or changed.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Verdict {
    /// Accepted: each joint and its entry.
    pub accepted: Vec<(HeadJoint, AcceptedJoint)>,
    /// Open past the hairline with no entry.
    pub open: Vec<HeadJoint>,
    /// Entries with no joint of their figure.
    pub unmatched: Vec<AcceptedJoint>,
}

impl Verdict {
    /// Whether it fails: a joint open or an entry unmatched.
    #[must_use]
    pub fn fails(&self) -> bool {
        !self.open.is_empty() || !self.unmatched.is_empty()
    }
}

/// The verdict on every head joint (module doc).
#[must_use]
pub fn judge(joints: &[HeadJoint], entries: &[AcceptedJoint]) -> Verdict {
    let mut v = Verdict::default();
    let mut used = vec![false; entries.len()];
    for j in joints.iter().filter(|j| j.opening > HAIRLINE) {
        let hit = entries.iter().enumerate().find(|(_, e)| {
            e.strip == j.strip
                && same(e.at.x, j.at.x, POINT_PLACES)
                && same(e.at.y, j.at.y, POINT_PLACES)
                && same(e.opening, j.opening, OPENING_PLACES)
        });
        match hit {
            Some((i, e)) => {
                used[i] = true;
                v.accepted.push((*j, *e));
            }
            None => v.open.push(*j),
        }
    }
    v.unmatched = entries
        .iter()
        .zip(&used)
        .filter(|(_, u)| !**u)
        .map(|(e, _)| *e)
        .collect();
    v
}
