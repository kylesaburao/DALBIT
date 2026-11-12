//! Sizes and the printed lines: a deletion names the target's exact path and its size, human-readable and in bytes;
//! the summary gives the totals before and after, the bytes freed and the cap.

use std::io;
use std::path::Path;

/// A decimal kilobyte: sizes print in decimal units, as the cap is named.
pub const KB: u64 = 1000;
/// A decimal megabyte.
pub const MB: u64 = KB * KB;
/// A decimal gigabyte.
pub const GB: u64 = MB * KB;
/// A decimal terabyte.
pub const TB: u64 = GB * KB;
/// Each line's start.
pub const PREFIX: &str = "mtargets: ";
/// The units [`human`] picks from, largest first.
const UNITS: [(u64, &str); 4] = [(TB, "TB"), (GB, "GB"), (MB, "MB"), (KB, "KB")];

/// A run's totals.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub struct Summary {
    /// The targets found.
    pub count: usize,
    /// Their bytes before the run.
    pub before: u64,
    /// Their bytes after it.
    pub after: u64,
    /// The cap.
    pub cap: u64,
    /// The targets deleted.
    pub deleted: usize,
}

/// `bytes` in the largest unit it reaches, to one decimal (`30.0 GB`), or in bytes below a kilobyte (`512 B`).
pub fn human(bytes: u64) -> String {
    UNITS
        .iter()
        .find(|(unit, _)| bytes >= *unit)
        .map(|(unit, name)| format!("{:.1} {name}", bytes as f64 / *unit as f64))
        .unwrap_or_else(|| format!("{bytes} B"))
}

/// `30.0 GB (30000000000 bytes)`.
fn sized(bytes: u64) -> String {
    format!("{} ({bytes} bytes)", human(bytes))
}

/// `mtargets: deleted <path> (<human>, <bytes> bytes)`.
pub fn deleted_line(path: &Path, bytes: u64) -> String {
    format!("{PREFIX}deleted {} ({}, {bytes} bytes)", path.display(), human(bytes))
}

/// `mtargets: could not delete <path>: <error>`.
pub fn failed_line(path: &Path, error: &io::Error) -> String {
    format!("{PREFIX}could not delete {}: {error}", path.display())
}

/// `mtargets: <n> targets, <before> before, <after> after, freed <freed> in <k> deletions; cap <cap>`, each size as
/// `<human> (<bytes> bytes)`, and `; still over the cap: nothing else is idle` when it is.
pub fn summary_line(s: &Summary) -> String {
    let mut line = format!(
        "{PREFIX}{} targets, {} before, {} after, freed {} in {} deletions; cap {}",
        s.count,
        sized(s.before),
        sized(s.after),
        sized(s.before.saturating_sub(s.after)),
        s.deleted,
        sized(s.cap)
    );
    if s.after > s.cap {
        line.push_str("; still over the cap: nothing else is idle");
    }
    line
}
