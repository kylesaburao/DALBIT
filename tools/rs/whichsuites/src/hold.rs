//! The hold: the machine-wide file that holds suites while a delivery's regeneration runs alone (studio/gates/hold.py's
//! docstring is the file's spec), read as hold.py reads it; and which_suites under it: which picks it leaves out, the
//! landing blockers and the verdict, whose one home this is; and run_suites' one refusal line for a run
//! ([`hold_refusal`], used by the suites crate). Pure but for [`hold_path`]: the file's bytes are passed in.

use std::collections::{BTreeMap, BTreeSet};
use std::io;

use crate::py::errors::os_error_str;
use crate::py::json::{self, Value};

/// The hold file (`HOLD_FILE`, studio/gates/hold.py:43).
pub const HOLD_FILE: &str = "/private/tmp/moonlight-hold.json";
/// The environment variable that overrides it (`HOLD_FILE_ENV`, studio/gates/hold.py:44).
pub const HOLD_FILE_ENV: &str = "MOONLIGHT_HOLD_FILE";
/// `KEY_SUITES` (studio/gates/hold.py:46).
pub const KEY_SUITES: &str = "suites";
/// `KEY_USER` (studio/gates/hold.py:47).
pub const KEY_USER: &str = "user";
/// `KEY_WHERE` (studio/gates/hold.py:48).
pub const KEY_WHERE: &str = "where";
/// `KEY_REASON` (studio/gates/hold.py:49).
pub const KEY_REASON: &str = "reason";
/// `KEY_SINCE` (studio/gates/hold.py:50).
pub const KEY_SINCE: &str = "since";
/// `KEY_REGEN` (studio/gates/hold.py:51).
pub const KEY_REGEN: &str = "regen";
/// `TEXT_KEYS` (studio/gates/hold.py:52).
const TEXT_KEYS: [&str; 4] = [KEY_USER, KEY_WHERE, KEY_REASON, KEY_SINCE];
/// run_suites exits with this when the hold refuses it (`HOLD_EXIT`, studio/gates/hold.py:55).
pub const HOLD_EXIT: i32 = 3;
/// The exit code when the hold file can't be read (`UNREADABLE_EXIT`, studio/gates/hold.py:56).
pub const UNREADABLE_EXIT: i32 = 2;
/// `SUITE_SEPARATOR` (studio/gates/hold.py:57).
const SUITE_SEPARATOR: &str = ", ";
/// `NO_SUITES` (studio/gates/hold.py:58).
const NO_SUITES: &str = "no suites";
/// `NO_REASON` (studio/gates/hold.py:59).
const NO_REASON: &str = "no reason given";
/// `NO_REGEN` (studio/gates/hold.py:60).
const NO_REGEN: &str = "none";
/// The line of a refused `--only` run, before its reaches (`REFUSED`, studio/gates/hold.py:65).
const REFUSED: &str = "REFUSED by the hold: ";
/// The line of a refused full run, before the summary (`FULL_REFUSED`, studio/gates/hold.py:68).
const FULL_REFUSED: &str = "REFUSED by the hold: a full run runs every held suite; hold: ";
/// Between a refusal's reaches and the summary (`REFUSED`, studio/gates/hold.py:65).
const REFUSED_HOLD: &str = "; hold: ";
/// `VERDICT_LANDS`.
pub const VERDICT_LANDS: &str =
    "hold verdict: lands beside the hold on the listed suites but the held ones, plus the gate";
/// `VERDICT_WAITS`'s text before its reason.
pub const VERDICT_WAITS: &str = "hold verdict: lands after the clear: ";
/// `WAITS_FULL`.
pub const WAITS_FULL: &str = "it needs the full suite, which the hold refuses";
/// `LEFT_OUT`'s text before the pick.
pub const LEFT_OUT: &str = "hold: left out ";

/// A hold (`Hold`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Hold {
    /// The held suites' names, matched as `--only` matches.
    pub suites: Vec<String>,
    /// Who set it.
    pub user: String,
    /// Where it was set.
    pub place: String,
    /// Why.
    pub reason: String,
    /// When.
    pub since: String,
    /// The regeneration's tag.
    pub regen: Option<String>,
}

impl Hold {
    /// Whether the suite called `name` is held: its name holds a held name (`holds`).
    pub fn holds(&self, name: &str) -> bool {
        self.suites.iter().any(|held| name.contains(held.as_str()))
    }

    /// `summary`.
    pub fn summary(&self) -> String {
        let suites = if self.suites.is_empty() {
            NO_SUITES.to_owned()
        } else {
            self.suites.join(SUITE_SEPARATOR)
        };
        let reason = if self.reason.is_empty() {
            NO_REASON
        } else {
            &self.reason
        };
        format!("{suites} ({} in {}, {reason})", self.user, self.place)
    }

    /// `line` (`HOLD_LINE`).
    pub fn line(&self) -> String {
        let regen = self.regen.as_deref().unwrap_or(NO_REGEN);
        format!(
            "hold: {}; since {}; regeneration tag {regen}",
            self.summary(),
            self.since
        )
    }
}

/// The hold file's path: the override, else HOLD_FILE (`hold_path`).
pub fn hold_path(override_path: Option<String>) -> String {
    override_path.unwrap_or_else(|| HOLD_FILE.to_owned())
}

/// A Hold from the file's decoded JSON, or the ValueError's message (`parse_hold`).
pub fn parse_hold(data: &Value) -> Result<Hold, String> {
    if !matches!(data, Value::Object(_)) {
        return Err("not a JSON object".to_owned());
    }
    let suites = match data.get(KEY_SUITES) {
        Some(Value::Array(items)) => items
            .iter()
            .map(|item| item.as_str().filter(|s| !s.is_empty()).map(str::to_owned))
            .collect::<Option<Vec<String>>>(),
        _ => None,
    };
    let Some(suites) = suites else {
        return Err(format!("'{KEY_SUITES}' is not a list of suite names"));
    };
    let mut texts = Vec::with_capacity(TEXT_KEYS.len());
    for key in TEXT_KEYS {
        match data.get(key).and_then(Value::as_str) {
            Some(text) => texts.push(text.to_owned()),
            None => return Err(format!("'{key}' is missing or not text")),
        }
    }
    let regen = match data.get(KEY_REGEN) {
        None => return Err(format!("'{KEY_REGEN}' is missing")),
        Some(Value::Null) => None,
        Some(Value::Str(tag)) if !tag.is_empty() => Some(tag.clone()),
        Some(_) => return Err(format!("'{KEY_REGEN}' is neither null nor a tag")),
    };
    let mut texts = texts.into_iter();
    let mut next = || texts.next().unwrap_or_default();
    Ok(Hold {
        suites,
        user: next(),
        place: next(),
        reason: next(),
        since: next(),
        regen,
    })
}

/// Why a hold couldn't be read.
#[derive(Debug, Clone, PartialEq, Eq)]
pub enum HoldError {
    /// `HoldError`: the line which_suites prints (`UNREADABLE`) before exiting UNREADABLE_EXIT.
    Unreadable(String),
    /// The file isn't UTF-8: a `which_suites: error:` line (exit 1).
    NotUtf8,
}

/// The hold at `path` from its read (`read_hold`): None when the file is missing.
pub fn read_hold(path: &str, read: io::Result<Vec<u8>>) -> Result<Option<Hold>, HoldError> {
    let unreadable = |why: String| {
        HoldError::Unreadable(format!(
            "REFUSED by the hold: the hold file {path} can't be read: {why}"
        ))
    };
    let bytes = match read {
        Ok(bytes) => bytes,
        Err(error) if error.kind() == io::ErrorKind::NotFound => return Ok(None),
        Err(error) => return Err(unreadable(os_error_str(&error, path))),
    };
    let text = String::from_utf8(bytes).map_err(|_| HoldError::NotUtf8)?;
    let text = crate::py::text::universal_newlines(&text);
    let value = json::loads(&text).map_err(|error| unreadable(error.to_string()))?;
    parse_hold(&value).map(Some).map_err(unreadable)
}

/// A held suite and the selected suite that is it or reaches it (`Reach`).
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Reach {
    /// The held suite.
    pub held: String,
    /// The selected suite that brings it in.
    pub via: String,
}

/// Each held suite among `suites`, or reached from one through `closure` (`held_in`).
pub fn held_in(hold: &Hold, suites: &[String], closure: &BTreeMap<String, BTreeSet<String>>) -> Vec<Reach> {
    let mut reaches = Vec::new();
    for name in suites {
        if hold.holds(name) {
            reaches.push(Reach {
                held: name.clone(),
                via: name.clone(),
            });
        }
        for other in closure.get(name).into_iter().flatten() {
            if hold.holds(other) {
                reaches.push(Reach {
                    held: other.clone(),
                    via: name.clone(),
                });
            }
        }
    }
    reaches
}

/// `reach_text`.
fn reach_text(reach: &Reach) -> String {
    if reach.held == reach.via {
        format!("{} is held", reach.held)
    } else {
        format!("{} reaches held {}", reach.via, reach.held)
    }
}

/// The suites (of `names`) an `--only` run of `picks` runs: every name holding a pick (`selected_by`).
pub fn selected_by(picks: &[String], names: &[String]) -> BTreeSet<String> {
    names
        .iter()
        .filter(|name| picks.iter().any(|pick| name.contains(pick.as_str())))
        .cloned()
        .collect()
}

/// Each pick whose `--only` would run a held suite, or one reaching it, with its LEFT_OUT line, in pick order
/// (`left_out`).
pub fn left_out(
    hold: &Hold,
    picks: &[String],
    names: &[String],
    reach: &BTreeMap<String, BTreeSet<String>>,
) -> Vec<(String, String)> {
    let mut out: Vec<(String, String)> = Vec::new();
    for pick in picks {
        let selected: Vec<String> = selected_by(std::slice::from_ref(pick), names).into_iter().collect();
        let reaches = held_in(hold, &selected, reach);
        if !reaches.is_empty() && !out.iter().any(|(p, _)| p == pick) {
            let why: Vec<String> = reaches.iter().map(reach_text).collect();
            out.push((pick.clone(), format!("{LEFT_OUT}{pick}: {}", why.join(SUITE_SEPARATOR))));
        }
    }
    out
}

/// The changed paths that keep a branch from landing during a hold, sorted (`landing_blockers`).
pub fn landing_blockers(changed: &BTreeSet<String>, files: &BTreeSet<String>, prefixes: &[String]) -> Vec<String> {
    changed
        .iter()
        .filter(|p| files.contains(*p) || prefixes.iter().any(|x| p.starts_with(x.as_str())))
        .cloned()
        .collect()
}

/// run_suites' one refusal line for a run of `selected` (`only`: an `--only` run), or `None` to run (`hold_refusal`).
/// A hold of no suite refuses nothing; else a full run is refused, and an `--only` run when [`held_in`] finds a held
/// suite. `reach` is called only then; its `Err` is the refusal line itself (run_suites' `REACH_FAILED`).
pub fn hold_refusal(
    hold: &Hold,
    only: bool,
    selected: &[String],
    reach: impl FnOnce(&[String]) -> Result<BTreeMap<String, BTreeSet<String>>, String>,
) -> Option<String> {
    if hold.suites.is_empty() {
        return None;
    }
    if !only {
        return Some(format!("{FULL_REFUSED}{}", hold.summary()));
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
    Some(format!(
        "{REFUSED}{}{REFUSED_HOLD}{}",
        text.join(SUITE_SEPARATOR),
        hold.summary()
    ))
}

/// The landing verdict (`verdict`).
pub fn verdict(hold: &Hold, needs_full: bool, blockers: &[String]) -> String {
    if let Some(first) = blockers.first() {
        let more = if blockers.len() > 1 {
            format!(" and {} more", blockers.len() - 1)
        } else {
            String::new()
        };
        return format!("{VERDICT_WAITS}it touches {first}{more}");
    }
    if needs_full && !hold.suites.is_empty() {
        return format!("{VERDICT_WAITS}{WAITS_FULL}");
    }
    VERDICT_LANDS.to_owned()
}

#[cfg(test)]
mod tests {
    use super::*;

    fn held(suites: &[&str]) -> Hold {
        Hold {
            suites: suites.iter().map(|s| (*s).to_owned()).collect(),
            user: "kyle".into(),
            place: "/w".into(),
            reason: String::new(),
            since: "t".into(),
            regen: None,
        }
    }

    #[test]
    fn refusals_name_held_and_reached_suites() {
        let h = held(&["seoul_plan_check"]);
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
        let full = hold_refusal(&h, false, &selected, |_| Ok(BTreeMap::new())).unwrap();
        assert!(full.contains("a full run"), "{full}");
        assert_eq!(hold_refusal(&held(&[]), false, &selected, |_| Err(String::new())), None);
        assert_eq!(
            hold_refusal(&h, true, &selected, |_| Err("why".to_owned())),
            Some("why".to_owned())
        );
    }

    fn read(text: &str) -> Result<Option<Hold>, HoldError> {
        read_hold("/h", Ok(text.as_bytes().to_vec()))
    }

    fn unreadable(why: &str) -> Result<Option<Hold>, HoldError> {
        Err(HoldError::Unreadable(format!(
            "REFUSED by the hold: the hold file /h can't be read: {why}"
        )))
    }

    #[test]
    fn reads_like_hold_py() {
        let good = r#"{"suites": ["a"], "user": "u", "where": "/w", "reason": "", "since": "now", "regen": null}"#;
        let hold = read(good).unwrap().unwrap();
        assert_eq!(
            hold.line(),
            "hold: a (u in /w, no reason given); since now; regeneration tag none"
        );
        assert_eq!(read_hold("/h", Err(io::Error::from(io::ErrorKind::NotFound))), Ok(None));
        assert_eq!(read("[]"), unreadable("not a JSON object"));
        assert_eq!(
            read("{\"suites\": [\"\"]}"),
            unreadable("'suites' is not a list of suite names")
        );
        assert_eq!(read("{\"suites\": []}"), unreadable("'user' is missing or not text"));
        assert_eq!(
            read("{"),
            unreadable("Expecting property name enclosed in double quotes: line 1 column 2 (char 1)")
        );
        let no_regen = r#"{"suites": [], "user": "u", "where": "/w", "reason": "", "since": "now"}"#;
        assert_eq!(read(no_regen), unreadable("'regen' is missing"));
        assert_eq!(
            read_hold("/h", Err(io::Error::from_raw_os_error(21))),
            unreadable("[Errno 21] Is a directory: '/h'")
        );
    }

    fn strings(items: &[&str]) -> Vec<String> {
        items.iter().map(|s| (*s).to_owned()).collect()
    }

    #[test]
    fn landing_blockers_block_named_files_and_folders_only() {
        let changed = strings(&["blocked/X.luau", "free/Y.luau", "show/data.luau", "data/in.csv"]);
        let blocked = landing_blockers(
            &changed.into_iter().collect(),
            &strings(&["data/in.csv"]).into_iter().collect(),
            &strings(&["blocked/", "show/"]),
        );
        assert_eq!(blocked, strings(&["blocked/X.luau", "data/in.csv", "show/data.luau"]));
    }

    #[test]
    fn left_out_names_picks_reaching_a_held_suite_and_keeps_the_rest() {
        let hold = Hold {
            suites: strings(&["a/tests/held.py"]),
            user: String::new(),
            place: String::new(),
            reason: String::new(),
            since: String::new(),
            regen: None,
        };
        let names = strings(&["a/tests/held.py", "b/tests/reaches.py", "c/tests/free.py"]);
        let reach = BTreeMap::from([
            (
                "b/tests/reaches.py".to_owned(),
                BTreeSet::from(["a/tests/held.py".to_owned()]),
            ),
            ("c/tests/free.py".to_owned(), BTreeSet::new()),
        ]);
        let out = left_out(&hold, &strings(&["reaches", "c/tests/free.py"]), &names, &reach);
        assert_eq!(
            out,
            [(
                "reaches".to_owned(),
                format!("{LEFT_OUT}reaches: b/tests/reaches.py reaches held a/tests/held.py")
            )]
        );
    }

    #[test]
    fn verdicts() {
        let hold = Hold {
            suites: vec!["x".to_owned()],
            user: String::new(),
            place: String::new(),
            reason: String::new(),
            since: String::new(),
            regen: None,
        };
        assert_eq!(verdict(&hold, false, &[]), VERDICT_LANDS);
        assert_eq!(verdict(&hold, true, &[]), format!("{VERDICT_WAITS}{WAITS_FULL}"));
        let two = ["a".to_owned(), "b".to_owned()];
        assert_eq!(
            verdict(&hold, true, &two),
            format!("{VERDICT_WAITS}it touches a and 1 more")
        );
    }
}
