//! Per-beat levels, the bar phase, and the sections of a track's structure.

use std::collections::HashSet;

use crate::consts::{CEIL_DB, CHANGE_BEATS, DB, ENERGY_SPAN_DB, LABEL_DROP, LABEL_MAIN, LABEL_UNKNOWN, MIN_COVERAGE};
use crate::error::{Result, err};
use crate::inputs::KitValues;
use crate::log::Point;
use crate::py::{self, fsum};
use crate::structure::{State, Structure};

/// One section over beats `[start, end)`.
#[derive(Clone, Debug, PartialEq)]
pub struct Section {
    pub start: usize,
    pub end: usize,
    /// The mean of the energy curve's known bins in it; `None` for an unknown section.
    pub energy: Option<f64>,
    /// The known share of its span.
    pub share: f64,
    /// Its ShowNames.SectionLabel value.
    pub label: &'static str,
    /// Its known share times the share of its bars that measure as its label says (full for a drop or main, low
    /// for the rest).
    pub confidence: f64,
}

/// The mean dB of each span `[edges[i], edges[i + 1])`, by one pass over the sorted points.
#[must_use]
pub fn spans(points: &[Point], edges: &[f64], quiet: f64) -> Vec<Option<f64>> {
    let mut out = Vec::new();
    let mut j = 0;
    for pair in edges.windows(2) {
        let (a, b) = (pair[0], pair[1]);
        while j < points.len() && points[j].0 < a {
            j += 1;
        }
        let (mut k, mut total, mut n) = (j, 0.0, 0_usize);
        while k < points.len() && points[k].0 < b {
            total += points[k].1;
            n += 1;
            k += 1;
        }
        out.push((n > 0).then(|| DB * py::max2(total / n as f64, quiet).log10()));
    }
    out
}

/// The mean of the known values, `None` when none is.
#[must_use]
pub fn mean_known(values: &[Option<f64>]) -> Option<f64> {
    let known: Vec<f64> = values.iter().flatten().copied().collect();
    (!known.is_empty()).then(|| fsum(known.iter().copied()) / known.len() as f64)
}

/// The bar phase (0 to BarBeats - 1) with the largest bass energy change, and its margin over the mean.
#[must_use]
pub fn bar_phase(knots: &[f64], bass: &[Point], kit: &KitValues, quiet: f64) -> (usize, f64) {
    let per_beat = spans(bass, knots, quiet);
    let bars = kit.bar_beats;
    let mut scores = vec![0.0; bars];
    for scale in CHANGE_BEATS {
        let mut sums = vec![0.0; bars];
        for n in scale..per_beat.len().saturating_sub(scale) {
            let after = mean_known(&per_beat[n..n + scale]);
            let before = mean_known(&per_beat[n - scale..n]);
            if let (Some(after), Some(before)) = (after, before) {
                sums[n % bars] += (after - before).abs();
            }
        }
        let total = fsum(sums.iter().copied());
        for (score, sum) in scores.iter_mut().zip(&sums) {
            *score += if total > 0.0 { sum / total } else { 0.0 };
        }
    }
    let best = (0..bars).fold(0, |b, r| if scores[r] > scores[b] { r } else { b });
    let mean = fsum(scores.iter().copied()) / bars as f64;
    let margin = if scores[best] > 0.0 {
        (scores[best] - mean) / scores[best]
    } else {
        0.0
    };
    (best, margin)
}

/// A level in dBFS on the energy scale of `curve`: 0 at ENERGY_SPAN_DB under its ceiling, 1 at its ceiling.
pub fn energy_of(level_db: f64, curve: &str) -> Result<f64> {
    let Some(&(_, ceil)) = CEIL_DB.iter().find(|(name, _)| *name == curve) else {
        return err(format!("no CEIL_DB for the curve {curve}"));
    };
    let span_floor = ceil - ENERGY_SPAN_DB;
    Ok(py::min2(py::max2((level_db - span_floor) / ENERGY_SPAN_DB, 0.0), 1.0))
}

/// The share of `hop` cells in `[a, b)` that hold a point.
#[must_use]
pub fn known_share(points: &[Point], a: f64, b: f64, hop: f64) -> f64 {
    if b <= a {
        return 0.0;
    }
    let cells: HashSet<i64> = points
        .iter()
        .filter(|(t, _)| a <= *t && *t < b)
        .map(|(t, _)| py::int(t / hop))
        .collect();
    py::min2(1.0, cells.len() as f64 / ((b - a) / hop).ceil().max(1.0))
}

/// The sections of the structure's spans, in beats `[0, last knot)`: `edges` are the bars' edges in beats and
/// `energy_bins` the energy curve's (bin start, value).
pub fn sections_of(
    structure: &Structure,
    edges: &[usize],
    knots: &[f64],
    rms: &[Point],
    energy_bins: &[(f64, Option<f64>)],
    hop: f64,
) -> Result<Vec<Section>> {
    if structure.spans.is_empty() {
        return err("the track has no bar");
    }
    let mut sections = Vec::new();
    for span in &structure.spans {
        let (a, b) = (edges[span.start], edges[span.end]);
        let (ta, tb) = (knots[a], knots[b]);
        let bins: Vec<f64> = energy_bins
            .iter()
            .filter(|(t, _)| ta <= *t && *t < tb)
            .filter_map(|(_, e)| *e)
            .collect();
        let share = known_share(rms, ta, tb, hop);
        let known = share >= MIN_COVERAGE && span.label != LABEL_UNKNOWN;
        // the bars whose measured state is the one the label stands for
        let state = if span.label == LABEL_DROP || span.label == LABEL_MAIN {
            State::Full
        } else {
            State::Low
        };
        let agree = structure.raw[span.start..span.end]
            .iter()
            .filter(|s| **s == state)
            .count();
        let agreement = agree as f64 / (span.end - span.start) as f64;
        sections.push(Section {
            start: a,
            end: b,
            energy: (known && !bins.is_empty()).then(|| fsum(bins.iter().copied()) / bins.len() as f64),
            share,
            label: if known { span.label } else { LABEL_UNKNOWN },
            confidence: if known { py::round_to(share * agreement, 3) } else { 0.0 },
        });
    }
    Ok(sections)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn energy_is_clipped_to_the_scale() {
        assert_eq!(energy_of(0.0, "rms").ok(), Some(1.0));
        assert_eq!(energy_of(-100.0, "rms").ok(), Some(0.0));
        assert!(energy_of(0.0, "nope").is_err());
    }
}
