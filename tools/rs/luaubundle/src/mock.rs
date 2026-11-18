//! The offline build mock's bundle (build_mock_test.py `entries`, `bundle`): `studio/gates/tests/build_mock_test.luau`
//! wrapped in a function whose arguments are the mock's sources and, for a harness, `{ harness, gate }` Luau sources.
//! The drivers that reuse the mock (`boutique`) pass their own harness and gate chunk.

use std::fs;
use std::path::{Path, PathBuf};

use crate::source::{kit_chunk, long_string};
use crate::{Error, Result};

/// The test the bundle wraps, and the folder the keys are relative to (build_mock_test.py `HERE`'s test, `BUILD`).
const MOCK_TEST: &str = "studio/gates/tests/build_mock_test.luau";
const BUILD: &str = "studio/build";
const BUILD_CONSTRUCTORS: &str = "studio/build/Build";
const STUDIO: &str = "studio";
/// A source's extension, and the prefix a name has when a glob skips it.
const LUAU_EXT: &str = "luau";
const HIDDEN: char = '.';
/// The dance pit's spots, the NPCs' seat grouping, its claims and what a player hold is, all in studio/npc.
const NPC_MODULES: [&str; 6] = [
    "ClubSpots",
    "SeatGroups",
    "SeatBench",
    "SeatOrder",
    "Claims",
    "HostRules",
];
const NPC: &str = "studio/npc";
/// ReplicatedStorage.DalbitFood's model modules the mock loads: FoodModels (the facade), the modules it composes and
/// FoodTone (build_mock_test.py `FOOD_MODELS`).
const FOOD_MODELS: [&str; 9] = [
    "FoodModels",
    "FoodModelKit",
    "FoodMeat",
    "FoodDishes",
    "FoodDrinks",
    "FoodPot",
    "FoodDevices",
    "FoodSides",
    "FoodTone",
];
const FOOD: &str = "studio/services/ReplicatedStorage/DalbitFood";
/// The bars' rules and the champagne tower's model.
const BAR_MODULES: [&str; 2] = ["BarRules", "BarModels"];
const BARS: &str = "studio/services/ServerScriptService/DalbitBars";
/// The street sound names the context scripts read (ReplicatedStorage.DalbitSound.StreetSoundNames).
const STREET_SOUND_NAMES: &str = "studio/sound/client/StreetSoundNames.luau";
/// The context constructors, and SKY GATE's park page's stand-in the context check sets in DalbitContext.
const CONTEXT: &str = "studio/context";
const PARK_FIXTURE: &str = "studio/context/tests/skygatepark_fixture.luau";
/// The key of a source outside studio/build: its path under studio, reached from the build folder.
const UP: &str = "../";
/// The bundle's pieces (build_mock_test.py `bundle`).
const OPEN: &str = "return (function(...)\n";
const MID: &str = "\nend)(";
const CLOSE: &str = ")\n";
const TABLE_OPEN: &str = "{\n";
const TABLE_CLOSE: &str = "\n}";
const ENTRY_JOIN: &str = "\n";

/// A file's text read as Python's text mode reads UTF-8: `\r\n` and a lone `\r` are each one `\n`.
pub fn read_text(path: &Path) -> Result<String> {
    let text = fs::read_to_string(path).map_err(|e| Error(format!("cannot read {}: {e}", path.display())))?;
    Ok(if text.contains('\r') {
        text.replace("\r\n", "\n").replace('\r', "\n")
    } else {
        text
    })
}

/// The `.luau` files directly in `folder` that a glob of `*.luau` lists (no dotfile), as repo-relative paths.
fn luau_in(repo: &Path, folder: &str) -> Result<Vec<String>> {
    let dir = repo.join(folder);
    let mut found = Vec::new();
    for entry in fs::read_dir(&dir).map_err(|e| Error(format!("cannot read {}: {e}", dir.display())))? {
        let entry = entry.map_err(|e| Error(format!("cannot read {}: {e}", dir.display())))?;
        let name = entry.file_name().to_string_lossy().into_owned();
        let luau = Path::new(&name).extension().is_some_and(|e| e == LUAU_EXT);
        if !name.starts_with(HIDDEN) && luau {
            found.push(format!("{folder}/{name}"));
        }
    }
    Ok(found)
}

/// The mock's source paths in the order its table lists them (build_mock_test.py `entries`).
fn paths(repo: &Path) -> Result<Vec<String>> {
    let mut paths = luau_in(repo, BUILD)?;
    paths.extend(luau_in(repo, BUILD_CONSTRUCTORS)?);
    paths.sort();
    paths.extend(NPC_MODULES.map(|name| format!("{NPC}/{name}.{LUAU_EXT}")));
    paths.extend(FOOD_MODELS.map(|name| format!("{FOOD}/{name}.{LUAU_EXT}")));
    paths.extend(BAR_MODULES.map(|name| format!("{BARS}/{name}.{LUAU_EXT}")));
    paths.push(STREET_SOUND_NAMES.to_owned());
    let mut context = luau_in(repo, CONTEXT)?;
    context.sort();
    paths.extend(context);
    paths.push(PARK_FIXTURE.to_owned());
    Ok(paths)
}

/// A source's key: its path under studio/build, as `../npc/ClubSpots.luau` for one beside it.
fn key(path: &str) -> String {
    let build = format!("{BUILD}/");
    match path.strip_prefix(&build) {
        Some(rest) => rest.to_owned(),
        None => format!("{UP}{}", path.strip_prefix(&format!("{STUDIO}/")).unwrap_or(path)),
    }
}

/// One Luau table entry per source, keyed by its path under studio/build; Kit is one entry, its chunk (any sibling Kit
/// module is inlined in it and has none of its own).
pub fn entries(repo: &Path) -> Result<Vec<String>> {
    let kit_paths = kit::KIT_MODULES;
    let mut entries = Vec::new();
    for path in paths(repo)? {
        let text = if path == kit_paths[0] {
            kit_chunk(repo)?
        } else if kit_paths.contains(&path.as_str()) {
            continue;
        } else {
            read_text(&repo.join(&path))?
        };
        entries.push(format!("[ {} ] = {},", long_string(&key(&path)), long_string(&text)));
    }
    Ok(entries)
}

/// The chunk luau runs: build_mock_test.luau in a function whose arguments are the sources and, when a harness is
/// given, `{ harness = <long string>, gate = <long string>, build = false }`: the harness runs on the mock without the
/// whole Building built (the mock's `EXTRA.build`), which the drivers that use it don't need.
pub fn bundle(repo: &Path, extra: Option<(&str, &str)>) -> Result<String> {
    let test = read_text(&repo.join(MOCK_TEST))?;
    let mut args = format!("{TABLE_OPEN}{}{TABLE_CLOSE}", entries(repo)?.join(ENTRY_JOIN));
    if let Some((harness, gate)) = extra {
        args.push_str(&format!(
            ", {{ harness = {}, gate = {}, build = false }}",
            long_string(harness),
            long_string(gate)
        ));
    }
    Ok(format!("{OPEN}{test}{MID}{args}{CLOSE}"))
}

/// The file a bundle is written to in its private folder (build_mock_test.py `run`).
pub const BUNDLE_FILE: &str = "build_mock_bundle.luau";
/// The flag the mock's drivers run luau with: the gate's geometry is heavy for the default build.
pub const DRIVER_FLAGS: [&str; 1] = ["-O2"];

/// Writes `chunk` to [`BUNDLE_FILE`] in a private folder and runs luau on it with `flags`, its output going to this
/// process's; the exit code (build_mock_test.py `run`).
pub fn run(chunk: &str, flags: &[&str]) -> Result<i32> {
    let dir = crate::tree::TempDir::new("mockrun-")?;
    let path: PathBuf = dir.path().join(BUNDLE_FILE);
    fs::write(&path, chunk).map_err(|e| Error(format!("cannot write {}: {e}", path.display())))?;
    let status = std::process::Command::new(crate::run::LUAU)
        .args(flags)
        .arg(&path)
        .status()
        .map_err(|e| Error(format!("{}: {e}", crate::run::LUAU)))?;
    Ok(status.code().unwrap_or(1))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn keys_are_paths_under_the_build_folder() {
        assert_eq!(key("studio/build/Kit.luau"), "Kit.luau");
        assert_eq!(key("studio/build/Build/Dining.luau"), "Build/Dining.luau");
        assert_eq!(key("studio/npc/Claims.luau"), "../npc/Claims.luau");
        assert_eq!(key(PARK_FIXTURE), "../context/tests/skygatepark_fixture.luau");
    }

    #[test]
    fn read_text_reads_universal_newlines() {
        let dir = crate::tree::TempDir::new("mock-read-").unwrap_or_else(|e| panic!("{e}"));
        let file = dir.path().join("a.luau");
        fs::write(&file, "a\r\nb\rc\n").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(read_text(&file).unwrap_or_else(|e| panic!("{e}")), "a\nb\nc\n");
    }
}
