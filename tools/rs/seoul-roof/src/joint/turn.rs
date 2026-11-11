//! A turn's draw-backs and snap from its two pieces' runs and sections, before any box is laid
//! (`seoul_roof_ribs_corner.backs`, `reach_backs`, `straight`).
//!
//! Each end stands back from the crossing so its end plane passes through the gate's inner corner I:
//! `(hw2 - cos hw1) / sin` for piece 1, `(hw1 - cos hw2) / sin` for piece 2. Their sum is the symmetric mitre's, and
//! each end's furthest corner then lies on the other's end plane, so the two touch and never overlap. Where either
//! draw-back would cut its piece back past [`BACK_SHARE`] of its length (a turn barely past the snap), both stand back
//! the symmetric mitre's (their mean). The curb's square-cornered runs read the same draw-backs (design row B10).

use geom::Vec3;

use crate::joint::{BACK_SHARE, Result, Section, across, div, py_max};

/// A piece's section axes: the axis its width `w` runs across, then the one its depth `h` runs along.
pub type SectionAxes = [Vec3; 2];

/// One piece of a turn: its run (unit, piece 1's into the turn, piece 2's out of it) and its section axes.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct TurnPiece {
    /// The run.
    pub t: Vec3,
    /// The section axes.
    pub axes: SectionAxes,
}

/// A section's half reach along `d`: `w` across `axes[0]`, `h` along `axes[1]` (`_reach`).
#[must_use]
pub fn reach(axes: &SectionAxes, d: Vec3, sec: Section) -> f64 {
    d.dot(axes[0]).abs() * sec.w / 2.0 + d.dot(axes[1]).abs() * sec.h / 2.0
}

/// Each end's draw-back from the crossing through I, before [`BACK_SHARE`]; `None` for no turn (the runs parallel).
pub fn reach_backs(p1: &TurnPiece, p2: &TurnPiece, sec: Section) -> Result<Option<(f64, f64)>> {
    let x = p1.t.cross(p2.t);
    let (sn, c) = (x.length(), p1.t.dot(p2.t));
    if sn == 0.0 {
        return Ok(None);
    }
    let hw1 = reach(&p1.axes, across(p2.t, p1.t, "reach_backs (across 1)")?, sec);
    let hw2 = reach(&p2.axes, across(p1.t * -1.0, p2.t, "reach_backs (across 2)")?, sec);
    Ok(Some(((hw2 - c * hw1) / sn, (hw1 - c * hw2) / sn)))
}

/// Whether the gate reads the two pieces as straight on (its snap): neither section's reach square to its run in the
/// pair's plane turns past `tol` over the turn.
#[must_use]
pub fn straight(p1: &TurnPiece, p2: &TurnPiece, sec: Section, tol: f64) -> bool {
    let x = p1.t.cross(p2.t);
    let (sn, c) = (x.length(), p1.t.dot(p2.t).abs());
    if sn == 0.0 {
        return true;
    }
    let normal = x * (1.0 / sn);
    let r1 = reach(&p1.axes, normal.cross(p1.t), sec);
    let r2 = reach(&p2.axes, normal.cross(p2.t), sec);
    py_max(r1, r2) * sn <= tol * (1.0 + c)
}

/// How far piece 1's end (running along its `t` into the turn, `len1` long) and piece 2's (running from it, `len2`
/// long) stand back from the crossing (module doc). An error for a zero length.
pub fn backs(p1: &TurnPiece, len1: f64, p2: &TurnPiece, len2: f64, sec: Section) -> Result<(f64, f64)> {
    let Some((b1, b2)) = reach_backs(p1, p2, sec)? else {
        return Ok((0.0, 0.0));
    };
    let share = py_max(div(b1, len1, "backs (piece 1)")?, div(b2, len2, "backs (piece 2)")?);
    if share > BACK_SHARE {
        let mean = (b1 + b2) / 2.0;
        return Ok((mean, mean));
    }
    Ok((b1, b2))
}
