//! The screen's text from a [`Snapshot`]: four blocks, each a heading line and its rows. Pure.

use std::fmt::Write as _;

use crate::format::{ROW_INDENT, duration, table};
use crate::model::{BranchRow, Branches, JobRow, JobState, Jobs, Places, PoolState, Snapshot};

/// The branches heading; the window's hours follow.
pub const BRANCHES_HEADING: &str = "Branches not on origin/main, last commit within";
/// After the window's hours.
pub const HOURS_UNIT: &str = "h";
/// The jobs heading; the jobs folder follows.
pub const JOBS_HEADING: &str = "Jobs in";
/// The pool heading.
pub const POOL_HEADING: &str = "Pool";
/// The places heading.
pub const PLACES_HEADING: &str = "Places (tools/director/places.sh status, from the main checkout)";
/// Ends a heading.
pub const HEADING_END: &str = ":";
/// A block with no rows.
pub const NONE: &str = "none";
/// Rows past the limit, as `and <n> more` ([`COUNT_FIELD`] is the number).
pub const MORE: &str = "and {n} more";
/// The number in [`MORE`].
const COUNT_FIELD: &str = "{n}";
/// A block that could not be gathered, before the reason.
pub const UNAVAILABLE: &str = "unavailable: ";
/// Branch cells.
pub const AHEAD: &str = "ahead";
/// Commits behind origin/main.
pub const BEHIND: &str = "behind";
/// A value that could not be read; the row's last cell says why.
pub const UNKNOWN: &str = "?";
/// Counts that could not be read, before why (the row's last cell).
pub const COUNTS_UNKNOWN: &str = "counts unavailable: ";
/// Joins the reasons in a row's last cell.
pub const NOTE_SEPARATOR: &str = "; ";
/// A branch checked out in no worktree.
pub const NO_WORKTREE: &str = "-";
/// Job cells.
pub const STAGE: &str = "stage";
/// Before the step.
pub const STEP: &str = "step";
/// Between a step and the step count.
pub const STEP_OF: &str = "of";
/// A job whose status file could not be read, before the reason (the row's last cell).
pub const STATUS_UNKNOWN: &str = "status unavailable: ";
/// Job states.
pub const RUNNING: &str = "running";
/// A finished job, before its exit code.
pub const DONE: &str = "done exit";
/// A job whose process is gone without its DONE line.
pub const DEAD: &str = "dead";
/// A job whose meta file could not be read.
pub const UNREADABLE: &str = "unreadable";
/// Why the meta file could not be read, before the reason (the row's last cell).
pub const UNREADABLE_META: &str = "meta unavailable: ";
/// Pool lines: `<free> of <size> slots free`.
pub const SLOTS_FREE: &str = "{free} of {size} slots free";
/// The free slots in [`SLOTS_FREE`].
const FREE_FIELD: &str = "{free}";
/// The pool's size in [`SLOTS_FREE`].
const SIZE_FIELD: &str = "{size}";
/// The full-suite lock's line, before its state.
pub const FULL_SUITE: &str = "full-suite lock: ";
/// A free full-suite lock.
pub const FREE: &str = "free";
/// A held full-suite lock, before its holder.
pub const HELD_BY: &str = "held by ";
/// A failed places.sh, before why.
pub const PLACES_FAILED: &str = "places.sh status failed: ";

/// The whole screen.
pub fn render(snapshot: &Snapshot) -> String {
    let mut out = String::new();
    let hours = snapshot.hours;
    heading(&mut out, &format!("{BRANCHES_HEADING} {hours}{HOURS_UNIT}"));
    lines(
        &mut out,
        block(&snapshot.branches, |found| branches(found, snapshot.now)),
    );
    heading(&mut out, &format!("{JOBS_HEADING} {}", snapshot.jobs_root));
    lines(&mut out, block(&snapshot.jobs, job_lines));
    heading(&mut out, POOL_HEADING);
    lines(&mut out, block(&snapshot.pool, pool));
    heading(&mut out, PLACES_HEADING);
    lines(&mut out, places(&snapshot.places));
    out
}

fn heading(out: &mut String, text: &str) {
    let _ = writeln!(out, "{text}{HEADING_END}");
}

fn lines(out: &mut String, rows: Vec<String>) {
    for row in rows {
        let _ = writeln!(out, "{row}");
    }
}

/// A row as it stands alone in a block.
fn single(text: &str) -> String {
    format!("{ROW_INDENT}{text}")
}

/// The block's lines, or its one unavailable line.
fn block<T>(gathered: &Result<T, String>, show: impl Fn(&T) -> Vec<String>) -> Vec<String> {
    match gathered {
        Ok(value) => show(value),
        Err(reason) => vec![single(&format!("{UNAVAILABLE}{reason}"))],
    }
}

/// A table's lines, `none` when it has no rows, and `and <n> more` past the limit.
fn rows_with_more(rows: &[Vec<String>], more: usize) -> Vec<String> {
    if rows.is_empty() {
        return vec![single(NONE)];
    }
    let mut lines = table(rows);
    if more > 0 {
        lines.push(single(&MORE.replace(COUNT_FIELD, &more.to_string())));
    }
    lines
}

fn branches(branches: &Branches, now: u64) -> Vec<String> {
    let rows: Vec<Vec<String>> = branches.rows.iter().map(|row| branch_cells(row, now)).collect();
    rows_with_more(&rows, branches.more)
}

fn branch_cells(row: &BranchRow, now: u64) -> Vec<String> {
    let (ahead, behind, note) = match &row.counts {
        Ok((ahead, behind)) => (ahead.to_string(), behind.to_string(), None),
        Err(reason) => (
            UNKNOWN.to_owned(),
            UNKNOWN.to_owned(),
            Some(format!("{COUNTS_UNKNOWN}{reason}")),
        ),
    };
    let mut cells = vec![
        row.name.clone(),
        row.short.clone(),
        format!("{AHEAD} {ahead}"),
        format!("{BEHIND} {behind}"),
        duration(now.saturating_sub(row.committed)),
        row.worktree.clone().unwrap_or_else(|| NO_WORKTREE.to_owned()),
    ];
    cells.extend(note);
    cells
}

fn job_lines(jobs: &Jobs) -> Vec<String> {
    let rows: Vec<Vec<String>> = jobs.rows.iter().map(job_cells).collect();
    rows_with_more(&rows, jobs.more)
}

fn job_cells(row: &JobRow) -> Vec<String> {
    let mut notes = Vec::new();
    let state = match &row.state {
        JobState::Running => RUNNING.to_owned(),
        JobState::Done(code) => format!("{DONE} {code}"),
        JobState::Dead => DEAD.to_owned(),
        JobState::Unreadable(reason) => {
            notes.push(format!("{UNREADABLE_META}{reason}"));
            UNREADABLE.to_owned()
        }
    };
    let (stage, step) = match &row.stage {
        Ok((stage, step, steps)) => (stage.clone(), format!("{step} {STEP_OF} {steps}")),
        Err(reason) => {
            notes.push(format!("{STATUS_UNKNOWN}{reason}"));
            (UNKNOWN.to_owned(), UNKNOWN.to_owned())
        }
    };
    let mut cells = vec![
        row.id.clone(),
        row.check.clone(),
        row.short.clone(),
        state,
        format!("{STAGE} {stage}"),
        format!("{STEP} {step}"),
        duration(row.elapsed),
    ];
    if !notes.is_empty() {
        cells.push(notes.join(NOTE_SEPARATOR));
    }
    cells
}

fn pool(pool: &PoolState) -> Vec<String> {
    let slots = SLOTS_FREE
        .replace(FREE_FIELD, &pool.free.to_string())
        .replace(SIZE_FIELD, &pool.size.to_string());
    let full_suite = match &pool.full_suite {
        Ok(None) => FREE.to_owned(),
        Ok(Some(holder)) => format!("{HELD_BY}{holder}"),
        Err(reason) => format!("{UNAVAILABLE}{reason}"),
    };
    vec![single(&slots), single(&format!("{FULL_SUITE}{full_suite}"))]
}

fn places(places: &Places) -> Vec<String> {
    let mut lines: Vec<String> = places.lines.iter().map(|line| single(line)).collect();
    if let Some(reason) = &places.failure {
        lines.push(single(&format!("{PLACES_FAILED}{reason}")));
    } else if lines.is_empty() {
        lines.push(single(NONE));
    }
    lines
}
