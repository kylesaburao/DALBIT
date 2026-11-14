//! The method's constants, each under its Python name with its line in
//! `docs/detail-notes/show-control/tools/track_analysis.py` (`tests/drift.rs` holds them to that file while it
//! exists). The curves' hop is per output ([`crate::config`]).

/// stylua.toml column_width (track_analysis.py:108).
pub const COLUMN_WIDTH: usize = 120;
/// stylua.toml indent_width, the width StyLua counts a tab as (track_analysis.py:109).
pub const TAB_WIDTH: usize = 4;
/// Seconds a minute, for BPM (track_analysis.py:110).
pub const SECONDS: f64 = 60.0;
/// Decibels per decade of an amplitude level (track_analysis.py:111).
pub const DB: f64 = 20.0;

/// The band logger's row (track_analysis.py:115).
pub const COLUMNS: [&str; 7] = ["t", "rms", "peak", "bass", "mid", "high", "wall"];
/// The level columns a row keeps, `COLUMNS[1:6]` (track_analysis.py:250).
pub const LEVELS: std::ops::Range<usize> = 1..6;
/// s: the onset envelope's cell, about one audio block of the logger's levels (track_analysis.py:116).
pub const GRID: f64 = 0.01;
/// s: a missing span up to this is the block spacing's jitter, interpolated; longer is a gap (track_analysis.py:117).
pub const HOLE_MAX: f64 = 0.05;
/// s: the furthest the bands may trail the rms (track_analysis.py:118).
pub const LAG_MAX: f64 = 0.1;
/// s: the candidate beats' spacing (track_analysis.py:119).
pub const TEMPO_STEP: f64 = 0.00005;
/// Share: a phrase's local beat is searched this far either side of the track's beat (track_analysis.py:120).
pub const TEMPO_SWING: f64 = 0.02;
/// Share: the local beat's candidate spacing (track_analysis.py:122).
pub const LOCAL_STEP: f64 = 0.0005;
/// A window's best comb against its candidates' mean: under it the window has no steady kick (track_analysis.py:123).
pub const LOCAL_CONTRAST: f64 = 2.0;
/// Windows in the local beat's median filter (track_analysis.py:124).
pub const LOCAL_MEDIAN: usize = 5;
/// Cells either side of the comb's triangular smoothing (track_analysis.py:125).
pub const SMOOTH_CELLS: usize = 2;
/// s: the integrated grid's largest distance from a straight line past which the tempo clearly changes
/// (track_analysis.py:126).
pub const DRIFT_CLEAR: f64 = 0.05;
/// Share: the drifting knots replace the constant ones only when their comb is this much stronger
/// (track_analysis.py:128).
pub const DRIFT_GAIN: f64 = 0.03;
/// s: the beat phase's candidate spacing (track_analysis.py:131).
pub const PHASE_STEP: f64 = 0.001;
/// Beats: a window whose local beat lies within this of a knot agrees with the knots (track_analysis.py:132).
pub const PHASE_TOL: f64 = 0.125;
/// Beats either side of a beat in the bar phase's bass energy change (track_analysis.py:133).
pub const CHANGE_BEATS: [usize; 2] = [2, 4];
/// Bars either side of a bar line in the section novelty (track_analysis.py:135).
pub const NOVELTY_BARS: usize = 2;
/// Bars: a shorter step is a fill, not a section (track_analysis.py:136).
pub const MIN_SECTION_BARS: usize = 2;
/// Picker steps under the loudest section that still read as high (track_analysis.py:137).
pub const HIGH_MARGIN_STEPS: f64 = 2.0;
/// Picker steps under the loudest section from which a section reads as a breakdown (track_analysis.py:138).
pub const BREAK_MARGIN_STEPS: f64 = 3.0;
/// The rms curve's energy: a quiet track's loudest section is no drop (track_analysis.py:139).
pub const DROP_MIN_ENERGY: f64 = 0.5;
/// Share: a section, curve or band with less known is unknown or missing (track_analysis.py:140).
pub const MIN_COVERAGE: f64 = 0.5;
/// dB from energy 0 to 1 (track_analysis.py:142).
pub const ENERGY_SPAN_DB: f64 = 24.0;
/// dBFS at energy 1 per measured curve, fixed for every track (track_analysis.py:147).
pub const CEIL_DB: [(&str, f64); 4] = [("rms", -6.0), ("bass", -6.0), ("mid", -14.0), ("high", -20.0)];
/// The curves' units (track_analysis.py:148).
pub const UNITS: &str = "energy";
/// The quantiles of a beat's drive levels whose spread is its pulse (track_analysis.py:149).
pub const PULSE_HIGH: f64 = 0.9;
pub const PULSE_LOW: f64 = 0.1;
/// The share of the drive band's energy a beatless stretch keeps (track_analysis.py:151).
pub const PULSE_FLOOR: f64 = 0.5;
/// s: a cue map entry further than this from every derived boundary of its kind is unmatched (track_analysis.py:153).
pub const MATCH_WINDOW: f64 = 4.0;
/// A revision is the CRC-32 of the track's emitted analysis (track_analysis.py:154).
pub const TRACK_REVISION_BITS: u32 = 0xFFFF_FFFF;

/// The peak-hold ratio that marks a step: the cue picker's STEP (docs/detail-notes/eclipse-cues/tools/pick.py:35,
/// read by track_analysis.py:221).
pub const STEP: f64 = 1.3;

/// The rms column and curve: the level every track has (track_analysis.py's "rms").
pub const RMS: &str = "rms";
/// The bass column and curve: the beat's drive where it is known (track_analysis.py's "bass").
pub const BASS: &str = "bass";
/// The ShowNames.Curve field of the curve the analysis derives rather than measures (track_analysis.py:1095).
pub const ENERGY_FIELD: &str = "Energy";
/// The cue maps' kinds the report compares (track_analysis.py:1046).
pub const CUE_DROP: &str = "drop";
pub const CUE_BREAK: &str = "break";
/// The section labels the analysis assigns, ShowNames.SectionLabel values (track_analysis.py:595-632).
pub const LABEL_DROP: &str = "drop";
pub const LABEL_MAIN: &str = "main";
pub const LABEL_INTRO: &str = "intro";
pub const LABEL_OUTRO: &str = "outro";
pub const LABEL_BREAKDOWN: &str = "breakdown";
pub const LABEL_BUILD: &str = "build";
pub const LABEL_UNKNOWN: &str = "unknown";
/// The ShowNames.Reason value of a missing curve or an unknown section's energy (track_analysis.py:789, 876).
pub const REASON_UNKNOWN: &str = "unknown";

/// The step between sections in dB: `DB * log10(STEP)` (track_analysis.py:221).
#[must_use]
pub fn step_db() -> f64 {
    DB * STEP.log10()
}

/// The dB under the loudest section that still reads as high (track_analysis.py:222).
#[must_use]
pub fn high_margin_db() -> f64 {
    HIGH_MARGIN_STEPS * step_db()
}

/// The dB under the loudest section from which a section reads as a breakdown (track_analysis.py:223).
#[must_use]
pub fn break_margin_db() -> f64 {
    BREAK_MARGIN_STEPS * step_db()
}
