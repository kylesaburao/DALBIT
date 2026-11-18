//! The owners of a range of main's commits, from the mcheck journals (pure over the journals' text): each landing's
//! `done` event (task `land:<sha>`, its `sha` the pushed commit) names its writer, and the landing's `start` event
//! names the branch.

use std::collections::BTreeMap;

use serde_json::Value;

use crate::LAND_TASK;

/// One landing.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct Landing {
    /// The pushed sha.
    pub sha: String,
    /// The writer that landed it: the owner.
    pub owner: String,
    /// The branch it landed, when the start event names it.
    pub branch: Option<String>,
}

fn text<'a>(event: &'a Value, key: &str) -> Option<&'a str> {
    event.get(key).and_then(Value::as_str)
}

/// Every landing in the journals' `lines` (lines that aren't JSON events are skipped).
pub fn landings<'a>(lines: impl IntoIterator<Item = &'a str>) -> Vec<Landing> {
    let mut branches: BTreeMap<String, String> = BTreeMap::new();
    let mut done: Vec<(String, String, String)> = Vec::new();
    for line in lines {
        let Ok(event) = serde_json::from_str::<Value>(line) else {
            continue;
        };
        let Some(task) = text(&event, "task").filter(|t| t.starts_with(LAND_TASK)) else {
            continue;
        };
        match text(&event, "kind") {
            Some("start") => {
                if let Some(branch) = text(&event, "branch") {
                    branches.insert(task.to_owned(), branch.to_owned());
                }
            }
            Some("done") => {
                if let (Some(sha), Some(writer)) = (text(&event, "sha"), text(&event, "writer")) {
                    done.push((task.to_owned(), sha.to_owned(), writer.to_owned()));
                }
            }
            _ => {}
        }
    }
    done.into_iter()
        .map(|(task, sha, owner)| Landing {
            branch: branches.get(&task).cloned(),
            sha,
            owner,
        })
        .collect()
}

/// The landings whose sha is one of `range` (full shas, or prefixes of them as a landing may record).
pub fn in_range(all: &[Landing], range: &[String]) -> Vec<Landing> {
    all.iter()
        .filter(|l| !l.sha.is_empty() && range.iter().any(|sha| sha.starts_with(&l.sha)))
        .cloned()
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn finds_landings_and_their_branches() {
        let lines = [
            r#"{"writer":"b4","task":"land:abc123","kind":"start","owner":"b4","branch":"b4-x"}"#,
            r#"{"writer":"b4","task":"land:abc123","kind":"done","result":"pass","sha":"abc123"}"#,
            r#"{"writer":"b2","task":"b2:other","kind":"done","result":"pass","sha":"def456"}"#,
            "not json",
        ];
        let all = landings(lines);
        assert_eq!(
            all,
            vec![Landing {
                sha: "abc123".into(),
                owner: "b4".into(),
                branch: Some("b4-x".into())
            }]
        );
        assert_eq!(in_range(&all, &["abc123ffff".into()]).len(), 1);
        assert!(in_range(&all, &["def456".into()]).is_empty());
    }
}
