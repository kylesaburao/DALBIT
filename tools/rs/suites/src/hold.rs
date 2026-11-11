//! The hold (studio/gates/hold.py, docs/BUILDER.md "Heavy runs" item 3): the machine-wide file that holds suites while
//! a delivery's regeneration runs alone. This ports the part run_suites.py uses: reading the file
//! ([`read_hold`]) and the one refusal line for a run ([`hold_refusal`]). Python and Rust read the same file under the
//! same names ([`HOLD_FILE`], [`HOLD_FILE_ENV`]).
//!
//! An unreadable file refuses, as in the Python, with [`UNREADABLE`]'s line; its `why` is the Python's text for a
//! missing or wrong key and for a non-object, and serde_json's text (not CPython's) for a file that isn't JSON.

use std::collections::{BTreeMap, BTreeSet};
use std::ffi::OsString;
use std::io;

use serde_json::Value;

use crate::template::fill;

/// The hold file, beside machine_lock.py's lock files (`HOLD_FILE`, studio/gates/hold.py:43).
pub const HOLD_FILE: &str = "/private/tmp/moonlight-hold.json";
/// Overrides [`HOLD_FILE`]'s path, so a test never touches the real one (`HOLD_FILE_ENV`, studio/gates/hold.py:44).
pub const HOLD_FILE_ENV: &str = "MOONLIGHT_HOLD_FILE";
/// The file's keys (`KEY_*`, studio/gates/hold.py:46 to 51).
pub const KEY_SUITES: &str = "suites";
/// Who set it.
pub const KEY_USER: &str = "user";
/// Where it was set.
pub const KEY_WHERE: &str = "where";
/// Why.
pub const KEY_REASON: &str = "reason";
/// When.
pub const KEY_SINCE: &str = "since";
/// The regeneration's tag, or null.
pub const KEY_REGEN: &str = "regen";
/// The keys holding text (`TEXT_KEYS`, studio/gates/hold.py:52).
const TEXT_KEYS: [&str; 4] = [KEY_USER, KEY_WHERE, KEY_REASON, KEY_SINCE];
/// run_suites exits with this when the hold refuses it (`HOLD_EXIT`, studio/gates/hold.py:55).
pub const HOLD_EXIT: i32 = 3;
/// Joins suite names and reaches (`SUITE_SEPARATOR`, studio/gates/hold.py:57).
const SUITE_SEPARATOR: &str = ", ";
/// A hold of no suite, in its summary (`NO_SUITES`, studio/gates/hold.py:58).
const NO_SUITES: &str = "no suites";
/// A hold with no reason, in its summary (`NO_REASON`, studio/gates/hold.py:59).
const NO_REASON: &str = "no reason given";
/// The setter in a summary (`SETTER`, studio/gates/hold.py:61).
const SETTER: &str = "{user} in {where}";
/// A hold's summary (`SUMMARY`, studio/gates/hold.py:62).
const SUMMARY: &str = "{suites} ({setter}, {reason})";
/// The line of a hold file that can't be read (`UNREADABLE`, studio/gates/hold.py:64).
pub const UNREADABLE: &str = "REFUSED by the hold: the hold file {path} can't be read: {why}";
/// The line of a refused `--only` run (`REFUSED`, studio/gates/hold.py:65).
pub const REFUSED: &str = "REFUSED by the hold: {reaches}; hold: {summary}";
/// A selected suite that is held (`REACH_HELD`, studio/gates/hold.py:66).
const REACH_HELD: &str = "{held} is held";
/// A selected suite reaching a held one (`REACH_VIA`, studio/gates/hold.py:67).
const REACH_VIA: &str = "{via} reaches held {held}";
/// The line of a refused full run (`FULL_REFUSED`, studio/gates/hold.py:68).
pub const FULL_REFUSED: &str = "REFUSED by the hold: a full run runs every held suite; hold: {summary}";
/// The line of an `--only` run under a hold of suites whose closures the walk couldn't give (`REACH_FAILED`,
/// studio/gates/run_suites.py:102): the Python runs `which_suites --reach`, this tool the same walk in-process, so
/// `code` is which_suites' exit on an error and `why` its error line.
pub const REACH_FAILED: &str = "REFUSED by the hold: which_suites --reach failed (exit {code}): {why}";
/// Python's message for a value that isn't a JSON object (studio/gates/hold.py:115).
const NOT_OBJECT: &str = "not a JSON object";
/// Python's messages for bad keys (`parse_hold`, studio/gates/hold.py:118 to 126), each with the key's repr.
const BAD_SUITES: &str = "{key} is not a list of suite names";
const BAD_TEXT: &str = "{key} is missing or not text";
const MISSING: &str = "{key} is missing";
const BAD_REGEN: &str = "{key} is neither null nor a tag";
/// Python's text of an OS error (`str(OSError)`): `[Errno <n>] <strerror>: '<path>'`.
const OS_ERROR: &str = "[Errno {errno}] {strerror}: '{path}'";
/// Rust's suffix after an OS error's text, dropped to match CPython's strerror.
const RUST_OS_ERROR_SUFFIX: &str = " (os error ";

/// A hold.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Hold {
    /// The held suites' names, matched as `--only` matches.
    pub suites: Vec<String>,
    /// Who set it.
    pub user: String,
    /// Where it was set.
    pub where_: String,
    /// Why ("" when none was given).
    pub reason: String,
    /// When, ISO 8601.
    pub since: String,
    /// The regeneration's tag.
    pub regen: Option<String>,
}

impl Hold {
    /// Whether the suite called `name` is held: its name holds a held name, as `--only` matches.
    pub fn holds(&self, name: &str) -> bool {
        self.suites.iter().any(|held| name.contains(held.as_str()))
    }

    /// The hold's summary (`Hold.summary`).
    pub fn summary(&self) -> String {
        let suites = if self.suites.is_empty() {
            NO_SUITES.to_owned()
        } else {
            self.suites.join(SUITE_SEPARATOR)
        };
        let setter = fill(SETTER, &[("user", &self.user), ("where", &self.where_)]);
        let reason = if self.reason.is_empty() {
            NO_REASON
        } else {
            &self.reason
        };
        fill(SUMMARY, &[("suites", &suites), ("setter", &setter), ("reason", reason)])
    }
}

/// The hold file's path: [`HOLD_FILE_ENV`]'s value when set, else [`HOLD_FILE`] (`hold_path`).
pub fn hold_path(lookup: impl Fn(&str) -> Option<OsString>) -> OsString {
    lookup(HOLD_FILE_ENV).unwrap_or_else(|| OsString::from(HOLD_FILE))
}

fn quoted(key: &str) -> String {
    format!("'{key}'")
}

/// A hold from the file's decoded JSON; the message names what is wrong (`parse_hold`).
pub fn parse_hold(data: &Value) -> Result<Hold, String> {
    let Value::Object(map) = data else {
        return Err(NOT_OBJECT.to_owned());
    };
    let bad = |template: &str, key: &str| fill(template, &[("key", &quoted(key))]);
    let suites = match map.get(KEY_SUITES) {
        Some(Value::Array(items)) => items
            .iter()
            .map(|item| match item {
                Value::String(s) if !s.is_empty() => Some(s.clone()),
                _ => None,
            })
            .collect::<Option<Vec<String>>>()
            .ok_or_else(|| bad(BAD_SUITES, KEY_SUITES))?,
        _ => return Err(bad(BAD_SUITES, KEY_SUITES)),
    };
    let mut text = BTreeMap::new();
    for key in TEXT_KEYS {
        match map.get(key) {
            Some(Value::String(s)) => text.insert(key, s.clone()),
            _ => return Err(bad(BAD_TEXT, key)),
        };
    }
    let regen = match map.get(KEY_REGEN) {
        None => return Err(bad(MISSING, KEY_REGEN)),
        Some(Value::Null) => None,
        Some(Value::String(s)) if !s.is_empty() => Some(s.clone()),
        Some(_) => return Err(bad(BAD_REGEN, KEY_REGEN)),
    };
    let mut take = |key: &str| text.remove(key).unwrap_or_default();
    Ok(Hold {
        suites,
        user: take(KEY_USER),
        where_: take(KEY_WHERE),
        reason: take(KEY_REASON),
        since: take(KEY_SINCE),
        regen,
    })
}

/// CPython's `str()` of an OS error on `path`.
fn os_error_text(error: &io::Error, path: &str) -> String {
    let full = error.to_string();
    let strerror = full.split(RUST_OS_ERROR_SUFFIX).next().unwrap_or(&full);
    match error.raw_os_error() {
        Some(errno) => fill(
            OS_ERROR,
            &[("errno", &errno.to_string()), ("strerror", strerror), ("path", path)],
        ),
        None => full,
    }
}

/// The hold at `path`: `None` when the file is missing; `Err` with [`UNREADABLE`]'s line when it can't be read
/// (`read_hold`).
pub fn read_hold(path: &OsString) -> Result<Option<Hold>, String> {
    let shown = path.to_string_lossy();
    let unreadable = |why: &str| fill(UNREADABLE, &[("path", &shown), ("why", why)]);
    let bytes = match std::fs::read(path) {
        Ok(bytes) => bytes,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(unreadable(&os_error_text(&error, &shown))),
    };
    let text = String::from_utf8(bytes).map_err(|e| unreadable(&e.to_string()))?;
    let value: Value = serde_json::from_str(&text).map_err(|e| unreadable(&e.to_string()))?;
    parse_hold(&value).map(Some).map_err(|why| unreadable(&why))
}

/// A held suite and the selected suite that is it or reaches it (`Reach`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Reach {
    /// The held suite.
    pub held: String,
    /// The selected suite that is it or reaches it.
    pub via: String,
}

/// Each held suite among `selected`, or reached from one through `reach` (a suite's name to the names it reaches),
/// with the suite that brings it in (`held_in`).
pub fn held_in(hold: &Hold, selected: &[String], reach: &BTreeMap<String, BTreeSet<String>>) -> Vec<Reach> {
    let mut reaches = Vec::new();
    for name in selected {
        if hold.holds(name) {
            reaches.push(Reach {
                held: name.clone(),
                via: name.clone(),
            });
        }
        if let Some(others) = reach.get(name) {
            reaches.extend(others.iter().filter(|o| hold.holds(o)).map(|o| Reach {
                held: o.clone(),
                via: name.clone(),
            }));
        }
    }
    reaches
}

fn reach_text(reach: &Reach) -> String {
    if reach.held == reach.via {
        fill(REACH_HELD, &[("held", &reach.held)])
    } else {
        fill(REACH_VIA, &[("via", &reach.via), ("held", &reach.held)])
    }
}

/// The one refusal line for a run of `selected` (`only`: an `--only` run), or `None` to run (`hold_refusal`). A hold
/// of no suite refuses nothing; else a full run is refused, and an `--only` run when [`held_in`] finds a held suite.
/// `reach` is called only then; its `Err` is the refusal line itself ([`REACH_FAILED`]'s, as the Python's
/// `suite_reach` raises it).
pub fn hold_refusal(
    hold: &Hold,
    only: bool,
    selected: &[String],
    reach: impl FnOnce(&[String]) -> Result<BTreeMap<String, BTreeSet<String>>, String>,
) -> Option<String> {
    if hold.suites.is_empty() {
        return None;
    }
    let summary = hold.summary();
    if !only {
        return Some(fill(FULL_REFUSED, &[("summary", &summary)]));
    }
    let reach = match reach(selected) {
        Ok(reach) => reach,
        Err(line) => return Some(line),
    };
    let reaches = held_in(hold, selected, &reach);
    if reaches.is_empty() {
        return None;
    }
    let text: Vec<String> = reaches.iter().map(reach_text).collect();
    Some(fill(
        REFUSED,
        &[("reaches", &text.join(SUITE_SEPARATOR)), ("summary", &summary)],
    ))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn hold(suites: &[&str]) -> Hold {
        Hold {
            suites: suites.iter().map(|s| (*s).to_owned()).collect(),
            user: "kyle".into(),
            where_: "/w".into(),
            reason: String::new(),
            since: "t".into(),
            regen: None,
        }
    }

    #[test]
    fn refusals_name_held_and_reached_suites() {
        let h = hold(&["seoul_plan_check"]);
        let selected = vec![
            "a/tests/x.luau".to_owned(),
            "context/tests/seoul_plan_check.py".to_owned(),
        ];
        let reach = BTreeMap::from([(
            "a/tests/x.luau".to_owned(),
            BTreeSet::from(["context/tests/seoul_plan_check.py".to_owned()]),
        )]);
        let line = hold_refusal(&h, true, &selected, |_| Ok(reach)).unwrap();
        assert_eq!(
            line,
            "REFUSED by the hold: a/tests/x.luau reaches held context/tests/seoul_plan_check.py, \
             context/tests/seoul_plan_check.py is held; hold: seoul_plan_check (kyle in /w, no reason given)"
        );
        assert!(
            hold_refusal(&h, false, &selected, |_| Ok(BTreeMap::new()))
                .unwrap()
                .contains("a full run")
        );
        assert_eq!(hold_refusal(&hold(&[]), false, &selected, |_| Err(String::new())), None);
    }

    #[test]
    fn parse_errors_match_python() {
        let v: Value = serde_json::from_str(r#"{"suites": [""], "user": "u"}"#).unwrap();
        assert_eq!(parse_hold(&v).unwrap_err(), "'suites' is not a list of suite names");
        let v: Value =
            serde_json::from_str(r#"{"suites": [], "user": "u", "where": "w", "reason": "", "since": "s"}"#).unwrap();
        assert_eq!(parse_hold(&v).unwrap_err(), "'regen' is missing");
        assert_eq!(parse_hold(&Value::Null).unwrap_err(), "not a JSON object");
    }
}
