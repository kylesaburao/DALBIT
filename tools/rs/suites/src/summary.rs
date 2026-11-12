//! The run's first line, printed before any suite runs (and alone with `--plan`): how many suites the run selected,
//! the sum of their last measured seconds (the times the batching reads, `cache/run_suites_times/`) and how many were
//! never measured. It only informs: no count or time stops a run. Pure: the measured seconds are passed in.

use regex::{Captures, Regex};

use crate::template::fill;

/// The first line.
pub const PLAN_LINE: &str = "run_suites: {count} suites, {seconds} s last measured ({unmeasured} never measured)";
/// [`PLAN_LINE`]'s field of the selected suites' count.
const COUNT: &str = "count";
/// [`PLAN_LINE`]'s field of the measured seconds' sum, in whole seconds.
const SECONDS: &str = "seconds";
/// [`PLAN_LINE`]'s field of the suites never measured.
const UNMEASURED: &str = "unmeasured";
/// Stands in for a value [`mask_plan_lines`] masks.
const MASKED: &str = "#";
/// A count's pattern in the line, captured.
const COUNT_PATTERN: &str = r"(\d+)";
/// A masked value's pattern in the line.
const VALUE_PATTERN: &str = r"\d+";

/// The first line for suites with these last measured seconds (`None`: never measured), one per selected suite.
pub fn plan_line(measured: &[Option<f64>]) -> String {
    // A fold from 0.0, not `sum`: an empty float sum is -0.0, which prints "-0".
    let seconds = measured.iter().flatten().fold(0.0, |total, s| total + s);
    let unmeasured = measured.iter().filter(|m| m.is_none()).count();
    fill(
        PLAN_LINE,
        &[
            (COUNT, &measured.len().to_string()),
            (SECONDS, &format!("{seconds:.0}")),
            (UNMEASURED, &unmeasured.to_string()),
        ],
    )
}

/// The first line of a run of `count` suites with its measured values masked, as [`mask_plan_lines`] leaves it.
pub fn masked_line(count: usize) -> String {
    masked(&count.to_string())
}

fn masked(count: &str) -> String {
    fill(PLAN_LINE, &[(COUNT, count), (SECONDS, MASKED), (UNMEASURED, MASKED)])
}

/// `text` with each first line's seconds and never-measured count masked: they follow what earlier runs measured, so
/// they differ between two runs of the same suites (the replay's and the tests' comparisons).
pub fn mask_plan_lines(text: &str) -> String {
    let field = |name: &str| regex::escape(&format!("{{{name}}}"));
    let pattern = regex::escape(PLAN_LINE)
        .replace(&field(COUNT), COUNT_PATTERN)
        .replace(&field(SECONDS), VALUE_PATTERN)
        .replace(&field(UNMEASURED), VALUE_PATTERN);
    match Regex::new(&format!("(?m)^{pattern}$")) {
        Ok(re) => re
            .replace_all(text, |caps: &Captures<'_>| masked(&caps[1]))
            .into_owned(),
        Err(_) => text.to_owned(),
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    /// Catches: a never-measured suite counted in the seconds, or a sum not rounded to whole seconds.
    #[test]
    fn sums_the_measured_and_counts_the_rest() {
        assert_eq!(
            plan_line(&[Some(1.25), None, Some(1829.5), None]),
            "run_suites: 4 suites, 1831 s last measured (2 never measured)"
        );
        assert_eq!(
            plan_line(&[]),
            "run_suites: 0 suites, 0 s last measured (0 never measured)"
        );
    }

    /// Catches: a mask that changes the count, misses a measured line, or touches another line.
    #[test]
    fn masks_only_the_measured_values() {
        let text = format!("{}\nPASS a (ok 2 suites)\n", plan_line(&[Some(3.0), None]));
        assert_eq!(
            mask_plan_lines(&text),
            format!("{}\nPASS a (ok 2 suites)\n", masked_line(2))
        );
        assert_eq!(
            masked_line(2),
            "run_suites: 2 suites, # s last measured (# never measured)"
        );
    }
}
