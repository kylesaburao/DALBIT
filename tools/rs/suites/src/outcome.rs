//! A suite's verdict and the lines it prints (run_suites.py `run_suite`), and the run's DONE line.

use whichsuites::py::text::strip;

use crate::consts::{
    DONE_KNOWN, DONE_LINE, FAIL_HEAD, FAIL_LABEL, INDENT, KNOWN, KNOWN_LABEL, KNOWN_PASSES, KNOWN_REASON, PASS_LINE,
    TAIL_LINES,
};
use crate::patterns::Patterns;
use crate::procs::SuiteRun;
use crate::template::fill;

/// A suite's verdict.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Outcome {
    /// It passed.
    Pass,
    /// It failed.
    Fail,
    /// It failed and is on [`KNOWN`].
    Known,
    /// It failed with a closure matching a FAIL cached at a commit on main (`--known-red` only).
    KnownRed,
}

/// The tag of each outcome in a stored result.
impl Outcome {
    /// The outcome's name in stored results and timing files.
    pub fn as_str(self) -> &'static str {
        match self {
            Self::Pass => "pass",
            Self::Fail => "fail",
            Self::Known => "known",
            Self::KnownRed => "knownred",
        }
    }

    /// The outcome a name names.
    pub fn parse(text: &str) -> Option<Self> {
        [Self::Pass, Self::Fail, Self::Known, Self::KnownRed]
            .into_iter()
            .find(|o| o.as_str() == text)
    }
}

/// A suite's verdict and its printed lines.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Verdict {
    /// The verdict.
    pub outcome: Outcome,
    /// The lines it prints.
    pub lines: Vec<String>,
}

fn known_reason(name: &str) -> Option<&'static str> {
    KNOWN.iter().find(|(n, _)| *n == name).map(|(_, reason)| *reason)
}

/// The verdict of a suite called `name` that ran as `run` (`run_suite`): it passes on exit 0 with no line matching
/// `FAIL_LINE`.
pub fn judge(p: &Patterns, name: &str, run: &SuiteRun) -> Verdict {
    let ok = run.code == Some(0) && !run.lines.iter().any(|l| p.fail_line.is_match(l));
    let known = known_reason(name);
    if ok {
        let last = run
            .lines
            .iter()
            .rev()
            .map(|l| strip(l))
            .find(|l| !l.is_empty())
            .unwrap_or_default();
        let mut lines = vec![fill(PASS_LINE, &[("name", name), ("last", last)])];
        if known.is_some() {
            lines.push(fill(KNOWN_PASSES, &[("name", name)]));
        }
        return Verdict {
            outcome: Outcome::Pass,
            lines,
        };
    }
    let label = if known.is_some() { KNOWN_LABEL } else { FAIL_LABEL };
    let mut head = fill(FAIL_HEAD, &[("label", label), ("name", name), ("status", &run.status)]);
    if let Some(reason) = known {
        head.push_str(&fill(KNOWN_REASON, &[("reason", reason)]));
    }
    let mut lines = vec![head];
    let tail = run.lines.len().saturating_sub(TAIL_LINES);
    lines.extend(run.lines[tail..].iter().map(|l| format!("{INDENT}{l}")));
    Verdict {
        outcome: if known.is_some() { Outcome::Known } else { Outcome::Fail },
        lines,
    }
}

/// The run's last line from its verdicts (`main`'s DONE line), plus `extra` (this tool's own counts, empty in the
/// Python's mode).
pub fn done_line(outcomes: &[Outcome], extra: &str) -> String {
    let count = |o: Outcome| outcomes.iter().filter(|x| **x == o).count().to_string();
    let mut line = fill(
        DONE_LINE,
        &[("passed", &count(Outcome::Pass)), ("failed", &count(Outcome::Fail))],
    );
    let known = outcomes.iter().filter(|o| **o == Outcome::Known).count();
    if known > 0 {
        line.push_str(&fill(DONE_KNOWN, &[("known", &known.to_string())]));
    }
    line.push_str(extra);
    line
}

#[cfg(test)]
mod tests {
    use super::*;

    fn run(code: Option<i32>, lines: &[&str]) -> SuiteRun {
        SuiteRun {
            code,
            lines: lines.iter().map(|l| (*l).to_owned()).collect(),
            status: format!("exit {}", code.unwrap_or(0)),
            finished: true,
        }
    }

    #[test]
    fn pass_and_fail_lines() {
        let p = Patterns::new().unwrap();
        let v = judge(&p, "a.luau", &run(Some(0), &["x", "  done 3  ", "   "]));
        assert_eq!(v.lines, ["PASS a.luau (done 3)"]);
        let v = judge(&p, "a.luau", &run(Some(0), &["  FAIL thing"]));
        assert_eq!(v.outcome, Outcome::Fail);
        assert_eq!(v.lines, ["FAIL a.luau (exit 0)", "       FAIL thing"]);
        let many: Vec<String> = (0..20).map(|i| i.to_string()).collect();
        let refs: Vec<&str> = many.iter().map(String::as_str).collect();
        let v = judge(&p, "a.luau", &run(Some(1), &refs));
        assert_eq!(v.lines.len(), 1 + TAIL_LINES);
        assert_eq!(v.lines[1], "     5");
        assert_eq!(
            done_line(&[Outcome::Pass, Outcome::Fail, Outcome::Pass], ""),
            "DONE 2 passed, 1 failed"
        );
        let v = judge(&p, "a.luau", &run(Some(0), &["FAILED x"]));
        assert_eq!(v.outcome, Outcome::Pass);
    }
}
