//! The ratchet's rules: `worse`, `better`, `new_file_debt`, `judge` (a key against the base with the accepted raises)
//! and `totals`. Values are as the record holds them, compared with Python's operators.

use crate::exceptions::{Exception, find};
use crate::py::json::Value;
use crate::py::ops::{TypeError, eq, gt, lt, truthy};
use crate::record::{ANALYZE, COUNTS, Record, STRICT, TOO_COMPLEX};

/// Python's `NEW_FILE_DEBT`.
pub const NEW_FILE_DEBT: &str = "a new file starts at 0, it has";

fn is_too_complex(value: &Value) -> bool {
    value.as_str() == Some(TOO_COMPLEX)
}

/// Why `now` is worse than `old` for this key, or `None` (Python's `worse`).
pub fn worse(key: &str, now: &Value, old: &Value) -> Result<Option<String>, TypeError> {
    if key == STRICT {
        return Ok((truthy(old) && !truthy(now)).then(|| "no longer --!strict".to_owned()));
    }
    if *now == Value::Null {
        return Ok(Some(format!("{key} timed out")));
    }
    if key == ANALYZE && is_too_complex(now) {
        return Ok((!is_too_complex(old)).then(|| format!("analyze {} -> too complex to typecheck", old.py_str())));
    }
    if key == ANALYZE && is_too_complex(old) {
        return Ok(None);
    }
    Ok(gt(now, old)?.then(|| format!("{key} {} > base {}", now.py_str(), old.py_str())))
}

/// Python's `isinstance(value, int)` (a `bool` is an `int`).
fn is_int(value: &Value) -> bool {
    matches!(value, Value::Int(_) | Value::Bool(_))
}

/// True when `now` improves on `old` for this key: a count went down, or the file became strict (Python's `better`).
pub fn better(key: &str, now: &Value, old: &Value) -> Result<bool, TypeError> {
    if key == STRICT {
        return Ok(truthy(now) && !truthy(old));
    }
    if !is_int(now) || !is_int(old) {
        return Ok(false);
    }
    lt(now, old)
}

/// What a new file carries above zero, as text, or an empty string (Python's `new_file_debt`).
pub fn new_file_debt(rec: &Record) -> String {
    let zero = Value::Int(0);
    let debt: Vec<String> = COUNTS
        .iter()
        .filter_map(|key| {
            let value = rec.get(key);
            (!eq(&value, &zero)).then(|| format!("{key} {}", value.py_str()))
        })
        .collect();
    debt.join(", ")
}

/// What the ratchet says of one key: it passes, it rose but an accepted raise allows it, or it fails.
#[derive(Debug, Clone, PartialEq)]
pub enum Judged<'a> {
    /// Not worse than the base.
    Pass,
    /// Worse than the base (the reason), within the accepted raise.
    Allowed(String, &'a Exception),
    /// Worse than the base: the reason.
    Fail(String),
}

/// `path`'s `key` at `now` against the base's `old`, with the accepted raises in `exceptions`: a raise passes only
/// when a line for this path and key starts at `old` and `now` is not worse than its `to`.
pub fn judge<'a>(
    path: &str,
    key: &str,
    now: &Value,
    old: &Value,
    exceptions: &'a [Exception],
) -> Result<Judged<'a>, TypeError> {
    let Some(why) = worse(key, now, old)? else {
        return Ok(Judged::Pass);
    };
    if let Some(exception) = find(exceptions, path, key, old)
        && worse(key, now, &exception.to)?.is_none()
    {
        return Ok(Judged::Allowed(why, exception));
    }
    Ok(Judged::Fail(why))
}

/// The totals line's text (Python's `totals`).
pub fn totals(records: &[&Record]) -> String {
    use crate::record::Analyzed;
    let sum = |f: &dyn Fn(&Record) -> u64| records.iter().map(|r| f(r)).sum::<u64>();
    let strict = records.iter().filter(|r| r.strict).count();
    let analyze = sum(&|r| if let Analyzed::Count(n) = r.analyze { n } else { 0 });
    let complex = records.iter().filter(|r| r.analyze == Analyzed::TooComplex).count();
    format!(
        "{strict} of {} files strict, {} literal accesses, {analyze} analyze diagnostics, {complex} too-complex files, \
         {} selene errors, {} selene warnings, {} stylua hunks, {} any casts",
        records.len(),
        sum(&|r| r.literals),
        sum(&|r| r.selene_errors),
        sum(&|r| r.selene_warnings),
        sum(&|r| r.stylua_hunks),
        sum(&|r| r.any_casts),
    )
}
