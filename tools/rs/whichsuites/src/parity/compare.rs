//! A case's two outcomes compared byte for byte, and the run's summary with the times.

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
fn stream_difference(name: &str, python: &[u8], rust: &[u8]) -> Option<String> {
    if python == rust {
        return None;
    }
    let python = String::from_utf8_lossy(python);
    let rust = String::from_utf8_lossy(rust);
    let (a, b): (Vec<&str>, Vec<&str>) = (python.split('\n').collect(), rust.split('\n').collect());
    let at = (0..a.len().max(b.len()))
        .find(|&i| a.get(i) != b.get(i))
        .unwrap_or_default();
    Some(format!(
        "{name} line {}: python {} | rust {}",
        at + 1,
        shown(a.get(at).copied()),
        shown(b.get(at).copied())
    ))
}

/// The first difference between the Python's and the Rust's outcome, or None when byte-identical.
pub fn first_difference(python: &Outcome, rust: &Outcome) -> Option<String> {
    stream_difference("stdout", &python.stdout, &rust.stdout)
        .or_else(|| stream_difference("stderr", &python.stderr, &rust.stderr))
        .or_else(|| {
            (python.code != rust.code).then(|| format!("exit code: python {:?} | rust {:?}", python.code, rust.code))
        })
}

/// The run times: average and maximum per tool, with the slowest case.
#[derive(Debug, Clone, PartialEq)]
pub struct Timing {
    /// The Python's average seconds.
    pub python_avg: f64,
    /// The Python's maximum seconds and its case.
    pub python_max: (f64, String),
    /// The Rust's average seconds.
    pub rust_avg: f64,
    /// The Rust's maximum seconds and its case.
    pub rust_max: (f64, String),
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
            python_avg: results.iter().map(|r| r.python_s).sum::<f64>() / count,
            python_max: max_of(|r| r.python_s),
            rust_avg: results.iter().map(|r| r.rust_s).sum::<f64>() / count,
            rust_max: max_of(|r| r.rust_s),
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
            "python: average {:.2}s, max {:.2}s ({})",
            timing.python_avg, timing.python_max.0, timing.python_max.1
        ),
        format!(
            "rust: average {:.3}s, max {:.3}s ({})",
            timing.rust_avg, timing.rust_max.0, timing.rust_max.1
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
            "stdout line 2: python \"b\" | rust \"c\""
        );
        assert_eq!(
            first_difference(&outcome("a\n", 0), &outcome("a\n", 1)).unwrap(),
            "exit code: python Some(0) | rust Some(1)"
        );
    }
}
