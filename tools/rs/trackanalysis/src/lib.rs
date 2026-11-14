//! `trackanalysis`: derives each show venue's track analysis from its band log and writes
//! `studio/club/client/Show/TrackData.luau`, and with a second folder the hall's Dj zone tracks' into
//! `studio/club/client/HallTrackData.luau`; on stdout, the comparison report against Kit.ClubLife.Tempo and the cue
//! maps. `docs/detail-notes/show-control/tools/track_analysis.py` ported whole: at each output's hop (`config`) its
//! outputs and report are the Python's byte for byte. Run from the repo root (the repo is the working folder's git top
//! folder; `luau` on PATH):
//!
//! ```text
//! cargo run -q --release --manifest-path tools/rs/Cargo.toml -p trackanalysis -- [--check] [--gaps] <folder of band logs> [<folder of the hall's band logs>]
//! ```
//!
//! - The logs are one `<key>.csv` per listed key (rows `t,rms,peak,bass,mid,high,wall`, written by
//!   docs/detail-notes/eclipse-cues/tools/recv.py from the band logger); the committed TrackData comes from
//!   docs/detail-notes/eclipse-cues/bands. The venue keys are every Kit.ShowVenues entry's club and hard sets in
//!   VenueLists' order, and the hall's are Kit.Sound.Playlists.Dj then Kit.Sound.Party.Dj, each printed by its key
//!   printer (studio/club/tests/show/venuekeys.luau, hallkeys.luau) from Kit evaluated by `luau` (`bundle`).
//! - An output has an analysis for every listed key with a usable log; the hall's file is written only when one
//!   of its keys has a log. Two runs on the same logs write byte-identical files.
//! - `--check` writes nothing: it compares each output with the committed file and prints `PASS` or `FAIL` for it,
//!   exiting 1 on a `FAIL`. `--gaps` adds each track's gap-bin line (each curve's empty bins before and after the
//!   output's gap fill) to the report.
//! - Inputs, each from its home: Kit (`inputs`: ClubLife's tempo range, beats, tempos and cue maps, Detail.CLUB_QUIET),
//!   ShowNames' label, curve and reason names, TrackCodec's alphabet and widths, and the cue picker's step ratio
//!   (`consts::STEP`).
//!
//! The method (track_analysis.py's docstring gives it in full), one module each: the log (`log`), onset envelopes and
//! the FFT (`envelope`), the beat and its drift (`beats`), bars, boundaries and labelled sections (`sections`), the
//! curves on the absolute energy scale with the musical energy and the gap fill (`curves`), one track (`analyse`), the
//! Luau file (`luau`) and the report (`report`). Python's arithmetic is kept step for step (`py`: its compensated
//! `sum`, `pow`, `round`, `repr` and `%`-formatting), so the bits match.

pub mod analyse;
pub mod beats;
pub mod bundle;
pub mod config;
pub mod consts;
pub mod curves;
pub mod envelope;
pub mod error;
pub mod inputs;
pub mod log;
pub mod luau;
pub mod py;
pub mod report;
pub mod run;
pub mod sections;
