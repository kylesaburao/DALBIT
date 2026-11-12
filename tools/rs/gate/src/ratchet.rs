//! The ratchet's rules, ported from code_quality_test.py: `worse`, `better`, `new_file_debt`,
//! `missing_key_outcome`, `keys_absent_everywhere` and `totals`. Values are Python's (a baseline entry's are whatever
//! its JSON holds), compared with Python's operators.

use std::collections::BTreeSet;

use crate::py::json::Value;
use crate::py::ops::{TypeError, contains, eq, gt, lt, truthy};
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
    Ok(gt(now, old)?.then(|| format!("{key} {} > baseline {}", now.py_str(), old.py_str())))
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

/// The count keys absent from every baseline entry still in scope (Python's `keys_absent_everywhere`).
pub fn keys_absent_everywhere(base: &[(String, Value)], paths: &[String]) -> Result<BTreeSet<String>, TypeError> {
    let entries: Vec<&Value> = paths.iter().filter_map(|p| lookup(base, p)).collect();
    let mut out = BTreeSet::new();
    if entries.is_empty() {
        return Ok(out);
    }
    for key in COUNTS {
        let mut absent = true;
        for rec in &entries {
            if contains(rec, key)? {
                absent = false;
                break;
            }
        }
        if absent {
            out.insert(key.to_owned());
        }
    }
    Ok(out)
}

/// A baseline dict's entry for `path` (Python's `base[path]` after `path in base`).
pub fn lookup<'a>(base: &'a [(String, Value)], path: &str) -> Option<&'a Value> {
    base.iter().find(|(p, _)| p == path).map(|(_, v)| v)
}

/// `(note, failure)` for a baseline entry that lacks a count key; one of the two is `None` (Python's
/// `missing_key_outcome`).
pub fn missing_key_outcome(
    path: &str,
    key: &str,
    measured: &Value,
    rebaseline: bool,
    absent_everywhere: bool,
) -> (Option<String>, Option<String>) {
    if !rebaseline {
        return (
            None,
            Some(format!(
                "FAIL {key} {path}: not in the baseline entry (record it with --rebaseline)"
            )),
        );
    }
    let shown = measured.py_str();
    if absent_everywhere || eq(measured, &Value::Int(0)) {
        let note = format!("FILLED {path} {key} {shown} (the entry lacked the key; filled from the measured count)");
        return (Some(note), None);
    }
    let failure = format!("FAIL new-debt {path}: {NEW_FILE_DEBT} {key} {shown} (the entry lacks the key)");
    (None, Some(failure))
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
