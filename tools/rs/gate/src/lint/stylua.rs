//! StyLua's check run and its JSON lines, ported from code_quality_test.py's `stylua` (check mode only: it never
//! writes).

use std::collections::BTreeMap;
use std::path::Path;
use std::time::Duration;

use crate::analyze::driver::TOOL_TIMEOUT_S;
use crate::error::GateError;
use crate::lint::LINT_THREADS;
use crate::proc::{Completed, Outcome, Runner};
use crate::py::json::{Value, dumps, loads};
use crate::py::ops::contains;
use crate::py::text::{splitlines, strip};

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
/// A StyLua error's `type`.
const ERROR_TYPE: &str = "error";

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

fn crash(what: &str) -> GateError {
    GateError::crash(format!("{what} in StyLua's output"))
}

/// `e.get(key)` on a value Python calls `.get` on.
fn get<'a>(value: &'a Value, key: &str) -> Result<Option<&'a Value>, GateError> {
    match value {
        Value::Object(_) => Ok(value.get(key)),
        _ => Err(crash("AttributeError: .get on a non-object")),
    }
}

/// Reads one StyLua run's output (Python's loop in `stylua`, over stdout, a newline, then stderr).
pub fn parse(paths: &[String], run: &Completed) -> Result<StyluaRun, GateError> {
    let mut result = StyluaRun {
        hunks: paths.iter().map(|p| (p.clone(), 0)).collect(),
        ..StyluaRun::default()
    };
    let joined = format!("{}\n{}", run.stdout, run.stderr);
    for line in splitlines(&joined) {
        let Some(d) = loads(line) else {
            if !strip(line).is_empty() {
                result.errors.push(strip(line).to_owned());
            }
            continue;
        };
        if matches!(d, Value::Null | Value::Bool(_) | Value::Int(_) | Value::Float(_)) {
            return Err(crash("TypeError: `in` on a number"));
        }
        let names_file = contains(&d, FILE)?;
        let file = if names_file { Some(file_of(&d)?) } else { None };
        if let Some(Some(path)) = file
            .as_ref()
            .map(|f| f.as_ref().filter(|p| result.hunks.contains_key(*p)))
        {
            let mismatches = get(&d, "mismatches")?;
            let count = match mismatches {
                None => 0,
                Some(Value::Array(items)) => items.len() as u64,
                Some(Value::Str(text)) => text.chars().count() as u64,
                Some(Value::Object(pairs)) => pairs.len() as u64,
                Some(_) => return Err(crash("TypeError: len() of a number")),
            };
            result.hunks.insert(path.clone(), count);
        } else if let Value::Array(items) = &d {
            for e in items {
                parse_error(e, &mut result)?;
            }
        } else if get(&d, "type")?.and_then(Value::as_str) == Some(ERROR_TYPE) {
            let message = get(&d, "message")?.map_or_else(|| line.to_owned(), Value::py_str);
            result.errors.push(message);
        }
    }
    Ok(result)
}

/// `d["file"]` once `"file" in d` held: the path when it is a string Python could find in its dict.
fn file_of(d: &Value) -> Result<Option<String>, GateError> {
    match d {
        Value::Object(_) => match d.get(FILE) {
            Some(Value::Str(text)) => Ok(Some(text.clone())),
            Some(Value::Array(_) | Value::Object(_)) => Err(crash("TypeError: unhashable type")),
            _ => Ok(None),
        },
        _ => Err(crash("TypeError: indexing a list or string by \"file\"")),
    }
}

/// One error object of StyLua's error list.
fn parse_error(e: &Value, result: &mut StyluaRun) -> Result<(), GateError> {
    let where_ = get(e, FILENAME)?;
    let path = match where_ {
        Some(Value::Str(text)) if result.hunks.contains_key(text) => Some(text.clone()),
        Some(Value::Array(_) | Value::Object(_)) => return Err(crash("TypeError: unhashable type")),
        _ => None,
    };
    match path {
        Some(path) => {
            let message = get(e, "message")?.map_or_else(|| "None".to_owned(), Value::py_str);
            let location = get(e, "location")?;
            let start = match location {
                None => "None".to_owned(),
                Some(location) => get(location, "start_line")?.map_or_else(|| "None".to_owned(), Value::py_str),
            };
            result
                .unparsed
                .insert(path, format!("stylua: {message} at line {start}"));
        }
        None => result.errors.push(dumps(e)),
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
