//! The comparison report against Kit.ClubLife.Tempo and the cue maps, and the optional gap-bin line.

use crate::analyse::Analysis;
use crate::consts::{
    CUE_BREAK, CUE_DROP, KICK_MIN, LABEL_BREAKDOWN, LABEL_BUILD, LABEL_DROP, LABEL_INTRO, LABEL_MAIN, LABEL_OUTRO,
    MATCH_WINDOW, SECONDS,
};
use crate::error::{Result, err};
use crate::inputs::KitValues;
use crate::py::{self, fixed};
use crate::structure::{DropSource, State, quantile};

/// The tempo folds the report names, in the order a tie keeps.
const FOLDS: [(&str, f64); 3] = [("half", 0.5), ("same", 1.0), ("double", 2.0)];
/// Percent of a share.
const PERCENT: f64 = 100.0;
/// The report's decimals.
const TWO: usize = 2;
const ONE: usize = 1;
const NONE_TEXT: &str = "none";
/// The strips: digits per character, the dB under and over the groove a level strip spans, the highs' reference
/// quantile, how far over the groove's kick the kick strip reaches, and each label's character.
const STRIP_LEVELS: u32 = 10;
const STRIP_SPAN_DB: f64 = 12.0;
const STRIP_OVER_DB: f64 = 1.0;
const STRIP_HIGH_QUANTILE: f64 = 0.9;
const STRIP_KICK_OVER: f64 = 1.3;
const STRIP_LABELS: [(&str, char); 6] = [
    (LABEL_INTRO, 'i'),
    (LABEL_OUTRO, 'o'),
    (LABEL_BREAKDOWN, 'b'),
    (LABEL_BUILD, '/'),
    (LABEL_DROP, 'D'),
    (LABEL_MAIN, 'm'),
];
/// Bars either side of a cue map's drop within which a kick return hits it.
const HIT_BARS: f64 = 1.0;

/// The times of the kick's returns (a full run's start after a low run, and each drop's start), of the drops' starts
/// alone, and of the breaks (a low run's start after a full run).
fn derived_events(a: &Analysis) -> (Vec<f64>, Vec<f64>, Vec<f64>) {
    let time = |bar: usize| a.knots[a.edges[bar]];
    let drops: Vec<f64> = a
        .sections
        .iter()
        .filter(|s| s.label == LABEL_DROP)
        .map(|s| a.knots[s.start])
        .collect();
    let mut returns: Vec<f64> = a.structure.returns.iter().map(|&bar| time(bar)).collect();
    returns.extend(
        drops
            .iter()
            .filter(|d| !a.structure.returns.iter().any(|&bar| time(bar) == **d)),
    );
    returns.sort_by(f64::total_cmp);
    let states = &a.structure.states;
    let breaks = (1..states.len())
        .filter(|&i| states[i] == State::Low && states[i - 1] == State::Full)
        .map(time)
        .collect();
    (returns, drops, breaks)
}

/// One strip character per bar: `value` between `low` and `high` as a digit, a space where unknown.
fn strip(values: &[Option<f64>], low: f64, high: f64) -> String {
    values
        .iter()
        .map(|v| match v {
            Some(v) if high > low => {
                let level = ((v - low) / (high - low) * STRIP_LEVELS as f64).clamp(0.0, (STRIP_LEVELS - 1) as f64);
                char::from_digit(level as u32, STRIP_LEVELS).unwrap_or(' ')
            }
            _ => ' ',
        })
        .collect()
}

/// The per-bar strips: the rms, bass and highs against the groove, the kick, each bar's state and its label.
fn strips(a: &Analysis) -> Vec<String> {
    let (bars, st) = (&a.bars, &a.structure);
    let groove = st.groove;
    let against = |values: &[Option<f64>], top: Option<f64>| {
        top.map_or_else(
            || " ".repeat(values.len()),
            |top| strip(values, top - STRIP_SPAN_DB, top + STRIP_OVER_DB),
        )
    };
    let states: String = st
        .states
        .iter()
        .map(|s| match s {
            State::Full => '#',
            State::Low => '.',
            State::Unknown => ' ',
        })
        .collect();
    let mut labels = vec![' '; bars.len()];
    for span in &st.spans {
        let mark = STRIP_LABELS
            .iter()
            .find(|(label, _)| *label == span.label)
            .map_or('?', |m| m.1);
        labels[span.start..span.end].fill(mark);
    }
    let level = |x: Option<f64>| x.map_or(NONE_TEXT.to_owned(), |x| fixed(x, ONE, false));
    vec![
        format!(
            "  bars {}: groove rms {} dB, bass {} dB, kick {} ({})",
            bars.len(),
            level(groove.rms),
            level(groove.bass),
            groove.kick.map_or(NONE_TEXT.to_owned(), |k| fixed(k, TWO, false)),
            if groove.striped {
                "striped: level only"
            } else if groove.kick_reliable() {
                "reliable"
            } else {
                "weak: level only"
            },
        ),
        format!("    rms   {}", against(&bars.rms, groove.rms)),
        format!("    bass  {}", against(&bars.bass, groove.bass)),
        format!(
            "    high  {}",
            against(&bars.high, quantile(&bars.high, STRIP_HIGH_QUANTILE))
        ),
        format!(
            "    kick  {}",
            strip(
                &st.kick,
                0.0,
                groove.kick.map_or(KICK_MIN, |k| k.max(KICK_MIN)) * STRIP_KICK_OVER
            )
        ),
        format!("    full  {states}"),
        format!("    label {}", labels.iter().collect::<String>()),
    ]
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
    out.extend(strips(a));
    let sources: Vec<String> = a
        .structure
        .drops
        .iter()
        .map(|d| {
            let after = match d.source {
                DropSource::Intro => "after the intro",
                DropSource::Breakdown => "after a breakdown",
                DropSource::Loudest => {
                    "its peak, the loudest bars of its loudest full run (the track never breaks down)"
                }
            };
            format!("{} {after}", fixed(knots[a.edges[d.bar]], TWO, false))
        })
        .collect();
    out.push(format!(
        "  drops: {}",
        if sources.is_empty() {
            NONE_TEXT.to_owned()
        } else {
            sources.join(", ")
        }
    ));
    let (returns, drops, breaks) = derived_events(a);
    let cues = kit.cues.get(&a.key).map_or("", String::as_str);
    let mut entries: Vec<Vec<&str>> = Vec::new();
    for e in cues.split(',').filter(|e| !py::strip(e).is_empty()) {
        entries.push(py::split_words(e).collect());
    }
    let or_none = |v: Vec<String>| {
        if v.is_empty() {
            NONE_TEXT.to_owned()
        } else {
            v.join(", ")
        }
    };
    for (kind, derived) in [(CUE_DROP, &returns), (CUE_BREAK, &breaks)] {
        let cue_times = cue_times(a, &entries, kind)?;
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
        out.push(format!("  cue {kind}s (time, derived - cue s): {}", or_none(rows)));
        out.push(format!(
            "    derived {kind}s with no cue within {} s: {}",
            fixed(MATCH_WINDOW, 0, false),
            or_none(extra)
        ));
    }
    let cue_drops = cue_times(a, &entries, CUE_DROP)?;
    if !cue_drops.is_empty() {
        let bar = HIT_BARS * kit.bar_beats as f64 * (last - first) / (knots.len() - 1) as f64;
        let near = |t: f64, others: &[f64]| others.iter().any(|o| (o - t).abs() <= bar);
        let on_cue = |ours: &[f64]| ours.iter().filter(|&&t| near(t, &cue_drops)).count();
        let misses: Vec<String> = cue_drops
            .iter()
            .filter(|&&t| !near(t, &returns))
            .map(|&t| fixed(t, TWO, false))
            .collect();
        out.push(format!(
            "  cue drops hit within {} bar: {}/{}; drop starts on a cue {}/{}, kick returns on a cue {}/{}; misses: {}",
            fixed(HIT_BARS, 0, false),
            cue_drops.len() - misses.len(),
            cue_drops.len(),
            on_cue(&drops),
            drops.len(),
            on_cue(&returns),
            returns.len(),
            or_none(misses)
        ));
    }
    Ok(out)
}

/// The times of the cue map entries of `kind`.
fn cue_times(a: &Analysis, entries: &[Vec<&str>], kind: &str) -> Result<Vec<f64>> {
    let mut out = Vec::new();
    for e in entries {
        let (Some(time), Some(word)) = (e.first(), e.get(1)) else {
            return err(format!("{}: a cue map entry {e:?} has no kind", a.key));
        };
        if *word == kind {
            let Some(t) = py::float(time) else {
                return err(format!("{}: a cue map time {time} is not a number", a.key));
            };
            out.push(t);
        }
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
