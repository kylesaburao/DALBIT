//! The ratchet's two per-file branches: a file the base doesn't hold (a new file), and one it does.

use crate::counts::STRICT_DIRECTIVE;
use crate::exceptions::Exception;
use crate::py::json::Value;
use crate::py::ops::TypeError;
use crate::ratchet::{self, Judged};
use crate::record::{COUNTS, KEYS, Record, STRICT};
use crate::run::Gate;

/// The base a new file is held to: strict, with every count 0.
fn new_file_base(key: &str) -> Value {
    if key == STRICT {
        Value::Bool(true)
    } else {
        Value::Int(0)
    }
}

/// The note for a raise an accepted line allows.
fn allowed_note(p: &str, why: &str, exception: &Exception) -> String {
    format!(
        "ACCEPTED {p}: {why}, allowed up to {} ({})",
        exception.to.py_str(),
        exception.words
    )
}

impl Gate<'_> {
    /// A file the base doesn't hold: it must be strict, with every count 0, unless an accepted raise allows it. A
    /// passing file gets a NEW note.
    pub(crate) fn new_file(
        &self,
        p: &str,
        rec: &Record,
        exceptions: &[Exception],
        failures: &mut Vec<String>,
        notes: &mut Vec<String>,
    ) -> Result<(), TypeError> {
        match ratchet::judge(p, STRICT, &rec.get(STRICT), &new_file_base(STRICT), exceptions)? {
            Judged::Pass => {}
            Judged::Allowed(why, exception) => notes.push(allowed_note(p, &why, exception)),
            Judged::Fail(_) => {
                failures.push(format!(
                    "FAIL strict {p}: new file does not start with {STRICT_DIRECTIVE}"
                ));
                return Ok(());
            }
        }
        let mut debt = Vec::new();
        for key in COUNTS {
            let now = rec.get(key);
            match ratchet::judge(p, key, &now, &new_file_base(key), exceptions)? {
                Judged::Pass => {}
                Judged::Allowed(why, exception) => notes.push(allowed_note(p, &why, exception)),
                Judged::Fail(_) => debt.push(format!("{key} {}", now.py_str())),
            }
        }
        if debt.is_empty() {
            notes.push(format!("NEW {p}: strict, every count 0"));
        } else {
            failures.push(format!(
                "FAIL new-debt {p}: {} {}",
                ratchet::NEW_FILE_DEBT,
                debt.join(", ")
            ));
        }
        Ok(())
    }

    /// A file the base holds: each key against the base's record.
    pub(crate) fn known_file(
        &self,
        p: &str,
        rec: &Record,
        base: &Record,
        exceptions: &[Exception],
        failures: &mut Vec<String>,
        notes: &mut Vec<String>,
    ) -> Result<(), TypeError> {
        for key in KEYS {
            match ratchet::judge(p, key, &rec.get(key), &base.get(key), exceptions)? {
                Judged::Pass => {}
                Judged::Allowed(why, exception) => notes.push(allowed_note(p, &why, exception)),
                Judged::Fail(why) => failures.push(format!("FAIL {key} {p}: {why}")),
            }
        }
        Ok(())
    }
}
