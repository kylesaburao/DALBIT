//! One track's analysis from its rows, at its output's hop and gap-fill span.

use crate::bars::{Bands, Bars, bar_edges, bars_of};
use crate::beats::{beat_agreement, beat_knots, grid_shapes, local_beats, tempo};
use crate::config::Output;
use crate::consts::{BASS, DRIFT_GAIN, HIGH, MID, MIN_COVERAGE, RMS, SECONDS};
use crate::curves::{Bins, Filled, binned, drive_energy, filled, gap_bins, gap_filled, pulse_depth};
use crate::envelope::{band_lag, grid, onset, smoothed};
use crate::error::{Result, err};
use crate::inputs::KitValues;
use crate::log::{Point, Row, coverage, level_index, shifted};
use crate::py;
use crate::sections::{Section, bar_phase, sections_of};
use crate::structure::{Grid, Structure, structure};

/// One track's analysis.
#[derive(Clone, Debug, PartialEq)]
pub struct Analysis {
    pub key: String,
    /// s: the last row's time.
    pub duration: f64,
    pub knots: Vec<f64>,
    /// s: the autocorrelation's beat.
    pub period: f64,
    pub z: f64,
    pub drifts: bool,
    pub drift_gain: Option<f64>,
    /// s: how far the bands trail the rms.
    pub lag: f64,
    /// The column the tempo was read from (bass, or rms where the bass is missing).
    pub tempo_source: &'static str,
    pub downbeat: usize,
    pub bar_margin: f64,
    pub phrase: usize,
    /// The bars' edges in beats, their features and the structure read from them.
    pub edges: Vec<usize>,
    pub bars: Bars,
    pub structure: Structure,
    pub sections: Vec<Section>,
    /// Each present curve by name, in ShowNames.Curve's order.
    pub curves: Vec<(String, Filled)>,
    /// Each missing curve by name, in that order.
    pub missing: Vec<String>,
    pub confidence: f64,
    pub agreement: f64,
    pub rms_share: f64,
    /// Each curve's empty bins before and after the gap fill, in ShowNames.Curve's order.
    pub gap_bins: Vec<(String, usize, usize)>,
}

/// s: the longest gap-fill span: one bar (Kit.ClubLife.BarBeats beats) at the top of Kit.ClubLife.B2B.TempoRange, so
/// a fill can't erase a real musical break.
#[must_use]
pub fn gap_span_cap(kit: &KitValues) -> f64 {
    kit.bar_beats as f64 * SECONDS / kit.tempo_range.0.max(kit.tempo_range.1)
}

/// An error when `output`'s gap-fill span is longer than [`gap_span_cap`].
pub fn check_gap_span(output: &Output, kit: &KitValues) -> Result<()> {
    let cap = gap_span_cap(kit);
    match output.gap_span {
        Some(span) if !(span > 0.0 && span <= cap) => err(format!(
            "{}: the gap-fill span {span} s is not in (0, {cap}] s: a fill may be at most one bar \
             (Kit.ClubLife.BarBeats beats) at the top of Kit.ClubLife.B2B.TempoRange, so it can't erase a real break",
            output.name
        )),
        _ => Ok(()),
    }
}

/// The column's index, or an error naming it.
fn column(name: &str) -> Result<usize> {
    match level_index(name) {
        Some(i) => Ok(i),
        None => err(format!("the curve {name} is not a band log column")),
    }
}

/// The analysis of `rows` (at least two) for `key`: `curve_names` in ShowNames.Curve's order, `energy_name` the one
/// derived rather than measured.
pub fn analyse(
    key: &str,
    rows: &[Row],
    kit: &KitValues,
    curve_names: &[String],
    energy_name: &str,
    output: &Output,
) -> Result<Analysis> {
    let (quiet, hop) = (kit.quiet, output.hop);
    let Some(duration) = rows.last().map(|r| r.t) else {
        return err(format!("{key}: no rows"));
    };
    let rms = shifted(rows, column(RMS)?, 0.0);
    let (rms_env, rms_valid) = onset(&grid(&rms, duration), quiet);
    let bass_raw = shifted(rows, column(BASS)?, 0.0);
    let has_bass = coverage(&bass_raw, duration, hop) >= MIN_COVERAGE;
    let lag = if has_bass {
        band_lag(&rms_env, &onset(&grid(&bass_raw, duration), quiet).0)
    } else {
        0.0
    };
    let mut bands: Vec<(&str, Vec<Point>)> = Vec::new();
    for name in curve_names.iter().filter(|n| *n != RMS && *n != energy_name) {
        bands.push((name, shifted(rows, column(name)?, lag)));
    }
    bands.push((RMS, rms.clone()));
    let band = |name: &str| -> Result<&[Point]> {
        match bands.iter().find(|(n, _)| *n == name) {
            Some((_, points)) => Ok(points),
            None => err(format!("ShowNames.Curve has no {name}")),
        }
    };
    let (env, valid) = if has_bass {
        onset(&grid(band(BASS)?, duration), quiet)
    } else {
        (rms_env.clone(), rms_valid.clone())
    };
    let (period, z) = tempo(&env, duration, kit);
    let windows = local_beats(&smoothed(&env, &valid), &valid, period, kit);
    let (constant, warped) = grid_shapes(&windows, period, duration);
    let rms_sm = smoothed(&rms_env, &rms_valid);
    let (mut knots, score) = beat_knots(&rms_sm, &rms_valid, &constant, period, duration);
    let mut drift_gain = None;
    if let Some(warped) = warped {
        let (warped_knots, warped_score) = beat_knots(&rms_sm, &rms_valid, &warped, period, duration);
        let gain = if score > 0.0 { warped_score / score - 1.0 } else { 0.0 };
        drift_gain = Some(gain);
        if gain >= DRIFT_GAIN {
            knots = warped_knots;
        }
    }
    let drifts = drift_gain.is_some_and(|g| g >= DRIFT_GAIN);
    let drive_name = if has_bass { BASS } else { RMS };
    let (downbeat, bar_margin) = bar_phase(&knots, band(drive_name)?, kit, quiet);
    let fill = |bins: Bins| match output.gap_span {
        Some(span) => gap_filled(&bins, hop, span),
        None => bins,
    };
    let mut raw: Vec<(String, Bins)> = Vec::new();
    for name in curve_names.iter().filter(|n| *n != energy_name) {
        raw.push((name.clone(), binned(band(name)?, duration, name, quiet, hop)?));
    }
    let measured = |name: &str| {
        raw.iter()
            .find(|(n, _)| n == name)
            .map(|(_, b)| b.clone())
            .unwrap_or_default()
    };
    let drive_raw = measured(drive_name);
    let depth = pulse_depth(&grid(band(drive_name)?, duration), period, drive_raw.len(), quiet, hop);
    let mut curves_binned: Vec<(String, Bins, Bins)> = Vec::new();
    for name in curve_names {
        let before = if name == energy_name {
            drive_energy(&drive_raw, &depth)
        } else {
            measured(name)
        };
        let after = if name == energy_name {
            fill(drive_energy(&fill(drive_raw.clone()), &depth))
        } else {
            fill(measured(name))
        };
        curves_binned.push((name.clone(), before, after));
    }
    let after = |name: &str| {
        curves_binned
            .iter()
            .find(|(n, _, _)| n == name)
            .map(|c| c.2.clone())
            .unwrap_or_default()
    };
    let starts = |bins: Bins| -> Vec<(f64, Option<f64>)> {
        bins.into_iter().enumerate().map(|(i, v)| (i as f64 * hop, v)).collect()
    };
    let energy_bins = starts(after(energy_name));
    let edges = bar_edges(downbeat, kit.bar_beats, knots.len().saturating_sub(1));
    let cells = |name: &str| -> Result<Vec<Option<f64>>> { Ok(grid(band(name)?, duration)) };
    let (rms_cells, bass_cells) = (cells(RMS)?, cells(BASS)?);
    let bars = bars_of(
        &Bands {
            rms: &rms_cells,
            bass: &bass_cells,
            mid: &cells(MID)?,
            high: &cells(HIGH)?,
            drive: if has_bass { &bass_cells } else { &rms_cells },
        },
        &knots,
        &edges,
        quiet,
    );
    let structure = structure(
        &bars,
        &Grid {
            edges: &edges,
            bar_beats: kit.bar_beats,
            phrase_beats: kit.phrase_beats,
            downbeat,
        },
    );
    let sections = sections_of(&structure, &edges, &knots, &rms, &energy_bins, hop)?;
    let phrase = structure.phrase;
    let (mut curves, mut missing) = (Vec::new(), Vec::new());
    for (name, _, bins) in &curves_binned {
        match filled(bins, hop) {
            Some(c) => curves.push((name.clone(), c)),
            None => missing.push(name.clone()),
        }
    }
    let agreement = beat_agreement(&windows, &knots);
    let rms_share = coverage(&rms, duration, hop);
    Ok(Analysis {
        key: key.to_owned(),
        duration,
        knots,
        period,
        z,
        drifts,
        drift_gain,
        lag,
        tempo_source: drive_name,
        downbeat,
        bar_margin,
        phrase,
        edges,
        bars,
        structure,
        sections,
        curves,
        missing,
        confidence: py::round_to(agreement * rms_share, 3),
        agreement,
        rms_share,
        gap_bins: curves_binned
            .iter()
            .map(|(n, b, a)| (n.clone(), gap_bins(b), gap_bins(a)))
            .collect(),
    })
}

#[cfg(test)]
mod tests {
    use std::collections::BTreeMap;

    use super::*;
    use crate::config::TRACK_DATA;

    fn kit() -> KitValues {
        KitValues {
            tempo_range: (100.0, 200.0),
            phrase_beats: 32,
            bar_beats: 4,
            quiet: 0.0001,
            tempo: BTreeMap::new(),
            cues: BTreeMap::new(),
        }
    }

    #[test]
    fn the_gap_span_is_at_most_one_bar_at_the_fastest_tempo() {
        let kit = kit();
        assert_eq!(gap_span_cap(&kit), 1.2);
        for span in [None, Some(0.6), Some(1.2)] {
            assert!(
                check_gap_span(
                    &Output {
                        gap_span: span,
                        ..TRACK_DATA
                    },
                    &kit
                )
                .is_ok(),
                "{span:?}"
            );
        }
        for span in [1.3, 0.0] {
            let e = check_gap_span(
                &Output {
                    gap_span: Some(span),
                    ..TRACK_DATA
                },
                &kit,
            )
            .unwrap_err();
            assert!(e.0.contains("at most one bar"), "{e}");
        }
    }
}
