//! The beat: tempo, local beats, the drifting grid, the knots and their agreement (track_analysis.py `tempo`, `comb`,
//! `local_beats`, `median`, `period_at`, `grid_shapes`, `beat_knots`, `knot_index`, `beat_agreement`).

use crate::consts::{
    DRIFT_CLEAR, GRID, LOCAL_CONTRAST, LOCAL_MEDIAN, LOCAL_STEP, PHASE_STEP, PHASE_TOL, SECONDS, TEMPO_STEP,
    TEMPO_SWING,
};
use crate::envelope::{at, autocorrelation};
use crate::inputs::KitValues;
use crate::py::{self, fsum, pow2};

/// One phrase-long window's local beat: its centre, local period, phase and whether it has a steady kick.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Window {
    pub centre: f64,
    pub period: f64,
    pub phase: f64,
    pub steady: bool,
}

/// Python's `a > b` on two (score, x) tuples.
fn tuple_gt(a: (f64, f64), b: (f64, f64)) -> bool {
    if a.0 == b.0 { a.1 > b.1 } else { a.0 > b.0 }
}

/// The beat (s) by the autocorrelation comb, and its score's standing over the candidates (z).
#[must_use]
pub fn tempo(env: &[f64], duration: f64, kit: &KitValues) -> (f64, f64) {
    let ac = autocorrelation(env);
    let (lo, hi) = kit.tempo_range;
    let mut scores: Vec<(f64, f64)> = Vec::new();
    let mut period = SECONDS / hi;
    while period < SECONDS / lo {
        let fit = usize::try_from(py::int(duration / 2.0 / period)).unwrap_or(0);
        let k = kit.phrase_beats.min(fit).max(1);
        let score = fsum((1..=k).map(|m| at(&ac, m as f64 * period / GRID))) / k as f64;
        scores.push((score, period));
        period += TEMPO_STEP;
    }
    let Some(&first) = scores.first() else {
        return (SECONDS / hi, 0.0);
    };
    let best = scores
        .iter()
        .copied()
        .fold(first, |b, s| if tuple_gt(s, b) { s } else { b });
    let count = scores.len() as f64;
    let mean = fsum(scores.iter().map(|s| s.0)) / count;
    let spread = (fsum(scores.iter().map(|s| pow2(s.0 - mean))) / count).sqrt();
    (best.1, if spread > 0.0 { (best.0 - mean) / spread } else { 0.0 })
}

/// The comb of `sm` at `period` from `phase`: the sum of its known teeth in `[start, end)` and their count.
fn comb(sm: &[f64], valid: &[bool], period: f64, start: f64, end: f64, phase: f64) -> (f64, usize) {
    let (mut total, mut teeth) = (0.0, 0);
    let mut t = phase;
    while t < end {
        if t >= start
            && let Ok(i) = usize::try_from(py::int(t / GRID + 0.5))
            && i < sm.len()
            && valid[i]
        {
            total += sm[i];
            teeth += 1;
        }
        t += period;
    }
    (total, teeth)
}

/// Per phrase-long window (hop half a phrase), the best comb within TEMPO_SWING of `period`.
#[must_use]
pub fn local_beats(sm: &[f64], valid: &[bool], period: f64, kit: &KitValues) -> Vec<Window> {
    let beats = kit.phrase_beats;
    let span = beats as f64 * period;
    let duration = sm.len() as f64 * GRID;
    let swing = py::round(TEMPO_SWING / LOCAL_STEP);
    let mut out = Vec::new();
    let mut start = 0.0;
    while start + span <= duration {
        let mut best: Option<(f64, f64, f64)> = None;
        let mut scores = Vec::new();
        for j in -swing..=swing {
            let q = period * (1.0 + j as f64 * LOCAL_STEP);
            for b in 0..py::round(q / GRID).max(0) {
                let phase = start + b as f64 * GRID;
                let (total, teeth) = comb(sm, valid, q, start, start + span, phase);
                if teeth < beats / 2 {
                    continue;
                }
                let score = total / teeth as f64;
                scores.push(score);
                if best.is_none_or(|(s, _, _)| score > s) {
                    best = Some((score, q, phase));
                }
            }
        }
        if let Some((score, q, phase)) = best {
            let mean = fsum(scores.iter().copied()) / scores.len() as f64;
            out.push(Window {
                centre: start + span / 2.0,
                period: q,
                phase,
                steady: score >= LOCAL_CONTRAST * mean,
            });
        }
        start += span / 2.0;
    }
    out
}

/// The middle value (the upper of the two middles) of `values`.
fn median(values: &[f64]) -> f64 {
    let mut s = values.to_vec();
    s.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
    s.get(s.len() / 2).copied().unwrap_or(0.0)
}

/// The local period at `t`, linear between the windows' centres and held at the ends.
fn period_at(curve: &[(f64, f64)], t: f64) -> f64 {
    let Some(&(c0, p0)) = curve.first() else {
        return 0.0;
    };
    if t <= c0 {
        return p0;
    }
    for pair in curve.windows(2) {
        let ((a, p), (b, q)) = (pair[0], pair[1]);
        if t <= b {
            return p + (q - p) * (t - a) / (b - a);
        }
    }
    curve.last().map_or(p0, |l| l.1)
}

/// Beat offsets from the first knot: the constant beat's, and the integrated local period's when it drifts past
/// DRIFT_CLEAR from a straight line (else `None`).
#[must_use]
pub fn grid_shapes(windows: &[Window], period: f64, duration: f64) -> (Vec<f64>, Option<Vec<f64>>) {
    let steady: Vec<(f64, f64)> = windows
        .iter()
        .filter(|w| w.steady)
        .map(|w| (w.centre, w.period))
        .collect();
    let count = usize::try_from(py::int(duration / period) + 2).unwrap_or(0);
    let constant: Vec<f64> = (0..count).map(|i| i as f64 * period).collect();
    if steady.len() < LOCAL_MEDIAN {
        return (constant, None);
    }
    let half = LOCAL_MEDIAN / 2;
    let filtered: Vec<(f64, f64)> = (0..steady.len())
        .map(|i| {
            let (lo, hi) = (i.saturating_sub(half), (i + half + 1).min(steady.len()));
            let periods: Vec<f64> = steady[lo..hi].iter().map(|s| s.1).collect();
            (steady[i].0, median(&periods))
        })
        .collect();
    let mut warped = vec![0.0];
    let mut last = 0.0;
    while last <= duration {
        last += period_at(&filtered, last);
        warped.push(last);
    }
    let n = warped.len();
    let mx = (n - 1) as f64 / 2.0;
    let my = fsum(warped.iter().copied()) / n as f64;
    let slope = fsum(warped.iter().enumerate().map(|(i, y)| (i as f64 - mx) * (y - my)))
        / fsum((0..n).map(|i| pow2(i as f64 - mx)));
    let residuals = warped
        .iter()
        .enumerate()
        .map(|(i, y)| (y - (my + slope * (i as f64 - mx))).abs());
    let residual = residuals
        .fold(None, |m: Option<f64>, r| Some(m.map_or(r, |m| py::max2(m, r))))
        .unwrap_or(0.0);
    if residual <= DRIFT_CLEAR {
        return (constant, None);
    }
    (constant, Some(warped))
}

/// The knots: `shape` shifted by the phase whose comb on the rms onsets is strongest, inside the track; and that
/// comb's score per knot.
#[must_use]
pub fn beat_knots(sm: &[f64], valid: &[bool], shape: &[f64], period: f64, duration: f64) -> (Vec<f64>, f64) {
    let mut best: Option<(f64, f64)> = None;
    for k in 0..py::int(period / PHASE_STEP).max(0) {
        let phase = k as f64 * PHASE_STEP;
        let mut total = 0.0;
        for g in shape {
            if let Ok(i) = usize::try_from(py::int((g + phase) / GRID + 0.5))
                && i < sm.len()
                && valid[i]
            {
                total += sm[i];
            }
        }
        if best.is_none_or(|(b, _)| total > b) {
            best = Some((total, phase));
        }
    }
    let (total, phase) = best.unwrap_or((0.0, 0.0));
    let knots: Vec<f64> = shape
        .iter()
        .filter(|g| *g + phase <= duration)
        .map(|g| g + phase)
        .collect();
    let score = total / knots.len().max(1) as f64;
    (knots, score)
}

/// The fractional beat index of time `t` (held at the ends).
fn knot_index(knots: &[f64], t: f64) -> f64 {
    if knots.first().is_none_or(|&k0| t <= k0) {
        return 0.0;
    }
    for i in 0..knots.len() - 1 {
        if t < knots[i + 1] {
            return i as f64 + (t - knots[i]) / (knots[i + 1] - knots[i]);
        }
    }
    (knots.len() - 1) as f64
}

/// The share of windows whose local beat sits within PHASE_TOL beats of a knot (a window without a steady kick counts
/// as not agreeing).
#[must_use]
pub fn beat_agreement(windows: &[Window], knots: &[f64]) -> f64 {
    if windows.is_empty() {
        return 0.0;
    }
    let agree = windows
        .iter()
        .filter(|w| {
            let x = knot_index(knots, w.phase);
            w.steady && (x - py::round(x) as f64).abs() <= PHASE_TOL
        })
        .count();
    agree as f64 / windows.len() as f64
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn knot_index_interpolates_and_holds() {
        let knots = [1.0, 2.0, 4.0];
        assert_eq!(knot_index(&knots, 0.5), 0.0);
        assert_eq!(knot_index(&knots, 3.0), 1.5);
        assert_eq!(knot_index(&knots, 9.0), 2.0);
    }

    #[test]
    fn median_takes_the_upper_middle() {
        assert_eq!(median(&[3.0, 1.0, 2.0, 4.0]), 3.0);
    }
}
