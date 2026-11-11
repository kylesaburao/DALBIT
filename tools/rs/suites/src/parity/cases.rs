//! Running one case on both tools and comparing what they print.

use std::fs;
use std::io::Read;
use std::path::{Path, PathBuf};
use std::process::{Child, Command, Stdio};
use std::thread;
use std::time::{Duration, Instant};

use super::mask::mask;
use super::{MARKS_ENV, PYTHON, PYTHON_SCRIPT};
use crate::procs::return_code;

/// Joins a case line's fields.
const FIELD_SEPARATOR: &str = " | ";
/// An empty field.
const EMPTY_FIELD: &str = "-";
/// Starts a TERM case's field.
const TERM_PREFIX: &str = "term:";
/// Starts a comment line.
const COMMENT: char = '#';
/// How often a TERM case looks for its markers.
const MARK_POLL: Duration = Duration::from_millis(50);
/// How long a TERM case waits for its markers.
const MARK_DEADLINE: Duration = Duration::from_secs(300);
/// The signal a TERM case sends, through `kill`.
const KILL: &str = "kill";
const KILL_TERM: &str = "-TERM";

/// One case.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Case {
    /// Its label.
    pub label: String,
    /// Environment variables both tools get.
    pub env: Vec<(String, String)>,
    /// The arguments both tools get.
    pub args: Vec<String>,
    /// Arguments only this tool gets.
    pub rust_args: Vec<String>,
    /// For a TERM case, the marker files to wait for before SIGTERM.
    pub term_after: Option<usize>,
}

fn words(field: Option<&str>) -> Vec<String> {
    match field.map(str::trim) {
        None | Some(EMPTY_FIELD) => Vec::new(),
        Some(text) => text.split_whitespace().map(str::to_owned).collect(),
    }
}

/// The cases of a case file's text.
///
/// # Errors
/// When a line has no label or a bad field.
pub fn parse_cases(text: &str) -> Result<Vec<Case>, String> {
    let mut cases = Vec::new();
    for line in text
        .lines()
        .map(str::trim)
        .filter(|l| !l.is_empty() && !l.starts_with(COMMENT))
    {
        let fields: Vec<&str> = line.split(FIELD_SEPARATOR).collect();
        let label = fields.first().map(|f| f.trim().to_owned()).unwrap_or_default();
        let env = words(fields.get(1).copied())
            .into_iter()
            .map(|w| w.split_once('=').map(|(k, v)| (k.to_owned(), v.to_owned())).ok_or(w))
            .collect::<Result<Vec<_>, _>>()
            .map_err(|w| format!("{label}: {w} is not K=V"))?;
        let term_after = match fields.get(4).map(|f| f.trim()) {
            None => None,
            Some(t) => Some(
                t.strip_prefix(TERM_PREFIX)
                    .and_then(|n| n.parse().ok())
                    .ok_or_else(|| format!("{label}: {t} is not term:<n>"))?,
            ),
        };
        cases.push(Case {
            label,
            env,
            args: words(fields.get(2).copied()),
            rust_args: words(fields.get(3).copied()),
            term_after,
        });
    }
    Ok(cases)
}

/// What one tool printed.
#[derive(Debug, Default, PartialEq, Eq)]
struct Printed {
    stdout: String,
    stderr: String,
    code: i32,
}

fn drain(pipe: Option<impl Read + Send + 'static>) -> thread::JoinHandle<Vec<u8>> {
    thread::spawn(move || {
        let mut bytes = Vec::new();
        if let Some(mut pipe) = pipe {
            let _ = pipe.read_to_end(&mut bytes);
        }
        bytes
    })
}

fn marks(dir: &Path) -> usize {
    fs::read_dir(dir).map_or(0, Iterator::count)
}

/// Waits for `count` markers in `dir`, then sends SIGTERM to `child`.
fn term_after(child: &Child, dir: &Path, count: usize) -> Result<(), String> {
    let deadline = Instant::now() + MARK_DEADLINE;
    while marks(dir) < count {
        if Instant::now() > deadline {
            return Err(format!(
                "only {} of {count} markers after {MARK_DEADLINE:?}",
                marks(dir)
            ));
        }
        thread::sleep(MARK_POLL);
    }
    let sent = Command::new(KILL).args([KILL_TERM, &child.id().to_string()]).status();
    sent.map_err(|e| e.to_string())
        .and_then(|s| if s.success() { Ok(()) } else { Err(format!("kill {s}")) })
}

fn run_one(mut command: Command, case: &Case, marks_dir: &Path) -> Result<Printed, String> {
    let _ = fs::remove_dir_all(marks_dir);
    fs::create_dir_all(marks_dir).map_err(|e| e.to_string())?;
    command
        .envs(case.env.iter().map(|(k, v)| (k.as_str(), v.as_str())))
        .env(MARKS_ENV, marks_dir)
        .stdin(Stdio::null())
        .stdout(Stdio::piped())
        .stderr(Stdio::piped());
    let mut child = command.spawn().map_err(|e| e.to_string())?;
    let out = drain(child.stdout.take());
    let err = drain(child.stderr.take());
    if let Some(count) = case.term_after {
        term_after(&child, marks_dir, count)?;
    }
    let status = child.wait().map_err(|e| e.to_string())?;
    let text = |h: thread::JoinHandle<Vec<u8>>| String::from_utf8_lossy(&h.join().unwrap_or_default()).into_owned();
    Ok(Printed {
        stdout: text(out),
        stderr: text(err),
        code: return_code(status),
    })
}

/// The first line where two texts differ, shown.
fn first_difference(what: &str, python: &str, rust: &str) -> Option<String> {
    if python == rust {
        return None;
    }
    let (p, r): (Vec<&str>, Vec<&str>) = (python.lines().collect(), rust.lines().collect());
    let at = p
        .iter()
        .zip(&r)
        .position(|(a, b)| a != b)
        .unwrap_or(p.len().min(r.len()));
    Some(format!(
        "{what} line {}: python {:?}, rust {:?} ({} and {} lines)",
        at + 1,
        p.get(at).copied().unwrap_or("<end>"),
        r.get(at).copied().unwrap_or("<end>"),
        p.len(),
        r.len()
    ))
}

/// Runs a case on both tools in `root`; `None` when they match after the masks, else the first difference.
///
/// # Errors
/// When a tool can't be run.
pub fn compare_case(case: &Case, root: &Path, rust: &Path, scratch: &Path) -> Result<Option<String>, String> {
    let marks_dir: PathBuf = scratch.join(format!("marks-{}", std::process::id()));
    let mut python = Command::new(PYTHON);
    python.arg(PYTHON_SCRIPT).args(&case.args).current_dir(root);
    let py = run_one(python, case, &marks_dir)?;
    let mut ours = Command::new(rust);
    ours.args(&case.args).args(&case.rust_args).current_dir(root);
    let rs = run_one(ours, case, &marks_dir)?;
    let _ = fs::remove_dir_all(&marks_dir);
    if py.code != rs.code {
        return Ok(Some(format!("exit python {}, rust {}", py.code, rs.code)));
    }
    Ok(first_difference("stdout", &mask(&py.stdout), &mask(&rs.stdout))
        .or_else(|| first_difference("stderr", &mask(&py.stderr), &mask(&rs.stderr))))
}

/// Runs every case and prints `PASS case <label>` or `FAIL case <label>: <difference>`, then the DONE line; the exit
/// code is 1 when any case differs.
pub fn run_cases(cases: &[Case], root: &Path, rust: &Path, scratch: &Path) -> i32 {
    let mut failed = 0;
    for case in cases {
        let started = Instant::now();
        let line = match compare_case(case, root, rust, scratch) {
            Ok(None) => format!("PASS case {}", case.label),
            Ok(Some(diff)) => {
                failed += 1;
                format!("FAIL case {}: {diff}", case.label)
            }
            Err(error) => {
                failed += 1;
                format!("FAIL case {}: not run: {error}", case.label)
            }
        };
        println!("{line} ({:.1} s)", started.elapsed().as_secs_f64());
    }
    println!("cases DONE {} cases, {failed} differ", cases.len());
    i32::from(failed > 0)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn parses_case_lines() {
        let cases = parse_cases("# c\nlist | - | --list\nhold | A=1 B=2 | --only x | --closures m | term:2\n").unwrap();
        assert_eq!(cases.len(), 2);
        assert_eq!(cases[0].args, ["--list"]);
        assert_eq!(
            cases[1].env,
            [("A".to_owned(), "1".to_owned()), ("B".to_owned(), "2".to_owned())]
        );
        assert_eq!(cases[1].rust_args, ["--closures", "m"]);
        assert_eq!(cases[1].term_after, Some(2));
    }
}
