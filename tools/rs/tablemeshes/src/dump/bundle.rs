//! The chunk `luau` runs: the offline Roblox mock, the dump script, and the sources the mock loads as its `...`.
//!
//! It is the chunk `studio/services/ReplicatedStorage/DalbitFood/tests/foodmodels.py` builds (the mock up to its build,
//! a test, `build_mock_test.py`'s sources), assembled here from `luaubundle`'s wrap constants and long strings because
//! the mock wants one keyed table as `...`, which [`luaubundle::bundle_text`] doesn't make.

use std::fs;
use std::path::{Path, PathBuf};

use luaubundle::{ARG_JOIN, kit_chunk, long_string};

/// The mock, repo-relative.
pub const MOCK_PATH: &str = "studio/gates/tests/build_mock_test.luau";
/// The heading where the mock stops and its own build begins; the chunk takes the text before it (foodmodels.py's
/// `MOCK_END`).
pub const MOCK_END: &str =
    "-- ---------------------------------------------------------------- the build and its counts";
/// The dump script, repo-relative.
pub const SCRIPT_PATH: &str = "tools/meshes/dump_table_specs.luau";
/// The folder of the kit's modules, and its constructors' folder.
const BUILD_DIR: &str = "studio/build";
const BUILD_MODULES_DIR: &str = "Build";
/// The food runtime's models and rules, one folder of modules.
const FOOD_DIR: &str = "studio/services/ReplicatedStorage/DalbitFood";
/// Keys of the food modules, as `build_mock_test.py` keys sources: relative to `studio/build`.
const FOOD_KEY_PREFIX: &str = "../services/ReplicatedStorage/DalbitFood/";
/// The NPC modules the mock loads beside the kit (its `module(...)` calls for DalbitNpcs, before MOCK_END).
const NPC_DIR: &str = "studio/npc";
const NPC_MODULES: [&str; 5] = ["Claims", "HostRules", "SeatOrder", "SeatBench", "SeatGroups"];
const NPC_KEY_PREFIX: &str = "../npc/";
/// A module's extension.
const LUAU_EXT: &str = "luau";
/// The text before the mock's build, or an error unless the heading is in the mock exactly once.
pub fn mock_prefix(mock: &str) -> Result<&str, String> {
    let count = mock.matches(MOCK_END).count();
    if count != 1 {
        return Err(format!(
            "{MOCK_PATH}: the build's heading is there {count} times, not once; the dump takes the mock up to it"
        ));
    }
    Ok(mock.split(MOCK_END).next().unwrap_or(mock))
}

/// Walks up from `start` to the folder that holds [`MOCK_PATH`].
pub fn find_repo(start: &Path) -> Result<PathBuf, String> {
    start
        .ancestors()
        .find(|dir| dir.join(MOCK_PATH).is_file())
        .map(Path::to_path_buf)
        .ok_or_else(|| format!("no folder above {} holds {MOCK_PATH}; pass --repo", start.display()))
}

fn read(path: &Path) -> Result<String, String> {
    fs::read_to_string(path).map_err(|e| format!("cannot read {}: {e}", path.display()))
}

/// The `.luau` files directly in `dir` whose names have no further dot (a module, not a `.client` or `.server` script),
/// sorted by name, as (stem, path).
fn modules_in(dir: &Path) -> Result<Vec<(String, PathBuf)>, String> {
    let mut found = Vec::new();
    for entry in fs::read_dir(dir).map_err(|e| format!("cannot read {}: {e}", dir.display()))? {
        let path = entry.map_err(|e| format!("cannot read {}: {e}", dir.display()))?.path();
        let stem = path.file_stem().and_then(|s| s.to_str()).map(str::to_owned);
        let is_module = path.extension().is_some_and(|e| e == LUAU_EXT) && path.is_file();
        if let (true, Some(stem)) = (is_module, stem) {
            if !stem.contains('.') {
                found.push((stem, path));
            }
        }
    }
    found.sort();
    Ok(found)
}

/// The sources the mock loads, as (key, text) in key order: `studio/build`'s modules (Kit as `luaubundle`'s chunk, its
/// siblings inside it) and `Build/`'s, the NPC modules the mock names, and every module of the food runtime.
pub fn source_entries(repo: &Path) -> Result<Vec<(String, String)>, String> {
    let kit_paths: Vec<PathBuf> = kit::KIT_MODULES.iter().map(|p| repo.join(p)).collect();
    let mut entries = Vec::new();
    let build = repo.join(BUILD_DIR);
    for (stem, path) in modules_in(&build)? {
        let key = format!("{stem}.{LUAU_EXT}");
        if path == kit_paths[0] {
            entries.push((key, kit_chunk(repo).map_err(|e| e.to_string())?));
        } else if !kit_paths.contains(&path) {
            entries.push((key, read(&path)?));
        }
    }
    for (stem, path) in modules_in(&build.join(BUILD_MODULES_DIR))? {
        entries.push((format!("{BUILD_MODULES_DIR}/{stem}.{LUAU_EXT}"), read(&path)?));
    }
    for name in NPC_MODULES {
        let path = repo.join(NPC_DIR).join(format!("{name}.{LUAU_EXT}"));
        entries.push((format!("{NPC_KEY_PREFIX}{name}.{LUAU_EXT}"), read(&path)?));
    }
    for (stem, path) in modules_in(&repo.join(FOOD_DIR))? {
        entries.push((format!("{FOOD_KEY_PREFIX}{stem}.{LUAU_EXT}"), read(&path)?));
    }
    entries.sort();
    Ok(entries)
}

/// The chunk: `return (function(...) <mock> <script> end)({ [key] = source, ... })`.
#[must_use]
pub fn chunk(mock_prefix: &str, script: &str, entries: &[(String, String)]) -> String {
    let table: Vec<String> = entries
        .iter()
        .map(|(key, text)| format!("[ {} ] = {}", long_string(key), long_string(text)))
        .collect();
    format!(
        "return (function(...)\n{mock_prefix}{script}\nend)({{\n{}\n}})\n",
        table.join(ARG_JOIN)
    )
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn the_mock_is_cut_at_its_build_heading_once() {
        let mock = format!("local SOURCES = ...\n{MOCK_END}\nbuild()\n");
        assert_eq!(mock_prefix(&mock), Ok("local SOURCES = ...\n"));
        assert!(mock_prefix("no heading").is_err());
        assert!(mock_prefix(&format!("{MOCK_END}\n{MOCK_END}")).is_err());
    }

    #[test]
    fn the_chunk_wraps_the_mock_the_script_and_a_keyed_table() {
        let entries = vec![
            ("A.luau".to_owned(), "a".to_owned()),
            ("B/c.luau".to_owned(), "x]=]y".to_owned()),
        ];
        let text = chunk("mock\n", "script", &entries);
        assert!(text.starts_with("return (function(...)\nmock\nscript\nend)({\n"));
        assert!(text.contains("[ [=[\nA.luau]=] ] = [=[\na]=]"));
        assert!(text.contains("[ [=[\nB/c.luau]=] ] = [==[\nx]=]y]==]"));
        assert!(text.ends_with("\n})\n"));
    }
}
