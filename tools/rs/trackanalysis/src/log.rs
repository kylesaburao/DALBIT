//! A band log: its rows `t,rms,peak,bass,mid,high,wall` read, deduplicated by text and sorted by t
//! (track_analysis.py `load_log`, `shifted`, `coverage`).

use std::collections::HashSet;
use std::fs;
use std::path::Path;

use crate::consts::{COLUMNS, LEVELS};
use crate::error::{Error, Result};
use crate::py;

/// A (time, level) point of one column.
pub type Point = (f64, f64);

/// One row: its time and its level columns (`COLUMNS[1:6]`), each `None` where the field is empty.
#[derive(Clone, Debug, PartialEq)]
pub struct Row {
    pub t: f64,
    pub levels: [Option<f64>; LEVELS.end - LEVELS.start],
}

/// The rows of the log at `path`, sorted by t, and how many lines were skipped (headers, torn lines, repeats).
pub fn load(path: &Path) -> Result<(Vec<Row>, usize)> {
    let text = fs::read_to_string(path).map_err(|e| Error(format!("cannot read {}: {e}", path.display())))?;
    Ok(parse(&text))
}

/// The rows of a log's text and the count of lines skipped.
#[must_use]
pub fn parse(text: &str) -> (Vec<Row>, usize) {
    let mut seen: HashSet<&str> = HashSet::new();
    let mut rows = Vec::new();
    let mut skipped = 0;
    for line in py::file_lines(text) {
        let text = py::strip(line);
        let fields: Vec<&str> = text.split(',').collect();
        if fields.len() != COLUMNS.len() || seen.contains(text) {
            skipped += 1;
            continue;
        }
        let values: Option<Vec<Option<f64>>> = fields
            .iter()
            .map(|x| {
                if x.is_empty() {
                    Some(None)
                } else {
                    py::float(x).map(Some)
                }
            })
            .collect();
        let Some(values) = values else {
            skipped += 1;
            continue;
        };
        let (Some(t), Some(_)) = (values[0], values[LEVELS.start]) else {
            skipped += 1;
            continue;
        };
        seen.insert(text);
        let mut levels = [None; LEVELS.end - LEVELS.start];
        levels.copy_from_slice(&values[LEVELS]);
        rows.push(Row { t, levels });
    }
    // stable, and equal times (0.0 and -0.0 too) keep their order, as Python's sort keeps them
    rows.sort_by(|a, b| a.t.partial_cmp(&b.t).unwrap_or(std::cmp::Ordering::Equal));
    (rows, skipped)
}

/// The index in [`Row::levels`] of a level column.
#[must_use]
pub fn level_index(column: &str) -> Option<usize> {
    COLUMNS[LEVELS].iter().position(|c| *c == column)
}

/// (t, level) of one column's known rows, moved earlier by `lag`.
#[must_use]
pub fn shifted(rows: &[Row], column: usize, lag: f64) -> Vec<Point> {
    rows.iter()
        .filter_map(|r| r.levels[column].map(|v| (r.t - lag, v)))
        .collect()
}

/// The share of `hop` bins in `[0, duration)` (at least one bin) that hold a point.
#[must_use]
pub fn coverage(points: &[Point], duration: f64, hop: f64) -> f64 {
    let n = (duration / hop).ceil().max(1.0);
    let cells: HashSet<i64> = points
        .iter()
        .filter(|(t, _)| 0.0 <= *t && *t < n * hop)
        .map(|(t, _)| py::int(t / hop))
        .collect();
    cells.len() as f64 / n
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn skips_headers_torn_lines_and_repeats_and_sorts() {
        let text = "t,rms,peak,bass,mid,high,wall\n2,0.1,0.2,,0.3,0.4,9\n1,0.5,0.6,0.7,0.8,0.9,9\n2,0.1,0.2,,0.3,0.4,9\n3,,1,1,1,1,9\n4,1\n";
        let (rows, skipped) = parse(text);
        assert_eq!(skipped, 4);
        assert_eq!(rows.iter().map(|r| r.t).collect::<Vec<_>>(), vec![1.0, 2.0]);
        assert_eq!(rows[1].levels, [Some(0.1), Some(0.2), None, Some(0.3), Some(0.4)]);
    }
}
