//! [`Tree`]: Rojo's sourcemap as the analyze key reads it, and [`Tree::view`], the part of it one target's analysis
//! can read (the crate docs, "The analyze key", argue why the rest can't move a count).
//!
//! The view keeps, in the sourcemap's order: the root and its children (each service's class gets its children's
//! types whatever its name); every instance whose name the target's closure, the definitions file or Luau's
//! metamethod prefix names; every instance that lists a file of the closure; and every ancestor of a kept instance.
//! Each kept instance enters the fingerprint with its depth and every field but its children, so a kept instance's
//! name, class, files, place and order among the kept are all in it. Where that argument isn't known to hold, the
//! view is the whole sourcemap: for a luau-lsp other than [`LUAU_LSP_READ`] and a sourcemap luau-lsp wouldn't load.
//!
//! The argument also needs every instance path to name one instance by names the view can see. luau-lsp joins the
//! names with `/` into a plain string (`game/A/B`), maps each string to the last instance in the sourcemap's order
//! that joins to it, and reads that instance's file under the string's module name. So two siblings with one name
//! (`X.luau` beside `X.server.luau`, `Mod.luau` beside `Mod/`), or a name holding a `/` (`Pkg/Bolt` beside the folder
//! `Pkg`), let a file no closure holds stand in for one it does. [`Tree::duplicated`] names the first joined path two
//! instances share, or the first name holding a `/` (whose path the view can't see by its parts); the caller then
//! keys nothing.

use std::collections::{BTreeMap, BTreeSet};
use std::path::{Path, PathBuf};

use cache::{Fingerprint, FingerprintBuilder};

use super::sourcemap::{CHILDREN, FILE_PATHS, NAME, resolve};
use crate::analyze::normalize;
use crate::py::json::{Value, dumps};

/// The luau-lsp version whose source the view's argument was read from (its sourcemap types, its require resolver
/// and its Luau's old solver); any other version keys on the whole sourcemap.
pub const LUAU_LSP_READ: &str = "1.70.1";
/// The domain of a view's fingerprint.
const VIEW: &str = "gate.analyze.view.v1";
/// The domain of the whole sourcemap's fingerprint.
const WHOLE: &str = "gate.analyze.sourcemap.v1";
/// Luau's metamethod names start with this; the checker can look such a name up without the code naming it.
const METAMETHOD_PREFIX: &str = "__";
/// The class key, which luau-lsp requires of every instance.
const CLASS_NAME: &str = "className";
/// The key luau-lsp reads as a boolean when present.
const PLUGIN_MANAGED: &str = "pluginManaged";
/// The deepest instances kept for every target: the root (depth 0) and the services (depth 1).
const SERVICE_DEPTH: u64 = 1;
/// The class whose root luau-lsp names `game` in an instance path; any other root is `ProjectRoot`.
const DATA_MODEL: &str = "DataModel";
const GAME_PATH: &str = "game";
const PROJECT_ROOT_PATH: &str = "ProjectRoot";
/// Joins an instance path's names.
const PATH_SEPARATOR: &str = "/";

/// One instance.
#[derive(Debug)]
struct Instance {
    parent: Option<usize>,
    depth: u64,
    /// Every field but the children, as `(key, JSON text)` in the sourcemap's order.
    fields: Vec<(String, String)>,
}

/// The sourcemap, indexed for views.
#[derive(Debug)]
pub struct Tree {
    /// In pre-order (the sourcemap's order).
    instances: Vec<Instance>,
    by_name: BTreeMap<String, Vec<usize>>,
    /// Each file path an instance lists (as joined and as resolved through links), to the instances listing it.
    by_path: BTreeMap<PathBuf, Vec<usize>>,
    /// The instances every view keeps.
    always: Vec<usize>,
    /// The whole sourcemap's fingerprint: every view, when `narrow` is false.
    whole: Fingerprint,
    narrow: bool,
    /// Every joined instance path seen so far.
    paths: BTreeSet<String>,
    /// The first joined instance path two instances share (or that holds a name with a `/`), in the sourcemap's order.
    duplicated: Option<String>,
}

/// Whether a node is one luau-lsp loads: an object with a string name and class, string file paths, object
/// children and a boolean `pluginManaged`, where present.
fn loadable(node: &Value) -> bool {
    let is_str = |v: Option<&Value>| matches!(v, Some(Value::Str(_)));
    let files_ok = match node.get(FILE_PATHS) {
        None => true,
        Some(Value::Array(items)) => items.iter().all(|i| matches!(i, Value::Str(_))),
        Some(_) => false,
    };
    let children_ok = match node.get(CHILDREN) {
        None => true,
        Some(Value::Array(items)) => items.iter().all(|i| matches!(i, Value::Object(_))),
        Some(_) => false,
    };
    let plugin_ok = matches!(node.get(PLUGIN_MANAGED), None | Some(Value::Bool(_)));
    matches!(node, Value::Object(_))
        && is_str(node.get(NAME))
        && is_str(node.get(CLASS_NAME))
        && files_ok
        && children_ok
        && plugin_ok
}

impl Tree {
    /// The tree of the sourcemap `bytes` (decoded as `root`), file paths relative to `repo`. `luau_lsp` is the
    /// version line of the luau-lsp that analyzes; `defs_names` is every name in the definitions file.
    pub fn new(repo: &Path, root: &Value, bytes: &[u8], luau_lsp: &str, defs_names: &BTreeSet<String>) -> Self {
        let mut tree = Self {
            instances: Vec::new(),
            by_name: BTreeMap::new(),
            by_path: BTreeMap::new(),
            always: Vec::new(),
            whole: FingerprintBuilder::new(WHOLE).bytes(bytes).finish(),
            narrow: luau_lsp == LUAU_LSP_READ,
            paths: BTreeSet::new(),
            duplicated: None,
        };
        let root_path = if root.get(CLASS_NAME).and_then(Value::as_str) == Some(DATA_MODEL) {
            GAME_PATH
        } else {
            PROJECT_ROOT_PATH
        };
        if !tree.walk(repo, root, None, 0, root_path) {
            tree.narrow = false;
        }
        tree.always = tree
            .by_name
            .iter()
            .filter(|(name, _)| name.starts_with(METAMETHOD_PREFIX) || defs_names.contains(*name))
            .flat_map(|(_, ids)| ids.iter().copied())
            .chain(
                tree.instances
                    .iter()
                    .enumerate()
                    .filter(|(_, i)| i.depth <= SERVICE_DEPTH)
                    .map(|(id, _)| id),
            )
            .collect();
        tree
    }

    /// Adds `node` (at instance path `path`) and its subtree; false when a node isn't one luau-lsp loads.
    fn walk(&mut self, repo: &Path, node: &Value, parent: Option<usize>, depth: u64, path: &str) -> bool {
        if !loadable(node) {
            return false;
        }
        let id = self.instances.len();
        let Value::Object(pairs) = node else { return false };
        let fields = pairs
            .iter()
            .filter(|(k, _)| k != CHILDREN)
            .map(|(k, v)| (k.clone(), dumps(v)))
            .collect();
        self.instances.push(Instance { parent, depth, fields });
        if let Some(name) = node.get(NAME).and_then(Value::as_str) {
            self.by_name.entry(name.to_owned()).or_default().push(id);
        }
        if let Some(Value::Array(files)) = node.get(FILE_PATHS) {
            for file in files.iter().filter_map(Value::as_str) {
                let paths = [normalize(&repo.join(file)), resolve(repo, file)];
                for path in BTreeSet::from(paths) {
                    self.by_path.entry(path).or_default().push(id);
                }
            }
        }
        let Some(Value::Array(children)) = node.get(CHILDREN) else {
            return true;
        };
        children.iter().all(|child| {
            let name = child.get(NAME).and_then(Value::as_str).unwrap_or_default();
            let child_path = format!("{path}{PATH_SEPARATOR}{name}");
            let shared = !self.paths.insert(child_path.clone()) || name.contains(PATH_SEPARATOR);
            if shared && self.duplicated.is_none() {
                self.duplicated = Some(child_path.clone());
            }
            self.walk(repo, child, Some(id), depth + 1, &child_path)
        })
    }

    /// The first joined instance path two instances share, or the first holding a name with a `/`, when there is one:
    /// no key can stand for any target then.
    pub fn duplicated(&self) -> Option<&str> {
        self.duplicated.as_deref()
    }

    /// The instances any of `names` names.
    pub fn named<'a>(&self, names: impl IntoIterator<Item = &'a String>) -> Vec<usize> {
        names
            .into_iter()
            .filter_map(|n| self.by_name.get(n))
            .flatten()
            .copied()
            .collect()
    }

    /// The instances that list `path`.
    pub fn listing(&self, path: &Path) -> &[usize] {
        self.by_path.get(path).map_or(&[], Vec::as_slice)
    }

    /// The fingerprint of the view kept from `seeds` (with the instances every view keeps), or of the whole
    /// sourcemap when the tree is never narrowed.
    pub fn view(&self, seeds: impl IntoIterator<Item = usize>) -> Fingerprint {
        if !self.narrow {
            return self.whole;
        }
        let mut kept = vec![false; self.instances.len()];
        for seed in seeds.into_iter().chain(self.always.iter().copied()) {
            let mut at = Some(seed);
            while let Some(id) = at.filter(|&id| !kept[id]) {
                kept[id] = true;
                at = self.instances[id].parent;
            }
        }
        let mut builder = FingerprintBuilder::new(VIEW);
        for (instance, _) in self.instances.iter().zip(kept).filter(|(_, k)| *k) {
            builder = builder.u64(instance.depth).u64(instance.fields.len() as u64);
            for (key, value) in &instance.fields {
                builder = builder.str(key).str(value);
            }
        }
        builder.finish()
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::py::json::loads;

    const REPO: &str = "/repo";

    /// A sourcemap: ReplicatedStorage.Lib holds `kids` (each a module of `src/<name>.luau`).
    fn sourcemap(kids: &[&str]) -> String {
        let kids: Vec<String> = kids
            .iter()
            .map(|k| format!(r#"{{"name":"{k}","className":"ModuleScript","filePaths":["src/{k}.luau"]}}"#))
            .collect();
        format!(
            r#"{{"name":"X","className":"DataModel","filePaths":["default.project.json"],"children":[{{"name":"ReplicatedStorage","className":"ReplicatedStorage","children":[{{"name":"Lib","className":"Folder","children":[{}]}}]}}]}}"#,
            kids.join(",")
        )
    }

    fn tree_of(text: &str, version: &str) -> Tree {
        let root = loads(text).unwrap();
        Tree::new(Path::new(REPO), &root, text.as_bytes(), version, &BTreeSet::new())
    }

    /// The view of a target `src/A.luau` that names `names`.
    fn view_of(text: &str, names: &[&str]) -> Fingerprint {
        let tree = tree_of(text, LUAU_LSP_READ);
        let names: Vec<String> = names.iter().map(|n| (*n).to_owned()).collect();
        let mut seeds = tree.named(&names);
        seeds.extend_from_slice(tree.listing(Path::new("/repo/src/A.luau")));
        tree.view(seeds)
    }

    #[test]
    fn an_unrelated_instance_keeps_the_view() {
        let before = view_of(&sourcemap(&["A", "B"]), &["B"]);
        assert_eq!(before, view_of(&sourcemap(&["A", "B", "Unrelated"]), &["B"]));
        assert_eq!(before, view_of(&sourcemap(&["Other", "A", "B"]), &["B"]));
    }

    #[test]
    fn an_instance_on_the_reach_moves_the_view() {
        let before = view_of(&sourcemap(&["A", "B"]), &["B", "C"]);
        assert_ne!(
            before,
            view_of(&sourcemap(&["A", "B", "C"]), &["B", "C"]),
            "a named child added"
        );
        assert_ne!(
            before,
            view_of(&sourcemap(&["A"]), &["B", "C"]),
            "a named child removed"
        );
        assert_ne!(
            before,
            view_of(&sourcemap(&["B", "A"]), &["B", "C"]),
            "kept siblings reordered"
        );
        let moved = sourcemap(&["A", "B"]).replace(
            r#""name":"Lib","className":"Folder""#,
            r#""name":"Lib","className":"Model""#,
        );
        assert_ne!(before, view_of(&moved, &["B", "C"]), "an ancestor's class changed");
        let nested = sourcemap(&["A"]).replace(
            r#"src/A.luau"]}"#,
            r#"src/A.luau"],"children":[{"name":"B","className":"ModuleScript","filePaths":["src/B.luau"]}]}"#,
        );
        assert_ne!(before, view_of(&nested, &["B", "C"]), "a named instance reparented");
    }

    #[test]
    fn the_whole_sourcemap_where_the_argument_does_not_hold() {
        let text = sourcemap(&["A", "B"]);
        let wider = sourcemap(&["A", "B", "Unrelated"]);
        let other = |t: &str| tree_of(t, "1.71.0").view(Vec::new());
        assert_ne!(other(&text), other(&wider), "another luau-lsp keys on every byte");
        let bad = text.replace(r#""className":"Folder""#, r#""className":1"#);
        assert!(!tree_of(&bad, LUAU_LSP_READ).narrow, "a node luau-lsp can't load");
    }

    #[test]
    fn services_and_defined_names_are_always_kept() {
        let text = sourcemap(&["A", "Sound"]);
        let root = loads(&text).unwrap();
        let defs = BTreeSet::from(["Sound".to_owned()]);
        let tree = Tree::new(Path::new(REPO), &root, text.as_bytes(), LUAU_LSP_READ, &defs);
        let other = sourcemap(&["A"]);
        let without = Tree::new(
            Path::new(REPO),
            &loads(&other).unwrap(),
            other.as_bytes(),
            LUAU_LSP_READ,
            &defs,
        );
        assert_ne!(tree.view(Vec::new()), without.view(Vec::new()));
        let meta = tree_of(&sourcemap(&["A", "__index"]), LUAU_LSP_READ);
        assert_ne!(
            meta.view(Vec::new()),
            tree_of(&sourcemap(&["A"]), LUAU_LSP_READ).view(Vec::new())
        );
    }

    #[test]
    fn a_path_two_siblings_share_is_found() {
        assert_eq!(tree_of(&sourcemap(&["A", "B"]), LUAU_LSP_READ).duplicated(), None);
        let twin = tree_of(&sourcemap(&["A", "B", "A"]), LUAU_LSP_READ);
        assert_eq!(twin.duplicated(), Some("game/ReplicatedStorage/Lib/A"));
        let cousins = sourcemap(&["A"]).replace(
            r#"src/A.luau"]}"#,
            r#"src/A.luau"],"children":[{"name":"A","className":"ModuleScript","filePaths":["src/A/A.luau"]}]}"#,
        );
        assert_eq!(
            tree_of(&cousins, LUAU_LSP_READ).duplicated(),
            None,
            "a child named as its parent"
        );
        // The module Pkg.Bolt and a sibling of Pkg named "Pkg/Bolt" join to one path, either order.
        let pkg = r#"{"name":"Pkg","className":"Folder","children":[{"name":"Bolt","className":"ModuleScript","filePaths":["a/Bolt.luau"]}]}"#;
        let slash = r#"{"name":"Pkg/Bolt","className":"ModuleScript","filePaths":["other/Ghost.luau"]}"#;
        let with = |kids: &str| {
            format!(
                r#"{{"name":"X","className":"DataModel","children":[{{"name":"ReplicatedStorage","className":"ReplicatedStorage","children":[{kids}]}}]}}"#
            )
        };
        let found = Some("game/ReplicatedStorage/Pkg/Bolt");
        assert_eq!(
            tree_of(&with(&format!("{pkg},{slash}")), LUAU_LSP_READ).duplicated(),
            found
        );
        assert_eq!(
            tree_of(&with(&format!("{slash},{pkg}")), LUAU_LSP_READ).duplicated(),
            found
        );
        assert_eq!(
            tree_of(&with(slash), LUAU_LSP_READ).duplicated(),
            found,
            "a name with a slash alone"
        );
        assert_eq!(tree_of(&with(pkg), LUAU_LSP_READ).duplicated(), None);
    }
}
