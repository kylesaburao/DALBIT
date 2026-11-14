//! Registers show venues' songs (brief 41 item 17, brief 42, docs/ops/adding-music.md): receives the band logger's
//! logs, keeps each complete one in the committed logs folder and regenerates Show/TrackData and HallTrackData from
//! them.
//!
//! Run from inside the repo, before the relay starts in TestPlace2:
//!
//! ```text
//! cargo run -q --release --manifest-path tools/rs/Cargo.toml -p registersongs -- [--port N] [--dry-run]
//! ```
//!
//! 1. It prints the keys the logger logs by default: every key on every show venue's lists
//!    (`trackanalysis::inputs::venue_keys`, VenueLists' order) with no analysis in TrackData.luau, in that order, and
//!    how many groups of the logger's [`GROUP_SIZE`] that makes. With `--dry-run` it stops there.
//! 2. It runs [`RECV`] (Python, isolated mode) into a new scratch folder outside the repo until the logger's summary
//!    [`DONE_FILE`] lands. Then run the relay and the logger in TestPlace2 (adding-music.md); recv.py ends on its own
//!    once the logger has posted its summary, so this command waits for it in the foreground. A failed recv.py ends
//!    the run (exit 1).
//! 3. Each key the summary names with no lost batch has its `<key>.csv` copied into [`LOGS`] (replacing an earlier log
//!    of that key). A key with lost batches after the logger's re-logs, one that never loaded, or one whose file
//!    didn't arrive is left out with a WARN, keeps its earlier log if it had one, and is selected again by the next
//!    run. A summary line that doesn't read is warned and skipped.
//! 4. It runs the trackanalysis crate in process on [`LOGS`] and [`HALL_LOGS`], which writes TrackData for every
//!    listed key that has a log and HallTrackData for the hall's, and prints the checks to run after it ([`CHECKS`]).
//!
//! `--port` is recv.py's (default its PORT); a different one must also be set as the relay's PORT. The scratch folder
//! is kept and its path printed, so a lost log can be looked at. A bad argument prints the usage to stderr and exits 2.

pub mod keep;
pub mod keys;
pub mod scratch;
pub mod summary;

/// The tool's name in its messages.
pub const TOOL: &str = "register_songs";
/// The receiver, repo-relative: the relay posts each log to it.
pub const RECV: &str = "docs/detail-notes/eclipse-cues/tools/recv.py";
/// The interpreter recv.py runs under, in isolated mode ([`PYTHON_ISOLATED`]).
pub const PYTHON: &str = "python3";
pub const PYTHON_ISOLATED: &str = "-I";
/// recv.py's option that ends it after a post to the named file.
pub const RECV_UNTIL: &str = "--until";
/// The committed band logs, repo-relative.
pub const LOGS: &str = "docs/detail-notes/eclipse-cues/bands";
/// The hall's committed band logs, repo-relative.
pub const HALL_LOGS: &str = "docs/detail-notes/eclipse-cues/hall-bands";
/// The logger's summary file: log_tracks.client.luau's DONE_FILE.
pub const DONE_FILE: &str = "ALL-DONE.txt";
/// A log's file suffix after its key: log_tracks.client.luau's FILE_SUFFIX.
pub const LOG_SUFFIX: &str = ".csv";
/// The tracks the logger samples at once: log_tracks.client.luau's GROUP_SIZE, for the printed group count.
pub const GROUP_SIZE: usize = 3;
/// The scratch folder's name prefix.
pub const SCRATCH_PREFIX: &str = "register_songs-";
/// The checks to run after a registration, from the repo root.
pub const CHECKS: [&str; 4] = [
    "python3 studio/gates/luau_bundle.py studio/club/tests/show/trackdata.luau kit studio/npc/tests/kit.luau",
    "luau studio/club/tests/show/trackcodec.luau",
    "stylua --check studio/club/client/Show/TrackData.luau",
    "stylua --check studio/club/client/HallTrackData.luau",
];
/// The run's last line.
pub const DONE: &str = "DONE";
