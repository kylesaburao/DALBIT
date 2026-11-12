//! The script instances of a Rojo sourcemap (`rojo sourcemap`'s JSON: `name`, `className`, `filePaths` and
//! `children` per node, the DataModel at the top). Pure.
//!
//! The class is the sourcemap's `className`, never a file name's: Rojo writes canonical file paths, so a symlinked
//! script shows its target's name (`Workspace.README` is `README.server.lua`, a link to `Workspace.README.lua`), and
//! with `emitLegacyScripts: false` a `.client.luau` file is a `Script`.

use serde_json::Value;

use crate::error::Error;

/// A node's instance name.
pub const NAME: &str = "name";
/// A node's class.
pub const CLASS: &str = "className";
/// A node's files, relative to the project's folder.
pub const FILE_PATHS: &str = "filePaths";
/// A node's children.
pub const CHILDREN: &str = "children";
/// The classes the check lists: Studio's `LuaSourceContainer` classes a place can hold.
pub const SCRIPT_CLASSES: [&str; 3] = ["Script", "LocalScript", "ModuleScript"];
/// Characters a TSV row's name can't hold.
const BAD_NAME_CHARS: [char; 3] = ['\t', '\n', '\r'];

/// One script instance the sourcemap lists.
#[derive(Clone, Debug, PartialEq, Eq)]
pub struct ScriptNode {
    /// Its instance names from the service down (the DataModel not included).
    pub names: Vec<String>,
    /// Its class.
    pub class: String,
    /// Its files as the sourcemap gives them (canonical: symlinks resolved).
    pub file_paths: Vec<String>,
}

/// Every script instance in the sourcemap `text` (named `file` in errors), in the sourcemap's order.
pub fn scripts(text: &str, file: &str) -> Result<Vec<ScriptNode>, Error> {
    let root: Value = serde_json::from_str(text).map_err(|error| Error::json(file, error.to_string()))?;
    let mut found = Vec::new();
    for child in children(&root, file)? {
        walk(child, &mut Vec::new(), &mut found, file)?;
    }
    Ok(found)
}

fn children<'a>(node: &'a Value, file: &str) -> Result<&'a [Value], Error> {
    match node.get(CHILDREN) {
        None => Ok(&[]),
        Some(Value::Array(list)) => Ok(list),
        Some(_) => Err(Error::json(file, format!("{CHILDREN} is not a list"))),
    }
}

fn text_field<'a>(node: &'a Value, key: &str, file: &str) -> Result<&'a str, Error> {
    node.get(key)
        .and_then(Value::as_str)
        .ok_or_else(|| Error::json(file, format!("a node without a {key} string")))
}

fn walk(node: &Value, names: &mut Vec<String>, found: &mut Vec<ScriptNode>, file: &str) -> Result<(), Error> {
    let name = text_field(node, NAME, file)?;
    if name.contains(BAD_NAME_CHARS) {
        return Err(Error::BadName(name.to_owned()));
    }
    let class = text_field(node, CLASS, file)?;
    names.push(name.to_owned());
    if SCRIPT_CLASSES.contains(&class) {
        let file_paths = match node.get(FILE_PATHS) {
            None => Vec::new(),
            Some(Value::Array(list)) => list
                .iter()
                .map(|path| path.as_str().map(str::to_owned))
                .collect::<Option<Vec<String>>>()
                .ok_or_else(|| Error::json(file, format!("{FILE_PATHS} holds a non-string")))?,
            Some(_) => return Err(Error::json(file, format!("{FILE_PATHS} is not a list"))),
        };
        found.push(ScriptNode {
            names: names.clone(),
            class: class.to_owned(),
            file_paths,
        });
    }
    for child in children(node, file)? {
        walk(child, names, found, file)?;
    }
    names.pop();
    Ok(())
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn lists_scripts_under_the_data_model() {
        let text = r#"{"name": "DALBIT", "className": "DataModel", "filePaths": ["default.project.json"],
            "children": [{"name": "ServerStorage", "className": "ServerStorage", "children": [
                {"name": "Build", "className": "ModuleScript", "filePaths": ["b/init.luau", "b/init.meta.json"],
                 "children": [{"name": "Props", "className": "ModuleScript", "filePaths": ["b/Props.luau"]}]},
                {"name": "F", "className": "Folder", "children": []}]}]}"#;
        let found = scripts(text, "sm.json").unwrap();
        assert_eq!(found.len(), 2);
        assert_eq!(found[0].names, ["ServerStorage", "Build"]);
        assert_eq!(found[0].file_paths, ["b/init.luau", "b/init.meta.json"]);
        assert_eq!(found[1].names, ["ServerStorage", "Build", "Props"]);
        assert_eq!(found[1].class, "ModuleScript");
    }

    #[test]
    fn rejects_bad_nodes() {
        assert!(scripts("{", "sm").is_err());
        let tabbed =
            r#"{"name": "D", "className": "DataModel", "children": [{"name": "a\tb", "className": "Folder"}]}"#;
        assert!(matches!(scripts(tabbed, "sm"), Err(Error::BadName(_))));
        let nameless = r#"{"name": "D", "className": "DataModel", "children": [{"className": "Folder"}]}"#;
        assert!(scripts(nameless, "sm").is_err());
    }
}
