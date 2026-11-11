//! Text pieces of the screen: durations and aligned tables.

/// Seconds per minute, hour and day.
const MINUTE: u64 = 60;
const HOUR: u64 = 60 * MINUTE;
const DAY: u64 = 24 * HOUR;
/// Units after each part of a duration.
const SECONDS_UNIT: &str = "s";
const MINUTES_UNIT: &str = "m";
const HOURS_UNIT: &str = "h";
const DAYS_UNIT: &str = "d";
/// Between a table's columns.
pub const COLUMN_GAP: &str = "  ";
/// Starts each row of a block.
pub const ROW_INDENT: &str = "  ";

/// A duration in its two largest units: `45s`, `12m05s`, `3h07m`, `2d04h`.
pub fn duration(seconds: u64) -> String {
    if seconds < MINUTE {
        format!("{seconds}{SECONDS_UNIT}")
    } else if seconds < HOUR {
        format!(
            "{}{MINUTES_UNIT}{:02}{SECONDS_UNIT}",
            seconds / MINUTE,
            seconds % MINUTE
        )
    } else if seconds < DAY {
        format!(
            "{}{HOURS_UNIT}{:02}{MINUTES_UNIT}",
            seconds / HOUR,
            seconds % HOUR / MINUTE
        )
    } else {
        format!("{}{DAYS_UNIT}{:02}{HOURS_UNIT}", seconds / DAY, seconds % DAY / HOUR)
    }
}

/// The rows as lines, each starting with [`ROW_INDENT`], with every column but the last padded to its widest cell
/// and joined by [`COLUMN_GAP`]; trailing spaces trimmed.
pub fn table(rows: &[Vec<String>]) -> Vec<String> {
    let columns = rows.iter().map(Vec::len).max().unwrap_or(0);
    let widths: Vec<usize> = (0..columns)
        .map(|column| {
            rows.iter()
                .filter_map(|row| row.get(column))
                .map(|cell| cell.chars().count())
                .max()
                .unwrap_or(0)
        })
        .collect();
    rows.iter()
        .map(|row| {
            let cells: Vec<String> = row
                .iter()
                .zip(&widths)
                .map(|(cell, width)| format!("{cell:width$}"))
                .collect();
            format!("{ROW_INDENT}{}", cells.join(COLUMN_GAP)).trim_end().to_owned()
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn durations() {
        assert_eq!(duration(0), "0s");
        assert_eq!(duration(59), "59s");
        assert_eq!(duration(725), "12m05s");
        assert_eq!(duration(3 * 3600 + 7 * 60 + 5), "3h07m");
        assert_eq!(duration(2 * 86_400 + 4 * 3600), "2d04h");
    }

    #[test]
    fn aligns_columns() {
        let rows = vec![
            vec!["a".to_owned(), "long".to_owned(), "x".to_owned()],
            vec!["bbb".to_owned(), "s".to_owned(), String::new()],
        ];
        assert_eq!(table(&rows), vec!["  a    long  x", "  bbb  s"]);
    }
}
