//! The baseline file, studio/gates/code_quality_baseline.json: read as Python's `json.load` reads it and written in
//! `write_baseline`'s exact format. Only the gate's `--rebaseline` writes it.

use std::fs;
use std::io;
use std::path::Path;

use crate::error::GateError;
use crate::py::json::{Value, dumps, dumps_str, loads};
use crate::record::KEYS;

/// Python's `BASELINE`, relative to the repo root.
pub const BASELINE: &str = "studio/gates/code_quality_baseline.json";

/// The baseline's entries in file order (Python's `load_baseline`): empty when the file doesn't exist.
pub fn load(repo: &Path) -> Result<Vec<(String, Value)>, GateError> {
    let path = repo.join(BASELINE);
    let text = match fs::read(&path) {
        Ok(bytes) => String::from_utf8(bytes).map_err(|_| GateError::crash(format!("{BASELINE} is not UTF-8")))?,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(Vec::new()),
        Err(error) => return Err(GateError::io("read", &path, error)),
    };
    match loads(&text) {
        Some(Value::Object(pairs)) => Ok(pairs),
        Some(other) => Err(GateError::crash(format!(
            "{BASELINE} holds a {} where the gate needs an object",
            crate::py::ops::type_name(&other)
        ))),
        None => Err(GateError::crash(format!("{BASELINE} is not valid JSON"))),
    }
}

/// Writes `records` to `out` in Python's `write_baseline` format: rows sorted by path, each with [`KEYS`] in order.
/// Like the Python, which writes row by row into the open file, a row lacking a key stops the write part-way with
/// Python's `KeyError`, leaving the rows before it written.
pub fn render_to(records: &[(String, Value)], out: &mut dyn io::Write) -> Result<(), GateError> {
    let mut rows: Vec<&(String, Value)> = records.iter().collect();
    rows.sort_by(|a, b| a.0.cmp(&b.0));
    let fail = |e: io::Error| GateError::io("write", Path::new(BASELINE), e);
    out.write_all(b"{\n").map_err(fail)?;
    for (k, (path, rec)) in rows.iter().enumerate() {
        let mut fields = Vec::with_capacity(KEYS.len());
        for key in KEYS {
            let value = rec
                .get(key)
                .ok_or_else(|| GateError::crash(format!("KeyError: '{key}' (baseline row {path})")))?;
            fields.push(format!("{}: {}", dumps_str(key), dumps(value)));
        }
        let comma = if k + 1 < rows.len() { "," } else { "" };
        out.write_all(format!("  {}: {{{}}}{comma}\n", dumps_str(path), fields.join(", ")).as_bytes())
            .map_err(fail)?;
    }
    out.write_all(b"}\n").map_err(fail)
}

/// Writes the baseline (Python's `write_baseline`).
pub fn write(repo: &Path, records: &[(String, Value)]) -> Result<(), GateError> {
    let path = repo.join(BASELINE);
    let mut file = fs::File::create(&path).map_err(|e| GateError::io("write", &path, e))?;
    render_to(records, &mut file)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn renders_python_rows() {
        let row = |strict| {
            Value::Object(
                KEYS.iter()
                    .map(|k| {
                        (
                            (*k).to_owned(),
                            if *k == "strict" {
                                Value::Bool(strict)
                            } else {
                                Value::Int(0)
                            },
                        )
                    })
                    .collect(),
            )
        };
        let mut bytes = Vec::new();
        render_to(&[("b".into(), row(false)), ("a".into(), row(true))], &mut bytes).unwrap();
        let text = String::from_utf8(bytes).unwrap();
        assert_eq!(
            text,
            "{\n  \"a\": {\"strict\": true, \"literals\": 0, \"analyze\": 0, \"selene_errors\": 0, \"selene_warnings\": 0, \
             \"stylua_hunks\": 0, \"any_casts\": 0},\n  \"b\": {\"strict\": false, \"literals\": 0, \"analyze\": 0, \
             \"selene_errors\": 0, \"selene_warnings\": 0, \"stylua_hunks\": 0, \"any_casts\": 0}\n}\n"
        );
    }
}
