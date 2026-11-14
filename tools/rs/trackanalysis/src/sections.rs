//! Per-beat levels, the bar phase, boundaries, sections and their labels (track_analysis.py `mean_db`, `spans`,
//! `mean_known`, `bar_phase`, `boundaries`, `energy_of`, `known_share`, `label_sections`, `sections_of`).

use std::collections::HashSet;

use crate::consts::{
    CEIL_DB, CHANGE_BEATS, DB, DROP_MIN_ENERGY, ENERGY_SPAN_DB, LABEL_BREAKDOWN, LABEL_BUILD, LABEL_DROP, LABEL_INTRO,
    LABEL_MAIN, LABEL_OUTRO, LABEL_UNKNOWN, MIN_COVERAGE, MIN_SECTION_BARS, NOVELTY_BARS, break_margin_db,
    high_margin_db, step_db,
};
use crate::error::{Result, err};
use crate::inputs::KitValues;
use crate::log::Point;
use crate::py::{self, fsum};

/// A section's level class before its label.
#[derive(Clone, Copy, Debug, PartialEq, Eq)]
pub enum Kind {
    Unknown,
    High,
    Low,
    Mid,
}

/// One section over beats `[start, end)`.
#[derive(Clone, Debug, PartialEq)]
pub struct Section {
    pub start: usize,
    pub end: usize,
    /// dBFS: the rms's mean level, `None` with no rows.
    pub db: Option<f64>,
    /// dB: the rise from its first bar to its last.
    pub rise: Option<f64>,
    /// The mean of the energy curve's known bins in it.
    pub energy: Option<f64>,
    /// The mean of the rms curve's known bins in it.
    pub loud: f64,
    /// The known share of its span.
    pub share: f64,
    pub clarity: f64,
    pub kind: Kind,
    /// Its ShowNames.SectionLabel value.
    pub label: &'static str,
    pub label_margin: f64,
    pub confidence: f64,
}

/// The mean level of the points in `[a, b)` in dBFS, `None` when there are none.
#[must_use]
pub fn mean_db(points: &[Point], a: f64, b: f64, quiet: f64) -> Option<f64> {
    let vs: Vec<f64> = points.iter().filter(|(t, _)| a <= *t && *t < b).map(|p| p.1).collect();
    if vs.is_empty() {
        return None;
    }
    Some(DB * py::max2(fsum(vs.iter().copied()) / vs.len() as f64, quiet).log10())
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

/// (bar index, step dB) of each section boundary, the strongest first, no two closer than MIN_SECTION_BARS.
#[must_use]
pub fn boundaries(bar_db: &[Option<f64>]) -> Vec<(usize, f64)> {
    let step = step_db();
    let mut candidates: Vec<(f64, usize, f64)> = Vec::new();
    for k in 1..bar_db.len() {
        let after = mean_known(&bar_db[k..(k + NOVELTY_BARS).min(bar_db.len())]);
        let before = mean_known(&bar_db[k.saturating_sub(NOVELTY_BARS)..k]);
        if let (Some(after), Some(before)) = (after, before)
            && (after - before).abs() >= step
        {
            candidates.push(((after - before).abs(), k, after - before));
        }
    }
    // Python's sorted(reverse=True) on (size, bar, step): the bar is unique, so the order is total
    candidates.sort_by(|a, b| {
        b.0.partial_cmp(&a.0)
            .unwrap_or(std::cmp::Ordering::Equal)
            .then(b.1.cmp(&a.1))
            .then(b.2.partial_cmp(&a.2).unwrap_or(std::cmp::Ordering::Equal))
    });
    let mut chosen: Vec<(usize, f64)> = Vec::new();
    for (_, k, step) in candidates {
        if chosen.iter().all(|(j, _)| k.abs_diff(*j) >= MIN_SECTION_BARS) && k + 1 >= MIN_SECTION_BARS {
            chosen.push((k, step));
        }
    }
    chosen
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

/// Sets each section's kind, label and label margin from its level against the loudest.
fn label_sections(sections: &mut [Section]) -> Result<()> {
    let Some(loud) = sections
        .iter()
        .filter_map(|s| s.db)
        .fold(None, |m: Option<f64>, d| Some(m.map_or(d, |m| py::max2(m, d))))
    else {
        // track_analysis.py stops here with a KeyError: a track no section of which has a level has no analysis
        return err("no section has a level");
    };
    let (step, high, low) = (step_db(), high_margin_db(), break_margin_db());
    for s in sections.iter_mut() {
        s.kind = match s.db {
            Some(db) if s.share >= MIN_COVERAGE => {
                if db >= loud - high && s.loud >= DROP_MIN_ENERGY {
                    Kind::High
                } else if db <= loud - low {
                    Kind::Low
                } else {
                    Kind::Mid
                }
            }
            _ => Kind::Unknown,
        };
    }
    let highs: Vec<usize> = sections
        .iter()
        .enumerate()
        .filter(|(_, s)| s.kind == Kind::High)
        .map(|(i, _)| i)
        .collect();
    for i in 0..sections.len() {
        let prev_db = if i > 0 { sections[i - 1].db } else { None };
        let next_high = sections.get(i + 1).is_some_and(|n| n.kind == Kind::High);
        let s = &mut sections[i];
        s.label = match s.kind {
            Kind::Unknown => LABEL_UNKNOWN,
            Kind::High => {
                let entered = matches!((s.db, prev_db), (Some(d), Some(p)) if d - p >= step);
                if entered { LABEL_DROP } else { LABEL_MAIN }
            }
            Kind::Low => {
                let mut label = match (highs.first(), highs.last()) {
                    (Some(&first), _) if i < first => LABEL_INTRO,
                    (None, _) => LABEL_INTRO,
                    (_, Some(&last)) if i > last => LABEL_OUTRO,
                    _ => LABEL_BREAKDOWN,
                };
                let rises = s.rise.is_some_and(|r| r >= step);
                if rises && next_high && highs.last().is_some_and(|&last| i < last) {
                    label = LABEL_BUILD;
                }
                label
            }
            Kind::Mid => LABEL_MAIN,
        };
        s.label_margin = 1.0;
        if let (Kind::High | Kind::Low | Kind::Mid, Some(db)) = (s.kind, s.db) {
            let distance = py::min2((db - (loud - high)).abs(), (db - (loud - low)).abs());
            s.label_margin = py::min2(1.0, distance / step);
        }
    }
    Ok(())
}

/// The sections over beats `[0, last knot)` and the beat of the strongest boundary. `loud_bins` and `energy_bins` are
/// the rms and energy curves' (bin start, value).
#[allow(clippy::too_many_arguments)]
pub fn sections_of(
    knots: &[f64],
    rms: &[Point],
    loud_bins: &[(f64, Option<f64>)],
    energy_bins: &[(f64, Option<f64>)],
    downbeat: usize,
    kit: &KitValues,
    quiet: f64,
    hop: f64,
) -> Result<(Vec<Section>, usize)> {
    let step = step_db();
    let last = knots.len().saturating_sub(1);
    let bar = kit.bar_beats;
    let mut edges = vec![0];
    edges.extend((downbeat..last).step_by(bar).filter(|&b| b > 0));
    edges.push(last);
    let edge_times: Vec<f64> = edges.iter().map(|&b| knots[b]).collect();
    let bar_db = spans(rms, &edge_times, quiet);
    let found = boundaries(&bar_db);
    let mut cut: Vec<usize> = found.iter().map(|f| f.0).collect();
    cut.sort_unstable();
    let step_at = |k: usize| found.iter().find(|f| f.0 == k).map_or(0.0, |f| f.1);
    let mut beat_edges = vec![0];
    beat_edges.extend(cut.iter().map(|&k| edges[k]));
    beat_edges.push(last);
    let index = |b: usize| edges.iter().position(|&e| e == b).unwrap_or(0);
    let mut sections = Vec::new();
    for (i, pair) in beat_edges.windows(2).enumerate() {
        let (a, b) = (pair[0], pair[1]);
        let (ta, tb) = (knots[a], knots[b]);
        let inside = |bins: &[(f64, Option<f64>)]| -> Vec<f64> {
            bins.iter()
                .filter(|(t, _)| ta <= *t && *t < tb)
                .filter_map(|(_, e)| *e)
                .collect()
        };
        let (bins, louds) = (inside(energy_bins), inside(loud_bins));
        let inner = &bar_db[index(a)..index(b).max(index(a))];
        let rise = match (inner.first(), inner.last()) {
            (Some(Some(first)), Some(Some(last))) if inner.len() >= MIN_SECTION_BARS => Some(last - first),
            _ => None,
        };
        let left = if i > 0 { step_at(cut[i - 1]).abs() } else { 2.0 * step };
        let right = if i < cut.len() {
            step_at(cut[i]).abs()
        } else {
            2.0 * step
        };
        sections.push(Section {
            start: a,
            end: b,
            db: mean_db(rms, ta, tb, quiet),
            rise,
            energy: (!bins.is_empty()).then(|| fsum(bins.iter().copied()) / bins.len() as f64),
            loud: if louds.is_empty() {
                0.0
            } else {
                fsum(louds.iter().copied()) / louds.len() as f64
            },
            share: known_share(rms, ta, tb, hop),
            clarity: py::min2(1.0, py::min2(left, right) / (2.0 * step)),
            kind: Kind::Unknown,
            label: LABEL_UNKNOWN,
            label_margin: 1.0,
            confidence: 0.0,
        });
    }
    label_sections(&mut sections)?;
    for s in &mut sections {
        s.confidence = py::round_to(s.share * py::min2(s.clarity, s.label_margin), 3);
        if s.share < MIN_COVERAGE {
            s.energy = None;
        }
    }
    let strongest = found
        .iter()
        .fold(None, |m: Option<(usize, f64)>, &f| match m {
            Some(m) if f.1.abs() <= m.1.abs() => Some(m),
            _ => Some(f),
        })
        .map_or(downbeat, |f| edges[f.0]);
    Ok((sections, strongest))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn boundaries_keep_the_strongest_apart() {
        let s = step_db();
        // bar dB: flat, a step up at bar 3, another (weaker) at bar 4, which is too close to the first
        let db = [
            Some(0.0),
            Some(0.0),
            Some(0.0),
            Some(3.0 * s),
            Some(4.0 * s),
            Some(4.0 * s),
        ];
        let found = boundaries(&db);
        assert_eq!(found.first().map(|f| f.0), Some(3));
        assert!(found.iter().all(|f| f.0 != 4 && f.0 != 2));
    }

    #[test]
    fn energy_is_clipped_to_the_scale() {
        assert_eq!(energy_of(0.0, "rms").ok(), Some(1.0));
        assert_eq!(energy_of(-100.0, "rms").ok(), Some(0.0));
        assert!(energy_of(0.0, "nope").is_err());
    }
}
