//! The curves: measured levels per hop bin on the energy scale, the beat's pulse, the musical energy, the gap fill and
//! the placeholders (track_analysis.py `binned`, `pulse_depth`, `drive_energy`, `filled`).

use crate::consts::{DB, GRID, MIN_COVERAGE, PULSE_FLOOR, PULSE_HIGH, PULSE_LOW};
use crate::error::Result;
use crate::log::Point;
use crate::py;
use crate::sections::energy_of;

/// A curve's values per bin, `None` where the bin has no rows.
pub type Bins = Vec<Option<f64>>;
/// A curve's values with its gaps' spans (s), each gap's values a placeholder.
pub type Filled = (Vec<f64>, Vec<(f64, f64)>);

/// The number of `hop` bins over `[0, duration)`.
#[must_use]
pub fn bin_count(duration: f64, hop: f64) -> usize {
    usize::try_from(py::int((duration / hop).ceil())).unwrap_or(0)
}

/// One measured curve's energy per `hop` bin, `None` where the bin has no rows.
pub fn binned(points: &[Point], duration: f64, name: &str, quiet: f64, hop: f64) -> Result<Bins> {
    let n = bin_count(duration, hop);
    let mut total = vec![0.0; n];
    let mut count = vec![0_usize; n];
    for &(t, v) in points {
        if let Ok(i) = usize::try_from(py::int(t / hop))
            && i < n
        {
            total[i] += v;
            count[i] += 1;
        }
    }
    (0..n)
        .map(|i| {
            if count[i] == 0 {
                return Ok(None);
            }
            energy_of(DB * py::max2(total[i] / count[i] as f64, quiet).log10(), name).map(Some)
        })
        .collect()
}

/// Per `hop` bin, the drive band's modulation depth over one beat centred on it: (p90 - p10) / p90 of its GRID levels,
/// in [0, 1]; `None` with under half the beat known.
#[must_use]
pub fn pulse_depth(levels: &[Option<f64>], period: f64, bins: usize, quiet: f64, hop: f64) -> Bins {
    let half = usize::try_from(py::int(period / GRID / 2.0)).unwrap_or(0);
    (0..bins)
        .map(|i| {
            let centre = usize::try_from(py::int((i as f64 + 0.5) * hop / GRID)).unwrap_or(0);
            let (lo, hi) = (centre.saturating_sub(half), (centre + half).min(levels.len()));
            let mut window: Vec<f64> = levels
                .get(lo..hi.max(lo))
                .unwrap_or(&[])
                .iter()
                .flatten()
                .copied()
                .collect();
            window.sort_by(|a, b| a.partial_cmp(b).unwrap_or(std::cmp::Ordering::Equal));
            if window.len() < half {
                return None;
            }
            let at = |q: f64| window[usize::try_from(py::int(window.len() as f64 * q)).unwrap_or(0)];
            let (top, bottom) = (at(PULSE_HIGH), at(PULSE_LOW));
            Some(if top > quiet { (top - bottom) / top } else { 0.0 })
        })
        .collect()
}

/// The musical energy per bin: the drive band's energy, scaled from PULSE_FLOOR of it with no beat to all of it with a
/// full pulse; `None` where either is unknown.
#[must_use]
pub fn drive_energy(drive: &[Option<f64>], depth: &[Option<f64>]) -> Bins {
    drive
        .iter()
        .zip(depth)
        .map(|(e, d)| match (e, d) {
            (Some(e), Some(d)) => Some(e * (PULSE_FLOOR + (1.0 - PULSE_FLOOR) * d)),
            _ => None,
        })
        .collect()
}

/// The bins with each run of empty bins at most `span` seconds long (its bin count times `hop`) between two bins with
/// values filled linearly from those two; a longer run, or one at an end, stays empty.
#[must_use]
pub fn gap_filled(values: &[Option<f64>], hop: f64, span: f64) -> Bins {
    let mut out = values.to_vec();
    let n = out.len();
    let mut i = 0;
    while i < n {
        if out[i].is_some() {
            i += 1;
            continue;
        }
        let mut j = i;
        while j < n && out[j].is_none() {
            j += 1;
        }
        if i > 0
            && j < n
            && (j - i) as f64 * hop <= span
            && let (Some(a), Some(b)) = (out[i - 1], out[j])
        {
            let width = (j - i + 1) as f64;
            for (k, cell) in out.iter_mut().enumerate().take(j).skip(i) {
                *cell = Some(a + (b - a) * (k - i + 1) as f64 / width);
            }
        }
        i = j;
    }
    out
}

/// The number of empty bins.
#[must_use]
pub fn gap_bins(values: &[Option<f64>]) -> usize {
    values.iter().filter(|v| v.is_none()).count()
}

/// `(values, gaps)` of a binned curve, each gap's bins interpolated between the known bins either side (held at the
/// ends) as a placeholder; `None` when under MIN_COVERAGE is known.
#[must_use]
pub fn filled(values: &[Option<f64>], hop: f64) -> Option<Filled> {
    let n = values.len();
    let known = values.iter().filter(|v| v.is_some()).count();
    if (known as f64) < MIN_COVERAGE * n as f64 {
        return None;
    }
    let mut out: Vec<f64> = vec![0.0; n];
    let mut gaps = Vec::new();
    let mut i = 0;
    while i < n {
        if let Some(v) = values[i] {
            out[i] = v;
            i += 1;
            continue;
        }
        let mut j = i;
        while j < n && values[j].is_none() {
            j += 1;
        }
        gaps.push((i as f64 * hop, j as f64 * hop));
        let lo = if i > 0 {
            out[i - 1]
        } else {
            values.get(j).copied().flatten()?
        };
        let hi = if j < n { values[j]? } else { lo };
        for (k, cell) in out.iter_mut().enumerate().take(j).skip(i) {
            *cell = lo + (hi - lo) * (k - i + 1) as f64 / (j - i + 1) as f64;
        }
        i = j;
    }
    Some((out, gaps))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn gap_fill_fills_short_inner_runs_only() {
        let v = [Some(0.0), None, None, Some(0.9), None, None, None, Some(0.0), None];
        // hop 0.25 and span 0.5: the two-bin run (0.5 s) fills in thirds, the three-bin run (0.75 s) and the end stay
        let out = gap_filled(&v, 0.25, 0.5);
        assert_eq!(out[1], Some(0.3));
        assert!((out[2].unwrap() - 0.6).abs() < 1e-15);
        assert_eq!(out[4..7], [None, None, None]);
        assert_eq!(out[8], None);
        assert_eq!(gap_bins(&v), 6);
        assert_eq!(gap_bins(&out), 4);
    }

    #[test]
    fn gap_fill_leaves_a_leading_run() {
        let v = [None, Some(1.0), Some(1.0)];
        assert_eq!(gap_filled(&v, 0.25, 1.0), v.to_vec());
    }

    #[test]
    fn filled_holds_the_ends_and_lists_gaps() {
        let v = [None, Some(1.0), None, Some(3.0), Some(4.0), None];
        let (values, gaps) = filled(&v, 0.5).unwrap();
        assert_eq!(values, vec![1.0, 1.0, 2.0, 3.0, 4.0, 4.0]);
        assert_eq!(gaps, vec![(0.0, 0.5), (1.0, 1.5), (2.5, 3.0)]);
        assert!(filled(&[None, None, Some(1.0)], 0.5).is_none());
    }
}
