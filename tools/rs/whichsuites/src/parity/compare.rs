//! A case's two outcomes compared byte for byte, and the run's summary with the times.

use std::collections::BTreeSet;

use super::CaseResult;

/// What a tool printed and how it exited.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Outcome {
    /// Its stdout.
    pub stdout: Vec<u8>,
    /// Its stderr.
    pub stderr: Vec<u8>,
    /// Its exit code (None: killed by a signal).
    pub code: Option<i32>,
}

/// How much of a differing line the report shows.
const SHOWN_CHARS: usize = 240;

fn shown(line: Option<&str>) -> String {
    match line {
        Some(text) => format!("{:?}", text.chars().take(SHOWN_CHARS).collect::<String>()),
        None => "(no line)".to_owned(),
    }
}

/// The first differing line of one stream, or None when identical.
fn stream_difference(name: &str, reference: &[u8], current: &[u8]) -> Option<String> {
    if reference == current {
        return None;
    }
    let reference = String::from_utf8_lossy(reference);
    let current = String::from_utf8_lossy(current);
    let (a, b): (Vec<&str>, Vec<&str>) = (reference.split('\n').collect(), current.split('\n').collect());
    let at = (0..a.len().max(b.len()))
        .find(|&i| a.get(i) != b.get(i))
        .unwrap_or_default();
    Some(format!(
        "{name} line {}: reference {} | current {}",
        at + 1,
        shown(a.get(at).copied()),
        shown(b.get(at).copied())
    ))
}

/// The first difference between the reference's and this build's outcome, or None when byte-identical.
pub fn first_difference(reference: &Outcome, current: &Outcome) -> Option<String> {
    stream_difference("stdout", &reference.stdout, &current.stdout)
        .or_else(|| stream_difference("stderr", &reference.stderr, &current.stderr))
        .or_else(|| {
            (reference.code != current.code)
                .then(|| format!("exit code: reference {:?} | current {:?}", reference.code, current.code))
        })
}

/// The stdout lines only one build printed, in order: `- <line>` for the reference's, then `+ <line>` for this
/// build's, each shortened to SHOWN_CHARS. Empty when the stdouts are equal.
pub fn changed_lines(reference: &[u8], current: &[u8]) -> Vec<String> {
    if reference == current {
        return Vec::new();
    }
    let reference = String::from_utf8_lossy(reference);
    let current = String::from_utf8_lossy(current);
    let (old, new): (Vec<&str>, Vec<&str>) = (reference.lines().collect(), current.lines().collect());
    let (old_set, new_set): (BTreeSet<&str>, BTreeSet<&str>) =
        (old.iter().copied().collect(), new.iter().copied().collect());
    let short = |line: &str| line.chars().take(SHOWN_CHARS).collect::<String>();
    let gone = old
        .iter()
        .filter(|l| !new_set.contains(*l))
        .map(|l| format!("- {}", short(l)));
    let added = new
        .iter()
        .filter(|l| !old_set.contains(*l))
        .map(|l| format!("+ {}", short(l)));
    gone.chain(added).collect()
}

/// The run times: average and maximum per tool, with the slowest case.
#[derive(Debug, Clone, PartialEq)]
pub struct Timing {
    /// The reference's average seconds.
    pub reference_avg: f64,
    /// The reference's maximum seconds and its case.
    pub reference_max: (f64, String),
    /// This build's average seconds.
    pub current_avg: f64,
    /// This build's maximum seconds and its case.
    pub current_max: (f64, String),
}

impl Timing {
    /// The times of `results`.
    pub fn of(results: &[CaseResult]) -> Self {
        let count = results.len().max(1) as f64;
        let max_of = |seconds: fn(&CaseResult) -> f64| {
            results
                .iter()
                .map(|r| (seconds(r), r.name.clone()))
                .fold(
                    (0.0, String::new()),
                    |best, next| if next.0 > best.0 { next } else { best },
                )
        };
        Self {
            reference_avg: results.iter().map(|r| r.reference_s).sum::<f64>() / count,
            reference_max: max_of(|r| r.reference_s),
            current_avg: results.iter().map(|r| r.current_s).sum::<f64>() / count,
            current_max: max_of(|r| r.current_s),
        }
    }
}

/// The summary lines: the counts, the first difference and the times.
pub fn summary(results: &[CaseResult], timing: &Timing) -> Vec<String> {
    let different: Vec<&CaseResult> = results.iter().filter(|r| r.difference.is_some()).collect();
    let first = different
        .first()
        .and_then(|r| r.difference.as_ref().map(|d| format!("{}: {d}", r.name)))
        .unwrap_or_else(|| "none".to_owned());
    vec![
        format!(
            "cases {}, identical {}, different {}",
            results.len(),
            results.len() - different.len(),
            different.len()
        ),
        format!("first difference: {first}"),
        format!(
            "reference: average {:.3}s, max {:.3}s ({})",
            timing.reference_avg, timing.reference_max.0, timing.reference_max.1
        ),
        format!(
            "current: average {:.3}s, max {:.3}s ({})",
            timing.current_avg, timing.current_max.0, timing.current_max.1
        ),
    ]
}

#[cfg(test)]
mod tests {
    use super::*;

    fn outcome(stdout: &str, code: i32) -> Outcome {
        Outcome {
            stdout: stdout.as_bytes().to_vec(),
            stderr: Vec::new(),
            code: Some(code),
        }
    }

    #[test]
    fn names_the_first_differing_line() {
        assert_eq!(first_difference(&outcome("a\nb\n", 0), &outcome("a\nb\n", 0)), None);
        assert_eq!(
            first_difference(&outcome("a\nb\n", 0), &outcome("a\nc\n", 0)).unwrap(),
            "stdout line 2: reference \"b\" | current \"c\""
        );
        assert_eq!(
            first_difference(&outcome("a\n", 0), &outcome("a\n", 1)).unwrap(),
            "exit code: reference Some(0) | current Some(1)"
        );
    }

    #[test]
    fn lists_the_lines_only_one_build_printed() {
        assert!(changed_lines(b"a\nb\n", b"a\nb\n").is_empty());
        assert_eq!(changed_lines(b"a\nb\nc\n", b"a\nd\nc\n"), ["- b", "+ d"]);
    }
}
