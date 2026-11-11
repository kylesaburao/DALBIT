//! The file a script is served from, as the project maps it: the folder its parent instance maps to under its deepest
//! `$path` root, then the entry there that is the sourcemap's (canonical) file. A symlinked script keeps the link's
//! path (`studio/services/ReplicatedStorage/DalbitShared/Kit.luau`, not `studio/build/Kit.luau`), so its folder is the
//! one to probe (docs/ops/rojo.md "Rojo quirks").

use std::fs;
use std::path::Path;

use crate::project::{Root, deepest};

/// The stem of a folder script's file (`init.luau`, `init.server.luau`, `init.meta.json`).
pub const INIT_STEM: &str = "init";
/// Ends a file name's stem.
const STEM_END: char = '.';
/// Joins folders in a served path.
const PATH_SEPARATOR: &str = "/";

/// The sorted entry names of the folder `dir`, none when it can't be read.
fn entries(dir: &Path) -> Vec<String> {
    let Ok(read) = fs::read_dir(dir) else {
        return Vec::new();
    };
    let mut names: Vec<String> = read
        .filter_map(|entry| entry.ok().and_then(|entry| entry.file_name().into_string().ok()))
        .collect();
    names.sort();
    names
}

fn stem(name: &str) -> &str {
    name.split_once(STEM_END).map_or(name, |(stem, _)| stem)
}

fn join(dir: &str, name: &str) -> String {
    if dir.is_empty() {
        name.to_owned()
    } else {
        format!("{dir}{PATH_SEPARATOR}{name}")
    }
}

/// The folder script files inside the served folder `dir`.
fn init_files(checkout: &Path, dir: &str) -> Vec<String> {
    entries(&checkout.join(dir))
        .into_iter()
        .filter(|name| stem(name) == INIT_STEM)
        .map(|name| join(dir, &name))
        .collect()
}

/// The served paths that may hold the script `names`, relative to the checkout.
fn candidates(checkout: &Path, roots: &[Root], names: &[String]) -> Vec<String> {
    if let Some(root) = roots.iter().find(|root| root.names == names) {
        if checkout.join(&root.path).is_dir() {
            return init_files(checkout, &root.path);
        }
        return vec![root.path.clone()];
    }
    let Some((last, parent)) = names.split_last() else {
        return Vec::new();
    };
    let Some(root) = deepest(roots, parent) else {
        return Vec::new();
    };
    let dir = parent[root.names.len()..]
        .iter()
        .fold(root.path.clone(), |dir, name| join(&dir, name));
    let mut found = Vec::new();
    for name in entries(&checkout.join(&dir)) {
        let path = join(&dir, &name);
        if name == *last && checkout.join(&path).is_dir() {
            found.extend(init_files(checkout, &path));
        } else if stem(&name) == last {
            found.push(path);
        }
    }
    found
}

/// The served path of the script `names` whose file is `canonical` (already canonicalized), relative to the checkout,
/// or `None` when no entry of its mapped folder is that file.
pub fn served_file(checkout: &Path, roots: &[Root], names: &[String], canonical: &Path) -> Option<String> {
    candidates(checkout, roots, names)
        .into_iter()
        .find(|path| fs::canonicalize(checkout.join(path)).is_ok_and(|resolved| resolved == canonical))
}
