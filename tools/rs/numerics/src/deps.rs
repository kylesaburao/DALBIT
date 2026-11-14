//! The numerics' input state (generate.py `dependency_paths`, `dependency_state`; generate_numerics.py
//! `dependency_state`): every input file's digest by repo-relative path, Kit's files replaced by the digest of the Kit
//! values the compiler reads, and the digest of that map.
//!
//! The per-file digest is one seam, [`FileDigest`], and every file of the state, the four the numerics add included,
//! goes through it: [`blind_digest`] (what the check compares and `stamp` records: a Luau module's code tokens, blind
//! to comments and whitespace) and [`raw_digest`] (sha256 of the bytes, what the Python generator writes).

use std::collections::{BTreeMap, BTreeSet};
use std::fs;
use std::path::{Component, Path, PathBuf};
use std::sync::LazyLock;

use regex::Regex;
use sha2::{Digest, Sha256};

use crate::error::{self, Error, Result};
use crate::names::{KIT_READS_TOOL, KIT_READS_TRACER, NUMERICS_TOOL, READS_SUFFIX, RUNNER};
use crate::py;
use crate::pyjson;
use crate::tokens::{Kind, pieces};

/// The folder every show family module is in, each `*.luau` in it a root (generate.py `dependency_paths`).
const SHOW_DIR: &str = "studio/club/client/Show";
/// The show client folder, the adapters' folder and the generated sinks' parent.
const CLIENT_DIR: &str = "studio/club/client";
/// The adapters each a root, as `<CLIENT_DIR>/<name>.luau`.
const ROOT_MODULES: [&str; 8] = [
    "EclipseManifest",
    "EclipseRoom",
    "SeoulManifest",
    "SeoulRoom",
    "VenueHeadLimits",
    "VenueLists",
    "VenueTrack",
    "PreparedTrackTypes",
];
/// The other roots: plans, the offline host, the bundle tools and generate.py's own files.
const FIXED_ROOTS: [&str; 11] = [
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
/// The generated folders a require into is never followed (generate.py `GENERATED_SINKS`), under CLIENT_DIR.
const GENERATED_SINKS: [&str; 3] = ["PreparedData", "PreparedNumerics", "PreparedNumericsExperiment"];
/// The extension of a module, and its folder form.
const LUAU_EXT: &str = ".luau";
const LUA_EXT: &str = ".lua";
const INIT_MODULE: &str = "init.luau";
/// A relative string require (generate.py `REQUIRE`).
const REQUIRE: &str = r#"require\(\s*["'](\.[^"']+)["']\s*\)"#;
static REQUIRE_RE: LazyLock<Option<Regex>> = LazyLock::new(|| Regex::new(REQUIRE).ok());

/// A file's digest from its repo-relative path and bytes.
pub type FileDigest = fn(&str, &[u8]) -> String;

/// sha256 of the bytes as lowercase hex (generate.py `digest`).
#[must_use]
pub fn sha256_hex(bytes: &[u8]) -> String {
    Sha256::digest(bytes).iter().map(|b| format!("{b:02x}")).collect()
}

/// [`sha256_hex`] of the bytes, whatever the file: what generate_numerics.py records.
#[must_use]
pub fn raw_digest(_path: &str, bytes: &[u8]) -> String {
    sha256_hex(bytes)
}

/// The first line of every token digest: names its form, so a change to the form changes every digest.
const TOKEN_DOMAIN: &str = "moonlight-numerics-luau-tokens-v1\n";
/// A directive comment, which is code to Luau (`--!strict`), kept verbatim when it opens a line.
const DIRECTIVE: &str = "--!";

/// The digest of a `.luau` or `.lua` file with valid UTF-8 bytes: sha256 over [`TOKEN_DOMAIN`], then each kept piece of
/// the file in order (every token of kit_reads.py's pattern, and a directive comment that starts a line) as its byte
/// length in eight little-endian bytes followed by its source bytes. Comments and whitespace are not in it, and the
/// lengths keep `a--[[x]]b`, `ab` and `a b` apart. Any other file is [`raw_digest`].
#[must_use]
pub fn blind_digest(path: &str, bytes: &[u8]) -> String {
    let is_luau = path.ends_with(LUAU_EXT) || path.ends_with(LUA_EXT);
    let Some(text) = is_luau.then(|| std::str::from_utf8(bytes).ok()).flatten() else {
        return raw_digest(path, bytes);
    };
    let mut hasher = Sha256::new();
    hasher.update(TOKEN_DOMAIN.as_bytes());
    for piece in pieces(text) {
        let source = &text[piece.start..piece.end];
        let kept = piece.kind == Kind::Kept
            || (piece.kind == Kind::Comment && piece.line_start && source.starts_with(DIRECTIVE));
        if kept {
            hasher.update((source.len() as u64).to_le_bytes());
            hasher.update(source.as_bytes());
        }
    }
    hasher.finalize().iter().map(|b| format!("{b:02x}")).collect()
}

/// A state: each input's digest by repo-relative path, and the digest of that map as JSON.
#[derive(Debug, Clone, PartialEq, Eq)]
pub struct State {
    pub dependencies: BTreeMap<String, String>,
    pub digest: String,
}

/// The digest of a string map as the Python's `json.dumps(sort_keys=True, separators=(",", ":"))`.
#[must_use]
pub fn map_digest(map: &BTreeMap<String, String>) -> String {
    sha256_hex(pyjson::dumps_map(map).as_bytes())
}

/// The key the Kit reads' digest has in the state (generate_numerics.py `KIT_READS_KEY`: Kit's entry module, then
/// the suffix).
#[must_use]
pub fn kit_reads_key() -> String {
    format!("{}{READS_SUFFIX}", kit::KIT_MODULES[0])
}

/// Kit's files as kit_source.py reads them (bytes decoded as UTF-8, Python's error words).
pub fn kit_files(repo: &Path) -> Result<Vec<(&'static str, String)>> {
    luaubundle::kit_files_with(repo, |path| py::decode(py::read_bytes(path)?))
}

/// generate_numerics.py `dependency_state`: generate.py's state less Kit's files, plus generate_numerics.py,
/// kit_reads.py, the compiler and the read tracer, and `kit_reads_digest` under [`kit_reads_key`].
pub fn dependency_state(repo: &Path, kit_reads_digest: &str, file_digest: FileDigest) -> Result<State> {
    let mut dependencies = BTreeMap::new();
    for (rel, path) in dependency_paths(repo)? {
        let bytes = py::read_bytes(&path)?;
        dependencies.insert(rel.clone(), file_digest(&rel, &bytes));
    }
    for (path, _) in kit_files(repo)? {
        if dependencies.remove(path).is_none() {
            return Err(error::key(path));
        }
    }
    for rel in [NUMERICS_TOOL, KIT_READS_TOOL, RUNNER, KIT_READS_TRACER] {
        let bytes = py::read_bytes(&repo.join(rel))?;
        dependencies.insert(rel.to_owned(), file_digest(rel, &bytes));
    }
    dependencies.insert(kit_reads_key(), kit_reads_digest.to_owned());
    let digest = map_digest(&dependencies);
    Ok(State { dependencies, digest })
}

/// generate.py `dependency_paths`: the roots and every module their relative string requires reach, as
/// `(repo-relative path, path)` sorted by the relative path.
pub fn dependency_paths(repo: &Path) -> Result<Vec<(String, PathBuf)>> {
    let mut roots = BTreeSet::new();
    if let Ok(entries) = fs::read_dir(repo.join(SHOW_DIR)) {
        for entry in entries.flatten() {
            if entry.file_name().to_string_lossy().ends_with(LUAU_EXT) {
                roots.insert(repo.join(SHOW_DIR).join(entry.file_name()));
            }
        }
    }
    roots.extend(
        ROOT_MODULES
            .iter()
            .map(|name| repo.join(CLIENT_DIR).join(format!("{name}{LUAU_EXT}"))),
    );
    roots.extend(kit_files(repo)?.into_iter().map(|(path, _)| repo.join(path)));
    roots.extend(FIXED_ROOTS.iter().map(|path| repo.join(path)));
    let sinks: Vec<PathBuf> = GENERATED_SINKS
        .iter()
        .map(|name| repo.join(CLIENT_DIR).join(name))
        .collect();
    walk(repo, roots, &sinks)
}

/// The closure of `roots` under relative string requires, skipping any target in or at a sink; a root that isn't a
/// file is `missing preparation dependency: <relative path>`.
pub fn walk(repo: &Path, roots: BTreeSet<PathBuf>, sinks: &[PathBuf]) -> Result<Vec<(String, PathBuf)>> {
    let Some(require) = REQUIRE_RE.as_ref() else {
        return error::value(format!("bad require pattern {REQUIRE}"));
    };
    let mut pending: Vec<PathBuf> = roots.iter().cloned().collect();
    let mut paths = roots;
    while let Some(source) = pending.pop() {
        if !source.is_file() {
            return error::value(format!("missing preparation dependency: {}", relative(repo, &source)?));
        }
        let text = py::read_text(&source)?;
        let parent = source.parent().unwrap_or(repo);
        for found in require.captures_iter(&text) {
            let Some(rel) = found.get(1) else { continue };
            let Some(target) = module_file(&parent.join(rel.as_str())) else {
                continue;
            };
            let target = normpath(&target);
            if sinks.iter().any(|sink| target.starts_with(sink)) {
                continue;
            }
            if paths.insert(target.clone()) {
                pending.push(target);
            }
        }
    }
    let mut out = Vec::with_capacity(paths.len());
    for path in paths {
        out.push((relative(repo, &path)?, path));
    }
    out.sort();
    Ok(out)
}

/// The file a require names: `<base>.luau`, `<base>.lua` or `<base>/init.luau`, the first that is a file.
fn module_file(base: &Path) -> Option<PathBuf> {
    let text = base.as_os_str().to_string_lossy();
    [
        PathBuf::from(format!("{text}{LUAU_EXT}")),
        PathBuf::from(format!("{text}{LUA_EXT}")),
        base.join(INIT_MODULE),
    ]
    .into_iter()
    .find(|p| p.is_file())
}

/// `os.path.normpath` of an absolute path: `.` gone, `..` taking off the folder before it.
fn normpath(path: &Path) -> PathBuf {
    let mut out = PathBuf::new();
    for part in path.components() {
        match part {
            Component::CurDir => {}
            Component::ParentDir => {
                if out.parent().is_some() {
                    out.pop();
                }
            }
            other => out.push(other.as_os_str()),
        }
    }
    out
}

/// `str(path.relative_to(repo))`, with pathlib's error words.
fn relative(repo: &Path, path: &Path) -> Result<String> {
    path.strip_prefix(repo)
        .map(|p| p.to_string_lossy().into_owned())
        .map_err(|_| {
            Error::Value(format!(
                "{} is not in the subpath of {}",
                py::repr_str(&path.to_string_lossy()),
                py::repr_str(&repo.to_string_lossy())
            ))
        })
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn normpath_is_lexical() {
        assert_eq!(normpath(Path::new("/a/b/../c/./d")), PathBuf::from("/a/c/d"));
        assert_eq!(normpath(Path::new("/../a")), PathBuf::from("/a"));
    }

    const MODULE: &str = "m.luau";

    fn blind(text: &str) -> String {
        blind_digest(MODULE, text.as_bytes())
    }

    #[test]
    fn comments_and_whitespace_do_not_change_the_digest() {
        let base = blind("local x = 1\nreturn x + 2\n");
        for same in [
            "-- a note\nlocal x = 1\nreturn x + 2\n",
            "local x = 1\nreturn x + 2 -- trailing\n",
            "local x = 1 --[[ block ]] \nreturn x + 2\n",
            "local x = 1\n--[==[ level two ]] still ]==]\nreturn x + 2\n",
            "local x = 1\n--[==[ a different note ]==]\nreturn x + 2\n",
            "\n\nlocal x  =  1\n\n\t  return x+2",
        ] {
            assert_eq!(blind(same), base, "{same:?}");
        }
    }

    #[test]
    fn code_changes_change_the_digest() {
        let base = blind("local x = 1\nreturn x + 2\n");
        for different in [
            "local x = 1\nreturn x + 3\n",
            "local y = 1\nreturn y + 2\n",
            "local x = 1\nreturn x - 2\n",
            "local x = 1\nreturn x + 2 + 0\n",
        ] {
            assert_ne!(blind(different), base, "{different:?}");
        }
    }

    #[test]
    fn comment_openers_inside_strings_are_code() {
        for (a, b) in [
            ("s = \"a -- b\"", "s = \"a -- c\""),
            ("s = 'a -- b'", "s = 'a -- c'"),
            ("s = [[a -- b]]", "s = [[a -- c]]"),
            ("s = [==[a -- b]==]", "s = [==[a -- c]==]"),
            ("s = `a -- {x} b`", "s = `a -- {x} c`"),
        ] {
            assert_ne!(blind(a), blind(b), "{a:?}");
        }
    }

    #[test]
    fn a_directive_at_a_line_start_is_code() {
        let plain = blind("local x = 1\n");
        let strict = blind("--!strict\nlocal x = 1\n");
        assert_ne!(strict, plain);
        assert_ne!(blind("--!nonstrict\nlocal x = 1\n"), strict);
        assert_eq!(blind("-- !strict\nlocal x = 1\n"), plain);
        assert_eq!(blind("local x = 1 --!strict\n"), plain);
        assert_eq!(blind("--!strict\n\n\nlocal x = 1\n"), strict);
    }

    #[test]
    fn token_lengths_keep_neighbours_apart() {
        assert_ne!(blind("a--[[x]]b"), blind("ab"));
        assert_ne!(blind("a b"), blind("ab"));
        assert_eq!(blind("a--[[x]]b"), blind("a b"));
    }

    #[test]
    fn other_files_are_raw() {
        let bytes = b"# a\nx = 1\n";
        assert_eq!(blind_digest("tool.py", bytes), sha256_hex(bytes));
        let invalid = [0x66, 0xff, 0x6f];
        assert_eq!(blind_digest("m.luau", &invalid), sha256_hex(&invalid));
        assert_eq!(blind_digest("tool.py", bytes), raw_digest("tool.py", bytes));
    }
}
