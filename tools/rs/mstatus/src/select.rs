//! Which branches and jobs a screen shows, and in what order: pure, so tests drive it with fixture rows.

use crate::model::{JobRow, JobState};

/// The most rows a block shows before "and N more".
pub const ROW_LIMIT: usize = 15;
/// Seconds per hour, for the window.
pub const SECONDS_PER_HOUR: u64 = 3600;

/// The oldest time inside a window of `hours` ending at `now`.
pub fn window_start(now: u64, hours: u64) -> u64 {
    now.saturating_sub(hours.saturating_mul(SECONDS_PER_HOUR))
}

/// Keeps the items whose time (`time`) is inside the window, newest first, and splits them at `limit`: the items
/// shown and how many more there are.
pub fn newest<T>(mut items: Vec<T>, time: impl Fn(&T) -> u64, from: u64, limit: usize) -> (Vec<T>, usize) {
    items.retain(|item| time(item) >= from);
    items.sort_by_key(|item| std::cmp::Reverse(time(item)));
    let more = items.len().saturating_sub(limit);
    items.truncate(limit);
    (items, more)
}

/// The job rows shown: every running job, newest first, then the jobs that finished (or died, or can't be read)
/// inside the window from `from`, newest first by start; at most `limit` in all, and how many more there are.
pub fn jobs(rows: Vec<JobRow>, from: u64, limit: usize) -> (Vec<JobRow>, usize) {
    let (mut running, mut ended): (Vec<JobRow>, Vec<JobRow>) =
        rows.into_iter().partition(|row| row.state == JobState::Running);
    running.sort_by_key(|row| std::cmp::Reverse(row.started));
    ended.retain(|row| row.started.saturating_add(row.elapsed) >= from);
    ended.sort_by_key(|row| std::cmp::Reverse(row.started));
    running.extend(ended);
    let more = running.len().saturating_sub(limit);
    running.truncate(limit);
    (running, more)
}

#[cfg(test)]
mod tests {
    use super::*;

    fn job(id: &str, state: JobState, started: u64, elapsed: u64) -> JobRow {
        JobRow {
            id: id.to_owned(),
            check: "gate".to_owned(),
            short: "abc".to_owned(),
            state,
            stage: Ok(("run".to_owned(), 3, 5)),
            started,
            elapsed,
        }
    }

    #[test]
    fn newest_filters_sorts_and_limits() {
        let (shown, more) = newest(vec![5u64, 50, 40, 30, 1], |t| *t, 10, 2);
        assert_eq!((shown, more), (vec![50, 40], 1));
    }

    #[test]
    fn running_first_then_recent_finished() {
        let rows = vec![
            job("old-done", JobState::Done(0), 100, 10),
            job("old-running", JobState::Running, 50, 0),
            job("new-done", JobState::Done(1), 900, 10),
            job("dead", JobState::Dead, 800, 400),
            job("new-running", JobState::Running, 950, 0),
        ];
        let (shown, more) = jobs(rows.clone(), 500, 10);
        let ids: Vec<&str> = shown.iter().map(|row| row.id.as_str()).collect();
        assert_eq!(ids, vec!["new-running", "old-running", "new-done", "dead"]);
        assert_eq!(more, 0);
        let (shown, more) = jobs(rows, 500, 3);
        assert_eq!((shown.len(), more), (3, 1));
    }

    #[test]
    fn window() {
        assert_eq!(window_start(10_000, 1), 6_400);
        assert_eq!(window_start(10, 1), 0);
    }
}
