//! The files the generator records in the manifest's `dependencies` and the `sourceDigest` over them (generate.py
//! `dependency_paths` and `dependency_state`, generate_numerics.py `dependency_state`): every show family file and the
//! files they require, the data and stubs the compiler loads, the tools that run it, each as the sha256 of its bytes,
//! with Kit's own files replaced by one entry, the digest of the Kit values the compiler read.
//!
//! The closure starts from [`SHOW_FAMILY`]'s `*.luau`, the [`CLIENT_ROOTS`], Kit's files and the [`FIXED`] files, and
//! follows each source's `require("./relative")` to the `.luau`, `.lua` or `init.luau` it names, except into the
//! generated folders ([`GENERATED_SINKS`]); a file that is missing fails with `missing preparation dependency`. A
//! Roblox type-only path that names no file on disk is skipped.

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::sync::LazyLock;

use regex::Regex;
use serde_json::Value;

use crate::deps::{kit_files, sha256_hex};
use crate::error::{self, Result};
use crate::names::{KIT_READS_SUFFIX, NUMERICS_FILES};
use crate::py;
use crate::pyjson::dumps_sorted;

/// The folder of the show families, whose `*.luau` files are all inputs.
const SHOW_FAMILY: &str = "studio/club/client/Show";
/// The club client's modules the closure starts from, in `studio/club/client/`.
const CLIENT_FOLDER: &str = "studio/club/client";
const CLIENT_ROOTS: [&str; 8] = [
    "EclipseManifest",
    "EclipseRoom",
    "SeoulManifest",
    "SeoulRoom",
    "VenueHeadLimits",
    "VenueLists",
    "VenueTrack",
    "PreparedTrackTypes",
];
/// The other files it starts from: the plan, the offline host, the show plan and the tools that load them.
const FIXED: [&str; 11] = [
    "studio/build/Plan.luau",
    "studio/club/tests/KitShim.luau",
    "studio/npc/tests/kitload.luau",
    "studio/npc/tests/kit.luau",
    "studio/services/ReplicatedStorage/DalbitShared/SeoulShowPlan.luau",
    "studio/gates/luau_bundle.py",
    "studio/gates/kit_source.py",
    "studio/gates/tests/build_mock_test.py",
    "docs/detail-notes/45-precomputed-shows/tools/generate.py",
    "docs/detail-notes/45-precomputed-shows/tools/prepare_shows.luau",
    "docs/detail-notes/45-precomputed-shows/tools/sharing.py",
];
/// The generated folders no closure enters.
const GENERATED_SINKS: [&str; 3] = [
    "studio/club/client/PreparedData",
    "studio/club/client/PreparedNumerics",
    "studio/club/client/PreparedNumericsExperiment",
];
const LUAU_EXT: &str = ".luau";
const LUA_EXT: &str = ".lua";
const INIT: &str = "init.luau";
/// A relative `require` in a source's text.
static REQUIRE: LazyLock<Option<Regex>> = LazyLock::new(|| Regex::new(r#"require\(\s*["'](\.[^"']+)["']\s*\)"#).ok());

/// `path` with `.` dropped and `..` applied, as `os.path.normpath` does a relative path; `None` when it climbs out.
fn normalize(path: &Path) -> Option<PathBuf> {
    let mut out: Vec<&std::ffi::OsStr> = Vec::new();
    for part in path.components() {
        match part {
            Component::Normal(name) => out.push(name),
            Component::ParentDir => {
                out.pop()?;
            }
            _ => {}
        }
    }
    Some(out.iter().collect())
}

/// The file a `require` of `relative` from `source` names, normalized, if one exists.
fn target(repo: &Path, source: &Path, relative: &str) -> Option<PathBuf> {
    let parent = source.parent().unwrap_or(Path::new(""));
    let base = parent.join(relative);
    let candidates = [
        PathBuf::from(format!("{}{LUAU_EXT}", base.display())),
        PathBuf::from(format!("{}{LUA_EXT}", base.display())),
        base.join(INIT),
    ];
    let found = candidates.into_iter().find(|p| repo.join(p).is_file())?;
    normalize(&found)
}

/// The closure's files, repo-relative.
pub(crate) fn compiler_inputs(repo: &Path) -> Result<BTreeSet<PathBuf>> {
    let mut paths: BTreeSet<PathBuf> = BTreeSet::new();
    let family = repo.join(SHOW_FAMILY);
    for entry in fs::read_dir(&family).map_err(|e| error::os(&e, Some(&family)))? {
        let entry = entry.map_err(|e| error::os(&e, Some(&family)))?;
        let name = entry.file_name().to_string_lossy().into_owned();
        if name.ends_with(LUAU_EXT) {
            paths.insert(Path::new(SHOW_FAMILY).join(name));
        }
    }
    paths.extend(
        CLIENT_ROOTS
            .iter()
            .map(|name| Path::new(CLIENT_FOLDER).join(format!("{name}{LUAU_EXT}"))),
    );
    paths.extend(kit_files(repo)?.into_iter().map(|(path, _)| PathBuf::from(path)));
    paths.extend(FIXED.iter().map(PathBuf::from));
    paths.extend(NUMERICS_FILES.iter().map(PathBuf::from));
    let mut pending: Vec<PathBuf> = paths.iter().cloned().collect();
    while let Some(source) = pending.pop() {
        let full = repo.join(&source);
        if !full.is_file() {
            return error::value(format!("missing preparation dependency: {}", source.display()));
        }
        let text = py::read_text(&full)?;
        let Some(re) = REQUIRE.as_ref() else { continue };
        for found in re.captures_iter(&text) {
            let base = if source == Path::new(crate::names::RUNNER) {
                Path::new(crate::names::VIRTUAL_RUNNER)
            } else {
                source.as_path()
            };
            let Some(target) = found.get(1).and_then(|m| target(repo, base, m.as_str())) else {
                continue;
            };
            if GENERATED_SINKS.iter().any(|sink| target.starts_with(sink)) {
                continue;
            }
            if paths.insert(target.clone()) {
                pending.push(target);
            }
        }
    }
    Ok(paths)
}

/// Check the actual compiler graph, not every file of the broader digest inventory (which
/// includes whole test harnesses). Only narrow a mirror when every reachable import is
/// accounted for by the literal dependency walker. Reject aliases and alternate syntax.
pub(crate) fn imports_known(repo: &Path) -> Result<bool> {
    use crate::names::{RUNNER, VIRTUAL_RUNNER};
    use crate::tokens::{Kind, pieces};
    let Some(re) = REQUIRE.as_ref() else { return Ok(false) };
    let mut visited = BTreeSet::new();
    let mut pending = vec![PathBuf::from(RUNNER)];
    while let Some(source) = pending.pop() {
        if !visited.insert(source.clone()) {
            continue;
        }
        let runner = source == Path::new(RUNNER);
        let base = if runner { Path::new(VIRTUAL_RUNNER) } else { &source };
        let text = py::read_text(&repo.join(&source))?;
        for piece in pieces(&text).filter(|p| p.kind == Kind::Kept) {
            let word = &text[piece.start..piece.end];
            if word.starts_with('`') && word.contains("require") {
                return Ok(false);
            }
            if word != "require" {
                continue;
            }
            // KitLoad supplies Plan through the injected environment's resolver.
            if source == Path::new("studio/npc/tests/kitload.luau")
                && text[..piece.start].ends_with("env.")
                && text[piece.end..].starts_with(" = function")
            {
                continue;
            }
            let Some(call) = re
                .captures_at(&text, piece.start)
                .filter(|m| m.get(0).is_some_and(|v| v.start() == piece.start))
            else {
                return Ok(false);
            };
            let relative = &call[1];
            // Only the separate experiment mode reads this generated package.
            if runner && relative == "../client/PreparedData/Index" {
                continue;
            }
            let Some(module) = target(repo, base, relative) else {
                // Roblox-only type imports have no file at their offline relative path.
                if text[..piece.start].rsplit_once('\n').is_some_and(|(_, line)| {
                    (line.trim_start().starts_with("export type ") || line.trim_start().starts_with("type "))
                        && line.ends_with("typeof(")
                }) {
                    continue;
                }
                return Ok(false);
            };
            if GENERATED_SINKS.iter().any(|sink| module.starts_with(sink)) {
                return Ok(false);
            }
            pending.push(module);
        }
    }
    Ok(true)
}

/// Refuse publication if either membership or any source byte changed since capture.
pub(crate) fn verify_snapshot(repo: &Path, snapshot: &Path) -> Result<()> {
    if !imports_known(snapshot)? {
        return error::value("cannot certify dynamic compiler dependencies");
    }
    let original = compiler_inputs(snapshot)?;
    let current = compiler_inputs(repo)?;
    if let Some(path) = original.symmetric_difference(&current).next() {
        return error::value(format!("preparation inputs changed: {}", path.display()));
    }
    for path in original {
        if py::read_bytes(&repo.join(&path))? != py::read_bytes(&snapshot.join(&path))? {
            return error::value(format!("preparation input changed: {}", path.display()));
        }
    }
    Ok(())
}

/// Every input file's sha256 by repo-relative path, with Kit's files out and the numerics tools' in, `kit_reads_digest`
/// recorded under [`KIT_READS_KEY`]; and the `sourceDigest` over that table.
pub fn dependency_state(repo: &Path, kit_reads_digest: &str) -> Result<(BTreeMap<String, String>, String)> {
    let files = kit_files(repo)?;
    let reads_key = files
        .first()
        .map_or_else(String::new, |(entry, _)| format!("{entry}{KIT_READS_SUFFIX}"));
    let kit: BTreeSet<PathBuf> = files.into_iter().map(|(path, _)| PathBuf::from(path)).collect();
    let mut dependencies = BTreeMap::new();
    for path in compiler_inputs(repo)?.into_iter().filter(|path| !kit.contains(path)) {
        let bytes = py::read_bytes(&repo.join(&path))?;
        dependencies.insert(path.to_string_lossy().into_owned(), sha256_hex(&bytes));
    }
    dependencies.insert(reads_key, kit_reads_digest.to_owned());
    let table: Value = Value::Object(
        dependencies
            .iter()
            .map(|(k, v)| (k.clone(), Value::String(v.clone())))
            .collect(),
    );
    let digest = sha256_hex(dumps_sorted(&table).as_bytes());
    Ok((dependencies, digest))
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn paths_normalize_as_os_path_does() {
        assert_eq!(normalize(Path::new("a/./b/../c")), Some(PathBuf::from("a/c")));
        assert_eq!(normalize(Path::new("a/../../c")), None);
    }

    #[test]
    fn a_require_names_the_file_it_resolves_to() {
        let root = std::env::temp_dir().join(format!("numerics-inputs-{}", std::process::id()));
        let _ = fs::remove_dir_all(&root);
        fs::create_dir_all(root.join("a/sub")).unwrap_or_else(|e| panic!("{e}"));
        fs::write(root.join("a/x.luau"), "").unwrap_or_else(|e| panic!("{e}"));
        fs::write(root.join("a/sub/init.luau"), "").unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(
            target(&root, Path::new("a/y.luau"), "./x"),
            Some(PathBuf::from("a/x.luau"))
        );
        assert_eq!(
            target(&root, Path::new("a/y.luau"), "./sub"),
            Some(PathBuf::from("a/sub/init.luau"))
        );
        assert_eq!(
            target(&root, Path::new("a/sub/z.luau"), "../x"),
            Some(PathBuf::from("a/x.luau"))
        );
        assert_eq!(target(&root, Path::new("a/y.luau"), "./missing"), None);
        let _ = fs::remove_dir_all(&root);
    }
}
