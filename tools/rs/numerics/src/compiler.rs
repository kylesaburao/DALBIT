//! generate.py `run_compiler`: the offline compiler (`extract_numerics.luau`) bundled with Kit's chunk and the stubs'
//! host as its first sources and the mode and data arguments after them, run by luau at the virtual runner's path in a
//! private copy of `studio/`; its `PREPARED ` record lines parsed (a `PHASE parse record` pair each), every other stdout
//! line passed through, and its stderr kept in a file of its own.
//!
//! A failed child is `offline compiler failed with exit <status>: <stderr, or the no-text note>`; a record that isn't
//! JSON fails only when the child exits 0; a successful child's stderr text is printed after its output.

use std::fs;
use std::io::Write;
use std::os::unix::process::ExitStatusExt;
use std::path::Path;
use std::time::Instant;

use luaubundle::Source;
use serde_json::Value;

use crate::error::{self, Error, Result};
use crate::names::keys;
use crate::names::{RECORD_PREFIX, RUNNER, STDERR_NAME, STUBS_HOST, TEMP_PREFIX, VIRTUAL_RUNNER};
use crate::py;
use crate::pyjson;

/// The detail of a failed child with no stderr text.
const NO_ERROR_TEXT: &str = "no error text; see preceding phase lines";

/// The compiler's records: those without data (coverage and Kit reads) and the prepared tracks.
#[derive(Debug, Default)]
pub struct Records {
    pub coverage: Vec<Value>,
    pub prepared: Vec<Value>,
}

/// One line on `out`, flushed.
pub fn say(out: &mut dyn Write, line: &str) -> Result<()> {
    writeln!(out, "{line}")
        .and_then(|()| out.flush())
        .map_err(|e| error::os(&e, None))
}

/// Runs the compiler in `mode` with `extra` data arguments (each a string), plain when asked.
pub fn run_compiler(repo: &Path, mode: &str, extra: &[&str], plain: bool, out: &mut dyn Write) -> Result<Records> {
    let source = py::read_text(&repo.join(RUNNER))?;
    let bundled = luaubundle::bundle_text(repo, &source, &[Source::Kit, Source::File(STUBS_HOST)])?;
    let arguments: Vec<String> = std::iter::once(mode)
        .chain(extra.iter().copied())
        .map(pyjson::dumps_str_unicode)
        .collect();
    let bundled = luaubundle::with_args(&bundled, &arguments);
    let temp = luaubundle::TempDir::new(TEMP_PREFIX)?;
    let script = luaubundle::mirror(repo, temp.path(), Path::new(VIRTUAL_RUNNER))?;
    fs::write(&script, bundled).map_err(|e| error::os(&e, Some(&script)))?;
    let mut records = Records::default();
    let mut parse_failure: Option<Error> = None;
    let mut write_failure: Option<Error> = None;
    let streamed = luaubundle::stream(
        luaubundle::luau_command(repo, &script, plain),
        &temp.path().join(STDERR_NAME),
        |line| {
            if write_failure.is_some() {
                return;
            }
            let result = take_line(line, &mut records, &mut parse_failure, out);
            if let Err(e) = result {
                write_failure = Some(e);
            }
        },
    )?;
    drop(temp);
    if let Some(e) = write_failure {
        return Err(e);
    }
    let stderr_text = String::from_utf8_lossy(&streamed.stderr).into_owned();
    let stderr_text = py::strip(&stderr_text);
    let status = streamed
        .status
        .code()
        .or_else(|| streamed.status.signal().map(|s| -s))
        .unwrap_or(-1);
    if status != 0 {
        let detail = if stderr_text.is_empty() {
            NO_ERROR_TEXT
        } else {
            stderr_text
        };
        return error::value(format!("offline compiler failed with exit {status}: {detail}"));
    }
    if let Some(e) = parse_failure {
        return Err(e);
    }
    if !stderr_text.is_empty() {
        say(out, stderr_text)?;
    }
    Ok(records)
}

/// One stdout line: a record parsed into `records` with its PHASE pair, or the line passed through.
fn take_line(line: &str, records: &mut Records, parse_failure: &mut Option<Error>, out: &mut dyn Write) -> Result<()> {
    let Some(encoded) = line.strip_prefix(RECORD_PREFIX) else {
        return say(out, line);
    };
    let started = Instant::now();
    say(
        out,
        &format!("PHASE parse record start transport_bytes={}", encoded.len()),
    )?;
    let mut record: Value = match serde_json::from_str(encoded) {
        Ok(record) => record,
        Err(e) => {
            if parse_failure.is_none() {
                *parse_failure = Some(Error::Value(e.to_string()));
            }
            return Ok(());
        }
    };
    if py::contains(&record, keys::DATA)? {
        if let Value::Object(map) = &mut record {
            map.insert(keys::TRANSPORT_BYTES.to_owned(), Value::from(encoded.len()));
        }
        records.prepared.push(record);
    } else {
        records.coverage.push(record);
    }
    say(
        out,
        &format!("PHASE parse record done seconds={:.6}", started.elapsed().as_secs_f64()),
    )
}
