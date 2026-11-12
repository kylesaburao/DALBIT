//! The ratchet's two per-file branches of Python's `run`: a file not in the baseline, and one that is.

use std::collections::BTreeSet;

use crate::counts::STRICT_DIRECTIVE;
use crate::error::GateError;
use crate::py::json::Value;
use crate::ratchet;
use crate::record::{COUNTS, KEYS, Record};
use crate::run::Gate;

impl Gate<'_> {
    /// A file not in the baseline (Python's `if p not in base` branch). `check_new` (`--check-new`, never with
    /// `rebaseline`) runs `--rebaseline`'s checks, strict and then the debt, with their lines, and records nothing: a
    /// file that passes them gets a NEW note instead of the plain run's `FAIL new` line.
    pub(crate) fn new_file(
        &self,
        p: &str,
        rec: &Record,
        (rebaseline, allow_raise, check_new): (bool, bool, bool),
        failures: &mut Vec<String>,
        notes: &mut Vec<String>,
        written: &mut Vec<(String, Value)>,
    ) {
        if !rec.strict && !allow_raise {
            failures.push(format!(
                "FAIL strict {p}: new file does not start with {STRICT_DIRECTIVE}"
            ));
        } else if rebaseline || check_new {
            let debt = ratchet::new_file_debt(rec);
            if !debt.is_empty() && !allow_raise {
                failures.push(format!("FAIL new-debt {p}: {} {debt}", ratchet::NEW_FILE_DEBT));
                return;
            }
            if check_new {
                notes.push(format!("NEW {p}: strict, every count 0 (record it with --rebaseline)"));
                return;
            }
            written.push((p.to_owned(), rec.to_value()));
            notes.push(format!("ADDED {p}"));
            if !rec.strict {
                self.out.tamper_warning(&format!("recorded non-strict new file {p}"));
            }
            if !debt.is_empty() {
                self.out.tamper_warning(&format!("recorded new file {p} with {debt}"));
            }
        } else {
            failures.push(format!(
                "FAIL new {p}: not in the baseline (record it with --rebaseline)"
            ));
        }
    }

    /// A file in the baseline: its kept row (Python's loop body after `old = base[p]`).
    #[allow(clippy::too_many_arguments)]
    pub(crate) fn known_file(
        &self,
        p: &str,
        rec: &Record,
        old: &Value,
        (rebaseline, allow_raise): (bool, bool),
        new_keys: &BTreeSet<String>,
        failures: &mut Vec<String>,
        notes: &mut Vec<String>,
        lowered: &mut Vec<String>,
    ) -> Result<Value, GateError> {
        if !matches!(old, Value::Object(_)) {
            return Err(GateError::crash(format!(
                "AttributeError: the baseline entry of {p} is not an object"
            )));
        }
        let mut kept: Vec<(String, Value)> = KEYS.iter().map(|k| ((*k).to_owned(), rec.get(k))).collect();
        let mut missing = Vec::new();
        for key in COUNTS {
            if !crate::py::ops::contains(old, key)? {
                missing.push(key);
            }
        }
        for key in &missing {
            let (note, failure) =
                ratchet::missing_key_outcome(p, key, &rec.get(key), rebaseline, new_keys.contains(*key));
            notes.extend(note);
            failures.extend(failure);
        }
        let present: Vec<&str> = KEYS.iter().copied().filter(|k| !missing.contains(k)).collect();
        let old_of = |key: &str| old.get(key).cloned().unwrap_or(Value::Null);
        for key in &present {
            if ratchet::better(key, &rec.get(key), &old_of(key))? {
                lowered.push(format!(
                    "{p} {key} {} -> {}",
                    old_of(key).py_str(),
                    rec.get(key).py_str()
                ));
            }
        }
        for key in &present {
            let Some(why) = ratchet::worse(key, &rec.get(key), &old_of(key))? else {
                continue;
            };
            if rebaseline && allow_raise {
                notes.push(format!("RAISED {p}: {why}"));
                self.out.tamper_warning(&format!("raised {key} in {p} ({why})"));
            } else {
                failures.push(format!("FAIL {key} {p}: {why}"));
                if let Some(slot) = kept.iter_mut().find(|(k, _)| k == key) {
                    slot.1 = old_of(key);
                }
            }
        }
        Ok(Value::Object(kept))
    }
}
