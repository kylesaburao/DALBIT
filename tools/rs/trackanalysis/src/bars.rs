//! Per-bar features on the beat grid: each band's level in dB and the kick, the drive band's beat-rate component.

use std::f64::consts::PI;

use crate::consts::{DB, GRID, MIN_COVERAGE};
use crate::envelope::Complex;
use crate::py::{self, fsum};

/// The bars' features, one entry per bar; `None` where under MIN_COVERAGE of the bar's cells is known.
#[derive(Clone, Debug, Default, PartialEq)]
pub struct Bars {
    /// dBFS: the mean level of each band over the bar.
    pub rms: Vec<Option<f64>>,
    pub bass: Vec<Option<f64>>,
    pub mid: Vec<Option<f64>>,
    pub high: Vec<Option<f64>>,
    /// The drive band's component at one cycle a beat over the bar, over the band's mean there: its size is the
    /// kick's depth and its angle the kick's place in the beat.
    pub kick: Vec<Option<Complex>>,
}

impl Bars {
    /// The number of bars.
    #[must_use]
    pub fn len(&self) -> usize {
        self.rms.len()
    }

    /// Whether there is no bar.
    #[must_use]
    pub fn is_empty(&self) -> bool {
        self.rms.is_empty()
    }
}

/// The bar edges in beats: 0, each downbeat after it, and the last knot. A pickup before the first downbeat and the
/// beats after the last one are bars of their own.
#[must_use]
pub fn bar_edges(downbeat: usize, bar_beats: usize, last: usize) -> Vec<usize> {
    let mut edges = vec![0];
    edges.extend((downbeat..last).step_by(bar_beats.max(1)).filter(|&b| b > 0));
    edges.push(last);
    edges
}

/// The fractional beat index of each GRID cell's centre, `None` outside the knots.
#[must_use]
pub fn cell_beats(knots: &[f64], cells: usize) -> Vec<Option<f64>> {
    let mut out = Vec::with_capacity(cells);
    let mut i = 0;
    for cell in 0..cells {
        let t = (cell as f64 + 0.5) * GRID;
        while i + 2 < knots.len() && t >= knots[i + 1] {
            i += 1;
        }
        let inside = knots.len() >= 2 && knots[i] <= t && t < knots[i + 1];
        out.push(inside.then(|| i as f64 + (t - knots[i]) / (knots[i + 1] - knots[i])));
    }
    out
}

/// The cell range `[a, b)` of each bar: the cells whose beat index lies in `[edges[k], edges[k + 1])`.
fn bar_cells(beats: &[Option<f64>], edges: &[usize]) -> Vec<(usize, usize)> {
    let mut out = Vec::new();
    let mut i = 0;
    for pair in edges.windows(2) {
        // the cells outside the knots have no beat; between them the beats only rise
        while i < beats.len() && beats[i].is_none_or(|b| b < pair[0] as f64) {
            i += 1;
        }
        let a = i;
        while i < beats.len() && beats[i].is_some_and(|b| b < pair[1] as f64) {
            i += 1;
        }
        out.push((a, i));
    }
    out
}

/// The known values of `levels[a..b]`, or `None` when under MIN_COVERAGE of the cells is known.
fn known(levels: &[Option<f64>], a: usize, b: usize) -> Option<Vec<(usize, f64)>> {
    let b = b.min(levels.len());
    if b <= a {
        return None;
    }
    let vs: Vec<(usize, f64)> = (a..b).filter_map(|i| levels[i].map(|v| (i, v))).collect();
    (vs.len() as f64 >= MIN_COVERAGE * (b - a) as f64).then_some(vs)
}

/// The mean level of a band over each bar, in dBFS.
fn levels_db(levels: &[Option<f64>], cells: &[(usize, usize)], quiet: f64) -> Vec<Option<f64>> {
    cells
        .iter()
        .map(|&(a, b)| {
            let vs = known(levels, a, b)?;
            let mean = fsum(vs.iter().map(|v| v.1)) / vs.len() as f64;
            Some(DB * py::max2(mean, quiet).log10())
        })
        .collect()
}

/// The drive band's component at one cycle a beat over each bar, over its mean there.
fn kicks(levels: &[Option<f64>], beats: &[Option<f64>], cells: &[(usize, usize)], quiet: f64) -> Vec<Option<Complex>> {
    cells
        .iter()
        .map(|&(a, b)| {
            let vs = known(levels, a, b)?;
            let n = vs.len() as f64;
            let mean = fsum(vs.iter().map(|v| v.1)) / n;
            let mut sum = Complex::real(0.0);
            for &(i, v) in &vs {
                let beat = beats[i]?;
                sum = sum + Complex::turn(-2.0 * PI * beat).scale(v - mean);
            }
            Some(sum.scale(2.0 / (n * py::max2(mean, quiet))))
        })
        .collect()
}

/// The GRID levels of one band, by name.
pub struct Bands<'a> {
    pub rms: &'a [Option<f64>],
    pub bass: &'a [Option<f64>],
    pub mid: &'a [Option<f64>],
    pub high: &'a [Option<f64>],
    /// The band the kick is read from: the bass, or the rms where the bass is missing.
    pub drive: &'a [Option<f64>],
}

/// The features of the bars between `edges` (beats) on the knots.
#[must_use]
pub fn bars_of(bands: &Bands<'_>, knots: &[f64], edges: &[usize], quiet: f64) -> Bars {
    let beats = cell_beats(knots, bands.rms.len());
    let cells = bar_cells(&beats, edges);
    Bars {
        rms: levels_db(bands.rms, &cells, quiet),
        bass: levels_db(bands.bass, &cells, quiet),
        mid: levels_db(bands.mid, &cells, quiet),
        high: levels_db(bands.high, &cells, quiet),
        kick: kicks(bands.drive, &beats, &cells, quiet),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// A band over `beats` beats of one second: `on` in each beat's first quarter, `off` after it.
    fn pulse(beats: usize, on: f64, off: f64) -> Vec<Option<f64>> {
        let per = py::round(1.0 / GRID) as usize;
        (0..beats * per)
            .map(|i| Some(if (i % per) * 4 < per { on } else { off }))
            .collect()
    }

    #[test]
    fn edges_keep_a_pickup_and_the_tail() {
        assert_eq!(bar_edges(3, 4, 13), vec![0, 3, 7, 11, 13]);
        assert_eq!(bar_edges(0, 4, 8), vec![0, 4, 8]);
    }

    #[test]
    fn a_pulsed_band_has_a_kick_and_a_held_one_none() {
        let knots: Vec<f64> = (0..=8).map(f64::from).collect();
        let edges = bar_edges(0, 4, 8);
        let (kicked, held) = (pulse(8, 0.4, 0.1), pulse(8, 0.2, 0.2));
        let bars = |drive: &[Option<f64>]| {
            bars_of(
                &Bands {
                    rms: drive,
                    bass: drive,
                    mid: drive,
                    high: drive,
                    drive,
                },
                &knots,
                &edges,
                0.0001,
            )
        };
        let (k, h) = (bars(&kicked), bars(&held));
        assert_eq!(k.len(), 2);
        assert!(k.kick.iter().all(|c| c.is_some_and(|c| c.abs() > 0.5)), "{:?}", k.kick);
        assert!(h.kick.iter().all(|c| c.is_some_and(|c| c.abs() < 1e-9)), "{:?}", h.kick);
        let level = h.rms[0].unwrap_or(0.0);
        assert!((level - DB * 0.2_f64.log10()).abs() < 1e-9, "{level}");
    }

    #[test]
    fn a_bar_with_too_few_known_cells_is_unknown() {
        let knots: Vec<f64> = (0..=8).map(f64::from).collect();
        let mut band = pulse(8, 0.4, 0.1);
        for cell in band.iter_mut().take(300) {
            *cell = None;
        }
        let bars = bars_of(
            &Bands {
                rms: &band,
                bass: &band,
                mid: &band,
                high: &band,
                drive: &band,
            },
            &knots,
            &bar_edges(0, 4, 8),
            0.0001,
        );
        assert_eq!(bars.rms[0], None);
        assert!(bars.rms[1].is_some());
    }
}
