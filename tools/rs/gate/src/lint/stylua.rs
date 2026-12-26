//! StyLua's check run and its JSON lines, ported from code_quality_test.py's `stylua` (check mode only: it never
//! writes).

use std::collections::BTreeMap;
use std::path::Path;
use std::time::Duration;

use crate::analyze::driver::TOOL_TIMEOUT_S;
use crate::error::GateError;
use crate::lint::LINT_THREADS;
use crate::proc::{Completed, Outcome, Runner};
use crate::py::json::{Value, loads};

/// Python's `STYLUA_TOOL`.
pub const STYLUA_TOOL: &str = "stylua";
/// Python's `STYLUA_CONFIG`.
pub const STYLUA_CONFIG: &str = "stylua.toml";
/// StyLua's arguments before the files.
const STYLUA_ARGS: [&str; 6] = [
    "--config-path",
    STYLUA_CONFIG,
    "--check",
    "--output-format=Json",
    "--num-threads",
    LINT_THREADS,
];
/// A StyLua line about one file names it under this key.
const FILE: &str = "file";
/// An error object names its file under this key.
const FILENAME: &str = "filename";
/// StyLua check mode exits 1 when it prints formatting differences.
const DIFFERENCES: i32 = 1;

/// One StyLua run's results (Python's three return values).
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct StyluaRun {
    /// `{path: hunks}` for every path given.
    pub hunks: BTreeMap<String, u64>,
    /// `{path: parse error}`.
    pub unparsed: BTreeMap<String, String>,
    /// Its other errors.
    pub errors: Vec<String>,
}

/// File mode prints one diff per stdout line. Parse errors alone can exit successfully,
/// and can accompany differences. No count is usable until both streams agree with the exit status.
pub fn parse(paths: &[String], run: &Completed) -> Result<StyluaRun, GateError> {
    if !matches!(run.code, 0 | DIFFERENCES) {
        return Err(GateError::crash(format!("StyLua exited {}", run.code)));
    }
    let mut result = StyluaRun {
        hunks: paths.iter().map(|p| (p.clone(), 0)).collect(),
        ..StyluaRun::default()
    };
    for line in run.stdout.lines() {
        let diff = loads(line).ok_or_else(|| GateError::crash(format!("invalid StyLua output: {line}")))?;
        let Some(path) = diff.get(FILE).and_then(Value::as_str) else {
            return Err(GateError::crash("missing StyLua diff path"));
        };
        let Some(count) = result.hunks.get_mut(path) else {
            return Err(GateError::crash(format!("unexpected StyLua diff for {path}")));
        };
        let Some(Value::Array(items)) = diff.get("mismatches") else {
            return Err(GateError::crash(format!("missing StyLua mismatches for {path}")));
        };
        if *count != 0 || items.is_empty() || !items.iter().all(valid_hunk) {
            return Err(GateError::crash(format!("invalid StyLua diff for {path}")));
        }
        *count = items.len() as u64;
    }
    parse_errors(&run.stderr, &mut result)?;
    if (run.code == DIFFERENCES) != result.hunks.values().any(|&count| count > 0) {
        return Err(GateError::crash(format!(
            "StyLua differences disagree with exit {}",
            run.code
        )));
    }
    Ok(result)
}

fn valid_hunk(item: &Value) -> bool {
    ["expected", "original"]
        .iter()
        .all(|key| matches!(item.get(key), Some(Value::Str(_))))
        && [
            "expected_start_line",
            "expected_end_line",
            "original_start_line",
            "original_end_line",
        ]
        .iter()
        .all(|key| matches!(item.get(key), Some(Value::Int(0..))))
}

/// StyLua writes adjacent arrays without separators. Only split at a complete JSON
/// array, since a diagnostic message can itself contain a closing bracket.
fn parse_errors(mut stream: &str, result: &mut StyluaRun) -> Result<(), GateError> {
    stream = stream.trim_start();
    while !stream.is_empty() {
        let Some((end, Value::Array(items))) = stream
            .match_indices(']')
            .find_map(|(i, _)| loads(&stream[..=i]).map(|value| (i, value)))
        else {
            return Err(GateError::crash(format!("unexpected StyLua stderr: {stream}")));
        };
        if items.is_empty() {
            return Err(GateError::crash("empty StyLua error array"));
        }
        for item in items {
            let (Some("parse_error"), Some(path), Some(message), Some(Value::Int(start @ 1..))) = (
                item.get("type").and_then(Value::as_str),
                item.get(FILENAME).and_then(Value::as_str),
                item.get("message").and_then(Value::as_str),
                item.get("location").and_then(|location| location.get("start_line")),
            ) else {
                return Err(GateError::crash(format!("invalid StyLua error: {}", item.py_str())));
            };
            if result.hunks.get(path) != Some(&0) || message.is_empty() {
                return Err(GateError::crash(format!("unexpected StyLua parse error for {path}")));
            }
            result
                .unparsed
                .insert(path.to_owned(), format!("stylua: {message} at line {start}"));
        }
        stream = stream[end + 1..].trim_start();
    }
    Ok(())
}

/// One StyLua check over `paths` (Python's `stylua`); its timeout is Python's `TimeoutExpired`, which stops the run.
pub fn stylua(runner: &dyn Runner, repo: &Path, paths: &[String]) -> Result<StyluaRun, GateError> {
    let mut cmd = vec![STYLUA_TOOL.to_owned()];
    cmd.extend(STYLUA_ARGS.iter().map(|a| (*a).to_owned()));
    cmd.extend(paths.iter().cloned());
    match runner.run(&cmd, repo, Duration::from_secs(TOOL_TIMEOUT_S))? {
        Outcome::Done(run) => parse(paths, &run),
        Outcome::TimedOut => Err(GateError::crash(format!("TimeoutExpired: {STYLUA_TOOL}"))),
    }
}
