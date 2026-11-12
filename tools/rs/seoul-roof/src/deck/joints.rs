//! A run's board joints under the joints gate (`seoul_roof_deck_joints.py`).
//!
//! - [`even`]: a lifted board is thinner by its lift, its top kept, so its centre line stands half its lift over an
//!   unlifted neighbour's; along a run the lifts step by at most `step` from board to board, the smaller raised (design
//!   row C7: two sweeps, forward then back).
//! - [`corner_turns`]: a turn between two boards of a run that are both joint members (bars) is one run to the gate only
//!   while it snaps (`joint::corner::snaps`); past that the run's cut halves a board there.

use crate::joint::Bar;
use crate::joint::corner::snaps;

/// The run's lifts (in board order) raised until consecutive boards differ by at most `step` (`even`).
#[must_use]
pub fn even(lifts: &[f64], step: f64) -> Vec<f64> {
    let mut got = lifts.to_vec();
    for k in 1..got.len() {
        got[k] = got[k].max(got[k - 1] - step);
    }
    for k in (0..got.len().saturating_sub(1)).rev() {
        got[k] = got[k].max(got[k + 1] - step);
    }
    got
}

/// Each k where boards k and k + 1 (each a box, its run first, its width across) are both bars of `aspect` and the gate
/// reads their turn as a corner (`corner_turns`).
#[must_use]
pub fn corner_turns(boards: &[Bar], aspect: f64, tol: f64) -> Vec<usize> {
    let bar = |b: &Bar| b.size[0] >= aspect * b.size[1].max(b.size[2]);
    boards
        .windows(2)
        .enumerate()
        .filter(|(_, w)| bar(&w[0]) && bar(&w[1]) && !snaps(&w[0], &w[1], tol))
        .map(|(k, _)| k)
        .collect()
}
