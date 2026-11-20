//! The method's constants, each with its reason. The curves' hop is per output ([`crate::config`]).

/// stylua.toml column_width.
pub const COLUMN_WIDTH: usize = 120;
/// stylua.toml indent_width, the width StyLua counts a tab as.
pub const TAB_WIDTH: usize = 4;
/// Seconds a minute, for BPM.
pub const SECONDS: f64 = 60.0;
/// Decibels per decade of an amplitude level.
pub const DB: f64 = 20.0;

/// The band logger's row.
pub const COLUMNS: [&str; 7] = ["t", "rms", "peak", "bass", "mid", "high", "wall"];
/// The level columns a row keeps, `COLUMNS[1:6]`.
pub const LEVELS: std::ops::Range<usize> = 1..6;
/// s: the onset envelope's cell, about one audio block of the logger's levels.
pub const GRID: f64 = 0.01;
/// s: a missing span up to this is the block spacing's jitter, interpolated; longer is a gap.
pub const HOLE_MAX: f64 = 0.05;
/// s: the furthest the bands may trail the rms.
pub const LAG_MAX: f64 = 0.1;
/// s: the candidate beats' spacing.
pub const TEMPO_STEP: f64 = 0.00005;
/// Share: a phrase's local beat is searched this far either side of the track's beat.
pub const TEMPO_SWING: f64 = 0.02;
/// Share: the local beat's candidate spacing.
pub const LOCAL_STEP: f64 = 0.0005;
/// A window's best comb against its candidates' mean: under it the window has no steady kick.
pub const LOCAL_CONTRAST: f64 = 2.0;
/// Windows in the local beat's median filter.
pub const LOCAL_MEDIAN: usize = 5;
/// Cells either side of the comb's triangular smoothing.
pub const SMOOTH_CELLS: usize = 2;
/// s: the integrated grid's largest distance from a straight line past which the tempo clearly changes.
pub const DRIFT_CLEAR: f64 = 0.05;
/// Share: the drifting knots replace the constant ones only when their comb is this much stronger.
pub const DRIFT_GAIN: f64 = 0.03;
/// s: the beat phase's candidate spacing.
pub const PHASE_STEP: f64 = 0.001;
/// Beats: a window whose local beat lies within this of a knot agrees with the knots.
pub const PHASE_TOL: f64 = 0.125;
/// Beats either side of a beat in the bar phase's bass energy change.
pub const CHANGE_BEATS: [usize; 2] = [2, 4];
/// The quantile of a feature over the track's bars that is its groove level: the level the track runs at, above its
/// breakdowns and under its few loudest bars.
pub const GROOVE_QUANTILE: f64 = 0.75;
/// dB under the groove's rms from which a bar is low: past a fill's dip, inside the groove's own bar-to-bar spread.
pub const LEVEL_DB: f64 = 3.0;
/// dB under the groove's bass from which a bar is low: wider than the rms's, since the bass line moves more.
pub const BASS_DB: f64 = 4.0;
/// The share of the groove's kick under which a bar is low: the kick is out, not just lighter.
pub const KICK_SHARE: f64 = 0.5;
/// The share of the groove's kick under which a bar's kick is out; from there to KICK_SHARE the kick is lighter under
/// a fuller bass line (a groove's lighter bars measure a quarter to a half of its kick, a kickless bar under a tenth).
pub const KICK_OUT_SHARE: f64 = 0.2;
/// The share of the grooves' bars that are fills at the groove's level past which the kick is striped (on a few bars,
/// off a few, as the groove's own pattern) and the level alone decides: a track's ordinary fills are under a tenth.
pub const STRIPE_SHARE: f64 = 0.15;
/// Bars: an unknown run up to this between known bars is a hole in the log, read as the bar before it.
pub const GAP_BARS: usize = 1;
/// The groove's kick under which the kick tells nothing (a track whose bass holds through the beat): its bars are
/// judged by level alone.
pub const KICK_MIN: f64 = 0.15;
/// Bars either side of a bar whose kicks set its local phase reference: two phrases, over which a drifting grid
/// moves the kick little.
pub const KICK_REF_BARS: usize = 16;
/// Bars: the shortest low run that is a breakdown; a shorter one is a fill inside its groove (brief 76 item 28).
pub const MIN_BREAK_BARS: usize = 8;
/// Bars a drop lasts from the kick's return; the groove after it is main (brief 76 item 28).
pub const DROP_BARS: usize = 8;
/// dB under a steady track's loudest DROP_BARS bars within which the loudest such bars that start a phrase are its
/// drop instead: about the groove's bar-to-bar spread, inside which the phrase line is the better place to cut.
pub const PEAK_SNAP_DB: f64 = 1.0;
/// Full bars at a groove's start whose mean rms is its landing.
pub const LAND_BARS: usize = 4;
/// dB under the groove's rms within which a landing is a drop: the track comes back at full level, not part way.
pub const LAND_DB: f64 = 1.5;
/// Bars a build may last at a breakdown's end, the shortest first.
pub const BUILD_BARS: [usize; 3] = [4, 8, 16];
/// dB the highs rise across a build (a riser or a snare roll opening up).
pub const BUILD_HIGH_DB: f64 = 6.0;
/// dB the rms rises across a build.
pub const BUILD_RMS_DB: f64 = 3.0;
/// dB a quarter of a build may fall under the quarter before it: the bars' own spread, under which the rise is still
/// one rise and not a step followed by a plateau.
pub const BUILD_SLACK_DB: f64 = 1.0;
/// Phrases an outro lasts at most; a longer low run at the end is a breakdown before it.
pub const OUTRO_PHRASES: usize = 2;
/// Share: a section, curve or band with less known is unknown or missing.
pub const MIN_COVERAGE: f64 = 0.5;
/// dB from energy 0 to 1.
pub const ENERGY_SPAN_DB: f64 = 24.0;
/// dBFS at energy 1 per measured curve, fixed for every track.
pub const CEIL_DB: [(&str, f64); 4] = [("rms", -6.0), ("bass", -6.0), ("mid", -14.0), ("high", -20.0)];
/// The curves' units.
pub const UNITS: &str = "energy";
/// The quantiles of a beat's drive levels whose spread is its pulse.
pub const PULSE_HIGH: f64 = 0.9;
pub const PULSE_LOW: f64 = 0.1;
/// The share of the drive band's energy a beatless stretch keeps.
pub const PULSE_FLOOR: f64 = 0.5;
/// s: a cue map entry further than this from every derived boundary of its kind is unmatched.
pub const MATCH_WINDOW: f64 = 4.0;
/// A revision is the CRC-32 of the track's emitted analysis.
pub const TRACK_REVISION_BITS: u32 = 0xFFFF_FFFF;

/// The rms column and curve: the level every track has.
pub const RMS: &str = "rms";
/// The bass column and curve: the beat's drive where it is known.
pub const BASS: &str = "bass";
/// The mid and high columns and curves.
pub const MID: &str = "mid";
pub const HIGH: &str = "high";
/// The ShowNames.Curve field of the curve the analysis derives rather than measures.
pub const ENERGY_FIELD: &str = "Energy";
/// The cue maps' kinds the report compares.
pub const CUE_DROP: &str = "drop";
pub const CUE_BREAK: &str = "break";
/// The section labels the analysis assigns, ShowNames.SectionLabel values.
pub const LABEL_DROP: &str = "drop";
pub const LABEL_MAIN: &str = "main";
pub const LABEL_INTRO: &str = "intro";
pub const LABEL_OUTRO: &str = "outro";
pub const LABEL_BREAKDOWN: &str = "breakdown";
pub const LABEL_BUILD: &str = "build";
pub const LABEL_UNKNOWN: &str = "unknown";
/// The ShowNames.Reason value of a missing curve or an unknown section's energy.
pub const REASON_UNKNOWN: &str = "unknown";
