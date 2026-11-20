//! What Rojo maps: the `$path` entries of the repository's `default.project.json`, and the changes between two refs
//! that remove or move a mapped file, which crash a running `rojo serve` (docs/ops/rojo.md "Rojo quirks").
//! A folder named `tests` is never mapped: the project file's `globIgnorePaths` leave every `tests` folder out.

use std::fmt;

use serde_json::Value;

use crate::git;
use std::path::Path;

/// The project file's path in the repository.
pub const PROJECT_FILE: &str = "default.project.json";
/// The key that maps a folder or file into the tree.
const PATH_KEY: &str = "$path";
/// The folder name Rojo ignores.
const TESTS_FOLDER: &str = "tests";

/// A removed or moved path: git's status letter (with a rename's score), the path and a rename's new path.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct PathChange {
    /// `D`, or `R` followed by the similarity score.
    pub status: String,
    /// The deleted path, or a rename's old path.
    pub path: String,
    /// A rename's new path.
    pub renamed_to: Option<String>,
}

impl fmt::Display for PathChange {
    fn fmt(&self, out: &mut fmt::Formatter<'_>) -> fmt::Result {
        match &self.renamed_to {
            Some(to) => write!(out, "{} {} -> {to}", self.status, self.path),
            None => write!(out, "{} {}", self.status, self.path),
        }
    }
}

/// Every `$path` value in the project file's text, in file order.
pub fn mapped_paths(project: &str) -> Result<Vec<String>, String> {
    let value: Value = serde_json::from_str(project).map_err(|error| format!("{PROJECT_FILE} is not JSON: {error}"))?;
    let mut found = Vec::new();
    collect(&value, &mut found);
    Ok(found)
}

fn collect(value: &Value, found: &mut Vec<String>) {
    match value {
        Value::Object(map) => {
            for (key, child) in map {
                match child {
                    Value::String(path) if key == PATH_KEY => found.push(path.clone()),
                    _ => collect(child, found),
                }
            }
        }
        Value::Array(items) => items.iter().for_each(|item| collect(item, found)),
        _ => {}
    }
}

/// Whether Rojo serves `path`: it is a mapped path or under one, and no folder in it is `tests`.
pub fn is_mapped(mapped: &[String], path: &str) -> bool {
    let under = |root: &String| {
        path == root
            || path
                .strip_prefix(root.as_str())
                .is_some_and(|rest| rest.starts_with('/'))
    };
    mapped.iter().any(under) && !path.split('/').any(|part| part == TESTS_FOLDER)
}

/// The deletes and renames in `git diff --name-status -z -M` output that start under a mapped path.
pub fn risky(name_status: &str, mapped: &[String]) -> Vec<PathChange> {
    let mut tokens = name_status.split('\0').filter(|token| !token.is_empty());
    let mut found = Vec::new();
    while let Some(status) = tokens.next() {
        let Some(path) = tokens.next() else { break };
        let renamed_to = if status.starts_with('R') || status.starts_with('C') {
            tokens.next().map(str::to_owned)
        } else {
            None
        };
        let moved = status.starts_with('R');
        if (moved || status.starts_with('D')) && is_mapped(mapped, path) {
            found.push(PathChange {
                status: status.to_owned(),
                path: path.to_owned(),
                renamed_to,
            });
        }
    }
    found
}

/// The risky changes between `base` and `head`, with the mapped paths read from the project file at `head`.
pub fn between(top: &Path, base: &str, head: &str) -> Result<Vec<PathChange>, String> {
    let project = git::run(top, &["show", &format!("{head}:{PROJECT_FILE}")])
        .map_err(|reason| format!("cannot read {PROJECT_FILE} at {head}: {reason}"))?;
    let mapped = mapped_paths(&project)?;
    let diff = git::run(top, &["diff", "--name-status", "-z", "-M", base, head])
        .map_err(|reason| format!("cannot diff {base}..{head}: {reason}"))?;
    Ok(risky(&diff, &mapped))
}
