//! selene's run and its JSON lines, ported from code_quality_test.py's `selene` and `selene_failures`.

use std::collections::BTreeMap;
use std::path::Path;
use std::time::Duration;

use crate::analyze::driver::TOOL_TIMEOUT_S;
use crate::error::GateError;
use crate::lint::LINT_THREADS;
use crate::proc::{Completed, Outcome, Runner};
use crate::py::json::{Value, loads};
use crate::py::text::{splitlines, strip};

/// Python's `SELENE_TOOL`.
pub const SELENE_TOOL: &str = "selene";
/// Python's `SELENE_CONFIG`.
pub const SELENE_CONFIG: &str = "selene.toml";
/// Python's `SELENE_ERROR_SEVERITY`.
pub const SELENE_ERROR_SEVERITY: &str = "Error";
/// Python's `SELENE_DIAGNOSTIC`.
pub const SELENE_DIAGNOSTIC: &str = "Diagnostic";
/// Python's `SELENE_PARSE_ERROR`.
pub const SELENE_PARSE_ERROR: &str = "parse_error";
/// Python's `SELENE_NO_DIAGNOSTICS`.
pub const SELENE_NO_DIAGNOSTICS: &str = "exited {code} with no diagnostics";
/// Python's `SELENE_SIGNAL`.
pub const SELENE_SIGNAL: &str = "killed by signal {signal}";
/// Python's `SELENE_STDERR`.
pub const SELENE_STDERR: &str = "wrote to stderr: {line}";
/// Python's `SELENE_NOT_JSON`.
pub const SELENE_NOT_JSON: &str = "wrote a line that isn't JSON: {line}";
/// selene's arguments before the files.
const SELENE_ARGS: [&str; 6] = [
    "--config",
    SELENE_CONFIG,
    "--display-style=Json2",
    "--no-summary",
    "--num-threads",
    LINT_THREADS,
];

/// One selene run's results (Python's three return values).
#[derive(Debug, Default, Clone, PartialEq, Eq)]
pub struct SeleneRun {
    /// `{path: [errors, warnings]}` for every path given.
    pub counts: BTreeMap<String, [u64; 2]>,
    /// `{path: parse error}`.
    pub unparsed: BTreeMap<String, String>,
    /// Why the run failed (empty when it didn't).
    pub failures: Vec<String>,
}

/// Why a finished selene run failed (Python's `selene_failures`).
pub fn selene_failures(run: &Completed, diagnostics: u64, not_json: &[String]) -> Vec<String> {
    let mut errors: Vec<String> = splitlines(&run.stderr)
        .into_iter()
        .map(strip)
        .filter(|l| !l.is_empty())
        .map(|l| SELENE_STDERR.replace("{line}", l))
        .collect();
    errors.extend(not_json.iter().map(|l| SELENE_NOT_JSON.replace("{line}", l)));
    if run.code < 0 {
        errors.push(SELENE_SIGNAL.replace("{signal}", &(-run.code).to_string()));
    } else if run.code != 0 && diagnostics == 0 {
        errors.push(SELENE_NO_DIAGNOSTICS.replace("{code}", &run.code.to_string()));
    }
    errors
}

/// `d[key]` as Python indexes a dict, a `KeyError` (or `TypeError`) otherwise.
fn index<'a>(d: &'a Value, key: &str) -> Result<&'a Value, GateError> {
    match d {
        Value::Object(_) => d
            .get(key)
            .ok_or_else(|| GateError::crash(format!("KeyError: '{key}' in selene's output"))),
        _ => Err(GateError::crash(format!(
            "TypeError: selene's output indexed by '{key}'"
        ))),
    }
}

/// A path as Python's dict lookups see it: `None` for a value that can't equal a string key (a list or dict is
/// unhashable, which Python raises on).
fn path_key(value: &Value) -> Result<Option<String>, GateError> {
    match value {
        Value::Str(text) => Ok(Some(text.clone())),
        Value::Array(_) | Value::Object(_) => Err(GateError::crash("TypeError: unhashable type in selene's output")),
        _ => Ok(None),
    }
}

/// `start_line + 1`, printed as Python prints it.
fn next_line(value: &Value) -> Result<String, GateError> {
    match value {
        Value::Int(n) => Ok((n + 1).to_string()),
        Value::Bool(b) => Ok((i128::from(*b) + 1).to_string()),
        Value::Float(x) => Ok(crate::py::repr::float_repr(x + 1.0)),
        other => Err(GateError::crash(format!(
            "TypeError: can only add to a number, not {}",
            other.py_str()
        ))),
    }
}

/// Reads one selene run's stdout (Python's loop in `selene`).
pub fn parse(paths: &[String], run: &Completed) -> Result<SeleneRun, GateError> {
    let mut counts: BTreeMap<String, [u64; 2]> = paths.iter().map(|p| (p.clone(), [0, 0])).collect();
    let mut unparsed = BTreeMap::new();
    let (mut diagnostics, mut not_json) = (0, Vec::new());
    for line in splitlines(&run.stdout) {
        let Some(d) = loads(line) else {
            if !strip(line).is_empty() {
                not_json.push(strip(line).to_owned());
            }
            continue;
        };
        if !matches!(d, Value::Object(_)) {
            return Err(GateError::crash("AttributeError: a selene line isn't an object"));
        }
        if d.get("type").and_then(Value::as_str) != Some(SELENE_DIAGNOSTIC) {
            continue;
        }
        diagnostics += 1;
        let path = path_key(index(index(&d, "primary_label")?, "filename")?)?;
        if d.get("code").and_then(Value::as_str) == Some(SELENE_PARSE_ERROR) {
            let message = index(&d, "message")?.py_str();
            let line = next_line(index(index(index(&d, "primary_label")?, "span")?, "start_line")?)?;
            if let Some(path) = path {
                unparsed.insert(path, format!("selene: {message} at line {line}"));
            }
        } else if let Some(slot) = path.and_then(|p| counts.get_mut(&p)) {
            let error = index(&d, "severity")?.as_str() == Some(SELENE_ERROR_SEVERITY);
            slot[usize::from(!error)] += 1;
        }
    }
    let failures = selene_failures(run, diagnostics, &not_json);
    Ok(SeleneRun {
        counts,
        unparsed,
        failures,
    })
}

/// One selene run over `paths` (Python's `selene`); its timeout is Python's `TimeoutExpired`, which stops the run.
pub fn selene(runner: &dyn Runner, repo: &Path, paths: &[String]) -> Result<SeleneRun, GateError> {
    let mut cmd = vec![SELENE_TOOL.to_owned()];
    cmd.extend(SELENE_ARGS.iter().map(|a| (*a).to_owned()));
    cmd.extend(paths.iter().cloned());
    match runner.run(&cmd, repo, Duration::from_secs(TOOL_TIMEOUT_S))? {
        Outcome::Done(run) => parse(paths, &run),
        Outcome::TimedOut => Err(GateError::crash(format!("TimeoutExpired: {SELENE_TOOL}"))),
    }
}
