//! Each output's settings: where it is written, the curves' hop and the gap-fill span, and the generator and command
//! its header names. The two outputs are set apart so either can change alone.

/// The generator and run command the written files' headers name.
pub const HEADER_GENERATOR: &str = "tools/rs/trackanalysis";
pub const HEADER_RUN: &str = "cargo run -q --release --manifest-path tools/rs/Cargo.toml -p trackanalysis --";
/// The hall's band-log folder, repo-relative: its header's command names it as the second folder, and its header names
/// the logs by it.
pub const HALL_FOLDER_ARG: &str = "docs/detail-notes/eclipse-cues/hall-bands";
pub const HALL_SOURCE: &str = HALL_FOLDER_ARG;

/// One output's settings.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Output {
    /// The module's name in the run's lines.
    pub name: &'static str,
    /// The file written, repo-relative.
    pub path: &'static str,
    /// s: the curves' hop, one value per hop from the start.
    pub hop: f64,
    /// s: the gap-fill span, or `None` for no fill. A run of bins with no rows, between two bins with rows, at most
    /// this long is filled linearly from those two bins; a longer run, or one at an end, stays a gap. The span may be
    /// at most one bar at the fastest crate tempo (Kit.ClubLife.BarBeats beats at the top of
    /// Kit.ClubLife.B2B.TempoRange), so a fill can't erase a real musical break: a longer span is a config error
    /// ([`crate::analyse::gap_span_cap`]).
    pub gap_span: Option<f64>,
}

/// The show venues' analyses (Show/TrackData.luau).
pub const TRACK_DATA: Output = Output {
    name: "TrackData",
    path: "studio/club/client/Show/TrackData.luau",
    hop: 0.125,
    // A fill shorter than one bar at the fastest crate tempo can't erase a real musical break, so the span stays under
    // that cap (`crate::analyse::gap_span_cap`, checked on every run).
    gap_span: Some(0.6),
};

/// The hall's Dj zone tracks' analyses, beside Show/ since the saved show data hashes every file in Show/.
pub const HALL_TRACK_DATA: Output = Output {
    name: "HallTrackData",
    path: "studio/club/client/HallTrackData.luau",
    hop: 0.125,
    // A fill shorter than one bar at the fastest crate tempo can't erase a real musical break, so the span stays under
    // that cap (`crate::analyse::gap_span_cap`, checked on every run).
    gap_span: Some(0.6),
};
