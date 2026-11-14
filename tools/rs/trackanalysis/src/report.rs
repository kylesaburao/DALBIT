//! The comparison report against Kit.ClubLife.Tempo and the cue maps (track_analysis.py `derived_events`,
//! `fold_label`, `report`), and the optional gap-bin line.

use crate::analyse::Analysis;
use crate::consts::{CUE_BREAK, CUE_DROP, LABEL_DROP, MATCH_WINDOW, SECONDS};
use crate::error::{Result, err};
use crate::inputs::KitValues;
use crate::py::{self, fixed};

/// The tempo folds the report names, in the order a tie keeps (track_analysis.py:1021).
const FOLDS: [(&str, f64); 3] = [("half", 0.5), ("same", 1.0), ("double", 2.0)];
/// Percent of a share.
const PERCENT: f64 = 100.0;
/// The report's decimals.
const TWO: usize = 2;
const ONE: usize = 1;
const NONE_TEXT: &str = "none";

/// The times of the derived drops (a drop section's start) and breaks (the start of the section after one).
fn derived_events(a: &Analysis) -> (Vec<f64>, Vec<f64>) {
    let (mut drops, mut breaks) = (Vec::new(), Vec::new());
    for (i, s) in a.sections.iter().enumerate() {
        if s.label == LABEL_DROP {
            drops.push(a.knots[s.start]);
            if let Some(next) = a.sections.get(i + 1)
                && next.label != LABEL_DROP
            {
                breaks.push(a.knots[next.start]);
            }
        }
    }
    (drops, breaks)
}

/// The fold whose ratio is nearest `ratio`, by log distance (the first of a tie).
fn fold_label(ratio: f64) -> &'static str {
    let distance = |f: f64| (ratio / f).ln().abs();
    FOLDS
        .iter()
        .skip(1)
        .fold(
            FOLDS[0],
            |best, &f| if distance(f.1) < distance(best.1) { f } else { best },
        )
        .0
}

/// The first item of `values` nearest `t`.
fn nearest(values: &[f64], t: f64) -> Option<f64> {
    values.iter().copied().fold(None, |best, d| match best {
        Some(b) if (d - t).abs() >= (b - t).abs() => Some(b),
        _ => Some(d),
    })
}

/// The report's lines for one track.
pub fn report(a: &Analysis, kit: &KitValues) -> Result<Vec<String>> {
    let knots = &a.knots;
    let (Some(first), Some(last)) = (knots.first(), knots.last()) else {
        return err(format!("{}: no knots", a.key));
    };
    let bpm = SECONDS * (knots.len() - 1) as f64 / (last - first);
    let mut out = vec![format!("== {}", a.key)];
    let mut drift = if a.drifts { ", drifting knots" } else { ", constant" }.to_owned();
    if let Some(gain) = a.drift_gain {
        drift.push_str(&format!(" (drifting comb {}%)", fixed(PERCENT * gain, ONE, true)));
    }
    out.push(format!(
        "  tempo: derived {} BPM (mean over the knots; autocorrelation {}, {} onsets, z {}){drift}",
        fixed(bpm, TWO, false),
        fixed(SECONDS / a.period, TWO, false),
        a.tempo_source,
        fixed(a.z, ONE, false),
    ));
    if let Some(&kit_bpm) = kit.tempo.get(&a.key) {
        let ratio = (SECONDS / a.period) / kit_bpm;
        out.push(format!(
            "  Kit.ClubLife.Tempo {}: difference {} BPM, fold {}",
            fixed(kit_bpm, TWO, false),
            fixed(SECONDS / a.period - kit_bpm, TWO, true),
            fold_label(ratio)
        ));
    }
    out.push(format!(
        "  band lag {} s, bar phase {} (margin {}), phrase offset {}, beat agreement {}, rms known {}, confidence {}",
        fixed(a.lag, TWO, false),
        a.downbeat,
        fixed(a.bar_margin, TWO, false),
        a.phrase,
        fixed(a.agreement, TWO, false),
        fixed(a.rms_share, TWO, false),
        fixed(a.confidence, TWO, false),
    ));
    let sections: Vec<String> = a
        .sections
        .iter()
        .map(|s| {
            let energy = s.energy.map_or("-".to_owned(), |e| fixed(e, TWO, false));
            format!("{} {} {energy}", fixed(knots[s.start], TWO, false), s.label)
        })
        .collect();
    out.push(format!("  sections: {}", sections.join(", ")));
    let (drops, breaks) = derived_events(a);
    let cues = kit.cues.get(&a.key).map_or("", String::as_str);
    let mut entries: Vec<Vec<&str>> = Vec::new();
    for e in cues.split(',').filter(|e| !py::strip(e).is_empty()) {
        entries.push(py::split_words(e).collect());
    }
    for (kind, derived) in [(CUE_DROP, &drops), (CUE_BREAK, &breaks)] {
        let mut cue_times = Vec::new();
        for e in &entries {
            let (Some(time), Some(word)) = (e.first(), e.get(1)) else {
                return err(format!("{}: a cue map entry {e:?} has no kind", a.key));
            };
            if *word == kind {
                let Some(t) = py::float(time) else {
                    return err(format!("{}: a cue map time {time} is not a number", a.key));
                };
                cue_times.push(t);
            }
        }
        let rows: Vec<String> = cue_times
            .iter()
            .map(|&t| match nearest(derived, t) {
                Some(near) if (near - t).abs() <= MATCH_WINDOW => {
                    format!("{} {}", fixed(t, TWO, false), fixed(near - t, TWO, true))
                }
                _ => format!("{} unmatched", fixed(t, TWO, false)),
            })
            .collect();
        let extra: Vec<String> = derived
            .iter()
            .filter(|&&d| cue_times.iter().all(|t| (d - t).abs() > MATCH_WINDOW))
            .map(|&d| fixed(d, TWO, false))
            .collect();
        let or_none = |v: Vec<String>| {
            if v.is_empty() {
                NONE_TEXT.to_owned()
            } else {
                v.join(", ")
            }
        };
        out.push(format!("  cue {kind}s (time, derived - cue s): {}", or_none(rows)));
        out.push(format!(
            "    derived {kind}s with no cue within {} s: {}",
            fixed(MATCH_WINDOW, 0, false),
            or_none(extra)
        ));
    }
    Ok(out)
}

/// The gap-bin line: each curve's empty bins before and after the gap fill.
#[must_use]
pub fn gap_line(a: &Analysis) -> String {
    let counts: Vec<String> = a
        .gap_bins
        .iter()
        .map(|(name, before, after)| format!("{name} {before} -> {after}"))
        .collect();
    format!("  gap bins (before -> after the fill): {}", counts.join(", "))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn folds_pick_the_nearest() {
        assert_eq!(fold_label(1.9), "double");
        assert_eq!(fold_label(0.6), "half");
        assert_eq!(fold_label(1.1), "same");
    }

    #[test]
    fn nearest_keeps_the_first_of_a_tie() {
        assert_eq!(nearest(&[1.0, 3.0], 2.0), Some(1.0));
        assert_eq!(nearest(&[], 2.0), None);
    }
}
