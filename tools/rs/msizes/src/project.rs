//! The mapped roots: every node of a Rojo project's tree with a `$path`, by instance names. Pure.
//!
//! The sourcemap doesn't carry them and leaves out services that hold no script, so they come from the project file.
//! Under a root Rojo keeps instances it doesn't know (`$ignoreUnknownInstances`), which is how a stale copy survives.

use serde_json::Value;

use crate::error::Error;

/// The project's tree.
pub const TREE: &str = "tree";
/// A node's folder or file on disk.
pub const PATH_KEY: &str = "$path";
/// Starts every key that is a node's property rather than a child.
pub const PROPERTY_PREFIX: char = '$';
/// Joins instance names into a full name, as Studio's `GetFullName` does.
pub const NAME_SEPARATOR: &str = ".";

/// A project node with a `$path`.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct Root {
    /// Its instance names from the service down (the DataModel not included).
    pub names: Vec<String>,
    /// Its `$path`, relative to the project's folder, as written.
    pub path: String,
}

impl Root {
    /// Its full name, as Studio's `GetFullName` gives it.
    pub fn full_name(&self) -> String {
        self.names.join(NAME_SEPARATOR)
    }

    /// Whether `names` is this root or under it.
    pub fn holds(&self, names: &[String]) -> bool {
        names.starts_with(&self.names)
    }
}

/// Every `$path` node of the project file `text` (named `file` in errors), sorted by names.
pub fn roots(text: &str, file: &str) -> Result<Vec<Root>, Error> {
    let project: Value = serde_json::from_str(text).map_err(|error| Error::json(file, error.to_string()))?;
    let tree = project
        .get(TREE)
        .and_then(Value::as_object)
        .ok_or_else(|| Error::json(file, format!("no {TREE:?} object")))?;
    if tree.contains_key(PATH_KEY) {
        return Err(Error::json(
            file,
            format!("the tree's own {PATH_KEY} (a place project maps services)"),
        ));
    }
    let mut found = Vec::new();
    walk(tree, &mut Vec::new(), &mut found, file)?;
    found.sort_by(|a, b| a.names.cmp(&b.names));
    Ok(found)
}

fn walk(
    node: &serde_json::Map<String, Value>,
    names: &mut Vec<String>,
    found: &mut Vec<Root>,
    file: &str,
) -> Result<(), Error> {
    for (key, child) in node {
        if key.starts_with(PROPERTY_PREFIX) {
            continue;
        }
        let Some(child) = child.as_object() else {
            return Err(Error::json(file, format!("node {key:?} is not an object")));
        };
        names.push(key.clone());
        match child.get(PATH_KEY) {
            None => {}
            Some(Value::String(path)) => found.push(Root {
                names: names.clone(),
                path: path.clone(),
            }),
            Some(other) => {
                let name = names.join(NAME_SEPARATOR);
                return Err(Error::json(
                    file,
                    format!("{name}: {PATH_KEY} {other} is not a plain path"),
                ));
            }
        }
        walk(child, names, found, file)?;
        names.pop();
    }
    Ok(())
}

/// The roots no other root holds, in order: the snippet walks each once.
pub fn topmost(roots: &[Root]) -> Vec<&Root> {
    roots
        .iter()
        .filter(|root| {
            !roots
                .iter()
                .any(|other| other.names.len() < root.names.len() && other.holds(&root.names))
        })
        .collect()
}

/// The root with the most names that holds `names`, if any.
pub fn deepest<'a>(roots: &'a [Root], names: &[String]) -> Option<&'a Root> {
    roots
        .iter()
        .filter(|root| root.holds(names))
        .max_by_key(|root| root.names.len())
}

#[cfg(test)]
mod tests {
    use super::*;

    const PROJECT: &str = r#"{"name": "P", "tree": {"$className": "DataModel",
        "ServerStorage": {"$path": "s/ServerStorage", "Build": {"$path": "s/build"}},
        "Workspace": {"$className": "Workspace", "README": {"$path": "s/readme/README.server.lua"}}}}"#;

    fn names(full: &str) -> Vec<String> {
        full.split(NAME_SEPARATOR).map(str::to_owned).collect()
    }

    #[test]
    fn finds_roots() {
        let found = roots(PROJECT, "p.json").unwrap();
        let full: Vec<String> = found.iter().map(Root::full_name).collect();
        assert_eq!(full, ["ServerStorage", "ServerStorage.Build", "Workspace.README"]);
        let top: Vec<String> = topmost(&found).iter().map(|root| root.full_name()).collect();
        assert_eq!(top, ["ServerStorage", "Workspace.README"]);
        assert_eq!(
            deepest(&found, &names("ServerStorage.Build.Kit")).unwrap().path,
            "s/build"
        );
        assert_eq!(
            deepest(&found, &names("ServerStorage.Other")).unwrap().path,
            "s/ServerStorage"
        );
        assert!(deepest(&found, &names("Workspace.Part")).is_none());
    }

    #[test]
    fn rejects_bad_projects() {
        assert!(roots("[]", "p").is_err());
        assert!(roots(r#"{"tree": {"$path": "x"}}"#, "p").is_err());
        assert!(roots(r#"{"tree": {"A": {"$path": {"optional": "x"}}}}"#, "p").is_err());
    }
}
