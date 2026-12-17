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
use std::path::{Path, PathBuf};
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
/// A side-by-side run's script, beside the virtual runner: this and its job number.
const JOB_SCRIPT_STEM: &str = "PreparedExport-";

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

/// The compiler bundled once, run in a private copy of `studio/` that every run of it shares: each run writes its own
/// script (the bundle and its data arguments) beside the virtual runner's path and keeps its own stderr file.
#[derive(Debug)]
pub struct Compiler {
    repo: PathBuf,
    plain: bool,
    bundled: String,
    temp: luaubundle::TempDir,
    script: PathBuf,
}

impl Compiler {
    /// Bundles the compiler with Kit's chunk and the stubs' host and mirrors `studio/` for its runs.
    pub fn new(repo: &Path, plain: bool) -> Result<Self> {
        Self::prepare(repo, plain, true)
    }

    fn prepare(repo: &Path, plain: bool, narrow: bool) -> Result<Self> {
        let temp = luaubundle::TempDir::new(TEMP_PREFIX)?;
        let inputs = crate::inputs::compiler_inputs(repo)?;
        luaubundle::tree::mirror_files(repo, temp.path(), inputs.iter().map(PathBuf::as_path))?;
        if !narrow || !crate::inputs::imports_known(temp.path())? {
            luaubundle::mirror(repo, temp.path(), Path::new(VIRTUAL_RUNNER))?;
        }
        let source = py::read_text(&temp.path().join(RUNNER))?;
        let bundled = luaubundle::bundle_text(temp.path(), &source, &[Source::Kit, Source::File(STUBS_HOST)])?;
        let script = temp.path().join(VIRTUAL_RUNNER);
        Ok(Self {
            repo: repo.to_path_buf(),
            plain,
            bundled,
            temp,
            script,
        })
    }

    /// The exact inputs shared by the compiler, Kit tracer and manifest.
    pub(crate) fn snapshot(&self) -> &Path {
        self.temp.path()
    }

    /// Runs the compiler with `arguments` (the mode first, then its data arguments, each a string); `job` names the run's
    /// own script and stderr file, so runs of one compiler can be side by side (`None` is the virtual runner's own path).
    pub fn run(&self, job: Option<usize>, arguments: &[&str], out: &mut dyn Write) -> Result<Records> {
        let arguments: Vec<String> = arguments.iter().map(|a| pyjson::dumps_str_unicode(a)).collect();
        let bundled = luaubundle::with_args(&self.bundled, &arguments);
        let (script, stderr) = match job {
            None => (self.script.clone(), self.temp.path().join(STDERR_NAME)),
            Some(n) => (
                self.script.with_file_name(format!("{JOB_SCRIPT_STEM}{n}.luau")),
                self.temp.path().join(format!("{n}-{STDERR_NAME}")),
            ),
        };
        fs::write(&script, bundled).map_err(|e| error::os(&e, Some(&script)))?;
        let quiet_reads = job.is_some();
        let result = execute(
            luaubundle::luau_command(&self.repo, &script, self.plain),
            &stderr,
            quiet_reads,
            out,
        );
        if job.is_some() {
            let _ = fs::remove_file(&script);
        }
        result
    }
}

/// Runs the compiler in `mode` with `extra` data arguments (each a string), plain when asked.
pub fn run_compiler(repo: &Path, mode: &str, extra: &[&str], plain: bool, out: &mut dyn Write) -> Result<Records> {
    let arguments: Vec<&str> = std::iter::once(mode).chain(extra.iter().copied()).collect();
    let narrow = matches!(
        mode,
        crate::names::MODE_COVERAGE | crate::names::MODE_FIRST | crate::names::MODE_ALL
    );
    Compiler::prepare(repo, plain, narrow)?.run(None, &arguments, out)
}

/// The run of the luau command: the records it prints, its lines passed to `out`, its failure. With `quiet_reads` a
/// Kit reads record has no `PHASE parse record` pair (a run among side-by-side runs: the generator prints one pair for
/// the reads it joins).
fn execute(
    command: std::process::Command,
    stderr_path: &Path,
    quiet_reads: bool,
    out: &mut dyn Write,
) -> Result<Records> {
    let mut records = Records::default();
    let mut parse_failure: Option<Error> = None;
    let mut write_failure: Option<Error> = None;
    let streamed = luaubundle::stream(command, stderr_path, |line| {
        if write_failure.is_some() {
            return;
        }
        let result = take_line(line, &mut records, &mut parse_failure, quiet_reads, out);
        if let Err(e) = result {
            write_failure = Some(e);
        }
    })?;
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
fn take_line(
    line: &str,
    records: &mut Records,
    parse_failure: &mut Option<Error>,
    quiet_reads: bool,
    out: &mut dyn Write,
) -> Result<()> {
    let Some(encoded) = line.strip_prefix(RECORD_PREFIX) else {
        return say(out, line);
    };
    let started = Instant::now();
    let start_line = format!("PHASE parse record start transport_bytes={}", encoded.len());
    if !quiet_reads {
        say(out, &start_line)?;
    }
    let mut record: Value = match serde_json::from_str(encoded) {
        Ok(record) => record,
        Err(e) => {
            if quiet_reads {
                say(out, &start_line)?;
            }
            if parse_failure.is_none() {
                *parse_failure = Some(Error::Value(e.to_string()));
            }
            return Ok(());
        }
    };
    floats(&mut record);
    let quiet = quiet_reads && py::contains(&record, keys::KIT_READS)?;
    if quiet_reads && !quiet {
        say(out, &start_line)?;
    }
    if py::contains(&record, keys::DATA)? {
        if let Value::Object(map) = &mut record {
            map.insert(keys::TRANSPORT_BYTES.to_owned(), Value::from(encoded.len()));
        }
        records.prepared.push(record);
    } else {
        records.coverage.push(record);
    }
    if quiet {
        return Ok(());
    }
    say(
        out,
        &format!("PHASE parse record done seconds={:.6}", started.elapsed().as_secs_f64()),
    )
}

/// Every integer of `value` as the float Python reads it (`json.loads(.., parse_int=float)`).
fn floats(value: &mut Value) {
    match value {
        Value::Number(n) => {
            if let Some(i) = n.as_i64() {
                *value = float_value(i as f64);
            } else if let Some(u) = n.as_u64() {
                *value = float_value(u as f64);
            }
        }
        Value::Array(items) => items.iter_mut().for_each(floats),
        Value::Object(map) => map.values_mut().for_each(floats),
        _ => {}
    }
}

/// A float as a JSON number (an integer-valued one stays a float).
fn float_value(x: f64) -> Value {
    serde_json::Number::from_f64(x).map_or(Value::Null, Value::Number)
}

#[cfg(test)]
mod mirror_tests {
    use super::*;
    #[test]
    fn ordinary_modes_mirror_unknown_imports() -> Result<()> {
        let root = Path::new(env!("CARGO_MANIFEST_DIR")).join("../../..");
        let fixture = luaubundle::TempDir::new(TEMP_PREFIX)?;
        let repo = fixture.path();
        let inputs = crate::inputs::compiler_inputs(&root)?;
        luaubundle::tree::mirror_files(&root, repo, inputs.iter().map(PathBuf::as_path))?;
        let extra = repo.join("studio/club/tests/Extra.luau");
        fs::write(&extra, "return 12").map_err(|e| error::os(&e, Some(&extra)))?;
        for call in ["require (\"./Extra\")", "require(name)"] {
            let source = format!("local name = \"./Extra\"\nassert({call} == 12)\n");
            fs::write(repo.join(RUNNER), source).map_err(|e| error::os(&e, None))?;
            let compiler = Compiler::new(repo, true)?;
            assert!(compiler.snapshot().join("studio/club/tests/Extra.luau").is_file());
            compiler.run(None, &[crate::names::MODE_COVERAGE], &mut Vec::new())?;
            assert!(crate::inputs::verify_snapshot(repo, compiler.snapshot()).is_err());
        }
        Ok(())
    }
}
