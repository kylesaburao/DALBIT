//! `numerics stamp`: after generate_numerics.py writes a package (its dependency digests are raw sha256 of each file),
//! rewrites the digests the check compares into the comment-blind form ([`blind_digest`]), in the manifest and in the
//! registry module `Index.luau`. It runs no compiler and changes nothing else.
//!
//! [`decide`] reads the manifest against this tree's two states, each computed on the saved Kit reads' digest:
//! - [`Decision::Same`]: the manifest holds the comment-blind dependencies and source digest already;
//! - [`Decision::Stamp`]: it holds the raw ones, so it is a fresh generation of this tree;
//! - [`Decision::Stale`]: neither, so the package is not current for this tree and stamping would hide that.
//!
//! A stamp changes the `dependencies` and `sourceDigest` of the manifest, the `sha256` of its `Index.luau` module, and
//! the one digest literal in `Index.luau` (same length), and nothing else. Both files' new bytes are built and checked
//! before the first write: the manifest as loaded must equal [`pyjson::dumps_indented`] of itself and a newline (the
//! form Python writes), `Index.luau` must hold the old digest literal exactly once and hash to the manifest's record.

use std::fs;
use std::io::Write;
use std::path::Path;

use serde_json::Value;

use crate::check::{dependencies_value, load_manifest, saved_reads};
use crate::compiler::say;
use crate::deps::{State, blind_digest, dependency_state, raw_digest, sha256_hex};
use crate::error::{self, Result};
use crate::kitreads::overall_digest;
use crate::names::{FORMAT_VERSION, INDEX_DIGEST_PREFIX, INDEX_MODULE, MANIFEST, OUTPUT, keys};
use crate::py;
use crate::pyjson;

/// The line when the manifest is comment-blind already.
const SAME: &str = "SAME scene numerical package: dependency digests already comment-blind";
/// The start of the line after a stamp.
const STAMPED: &str = "STAMPED scene numerical package";
/// How many hex digits of the source digest the line shows.
const SHOWN_DIGITS: usize = 12;
/// What a stale manifest fails with.
const STALE: &str = "manifest is neither a fresh generation of this tree nor stamped; regenerate the numerics first";
/// The infix of a temporary file's name beside the file it replaces (not a Luau module's extension).
const TEMP_INFIX: &str = ".stamp-";

/// What the manifest is, against this tree.
#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum Decision {
    Same,
    Stamp,
    Stale,
}

/// The new bytes of the two files a stamp writes.
#[derive(Debug, PartialEq, Eq)]
pub struct Stamped {
    pub index: String,
    pub manifest: String,
}

/// Whether the manifest's dependencies and source digest are, together, those of `state`.
fn holds(manifest: &Value, state: &State) -> bool {
    py::get(manifest, keys::DEPENDENCIES).is_ok_and(|d| py::eq(d, &dependencies_value(state)))
        && py::get(manifest, keys::SOURCE_DIGEST).is_ok_and(|d| py::eq(d, &Value::String(state.digest.clone())))
}

/// The manifest against the comment-blind state, then the raw one; its format must be this tool's.
#[must_use]
pub fn decide(manifest: &Value, raw: &State, blind: &State) -> Decision {
    let format_ok = py::get(manifest, keys::FORMAT_VERSION).is_ok_and(|f| py::eq(f, &Value::from(FORMAT_VERSION)));
    if !format_ok {
        Decision::Stale
    } else if holds(manifest, blind) {
        Decision::Same
    } else if holds(manifest, raw) {
        Decision::Stamp
    } else {
        Decision::Stale
    }
}

/// The text of a registry module's digest literal for `digest`.
fn literal(digest: &str) -> String {
    format!("{INDEX_DIGEST_PREFIX}\"{digest}\"")
}

/// `Index.luau` holds the literal of `digest`.
pub fn verify_index(index: &str, digest: &str) -> Result<()> {
    if index.contains(&literal(digest)) {
        Ok(())
    } else {
        error::value(format!("{INDEX_MODULE} doesn't hold the source digest {digest}"))
    }
}

/// The manifest's row of `Index.luau`.
fn index_row(manifest: &mut Value) -> Result<&mut serde_json::Map<String, Value>> {
    manifest
        .get_mut(keys::MODULES)
        .and_then(|modules| modules.get_mut(INDEX_MODULE))
        .and_then(Value::as_object_mut)
        .ok_or_else(|| error::key(INDEX_MODULE))
}

/// The two files' new bytes for a stamp onto `blind`, every guard checked, nothing written.
pub fn plan_stamp(manifest_text: &str, index: &str, blind: &State) -> Result<Stamped> {
    let mut manifest: Value = serde_json::from_str(manifest_text).map_err(|e| error::Error::Value(e.to_string()))?;
    if format!("{}\n", pyjson::dumps_indented(&manifest)) != manifest_text {
        return error::value(format!("{MANIFEST} isn't in the form Python writes; refusing to stamp"));
    }
    let old = py::get(&manifest, keys::SOURCE_DIGEST)?
        .as_str()
        .ok_or_else(|| error::type_error("sourceDigest isn't a string"))?
        .to_owned();
    let needle = literal(&old);
    if index.matches(&needle).count() != 1 {
        return error::value(format!("{INDEX_MODULE} must hold `{needle}` exactly once"));
    }
    let row = index_row(&mut manifest)?;
    if row.get(keys::SHA256) != Some(&Value::String(sha256_hex(index.as_bytes())))
        || row.get(keys::BYTES) != Some(&Value::from(index.len()))
    {
        return error::value(format!("{INDEX_MODULE} doesn't match the manifest's record of it"));
    }
    let new_index = index.replacen(&needle, &literal(&blind.digest), 1);
    if new_index.len() != index.len() {
        return error::value(format!("{INDEX_MODULE} would change length"));
    }
    row.insert(keys::SHA256.to_owned(), Value::String(sha256_hex(new_index.as_bytes())));
    if let Value::Object(map) = &mut manifest {
        map.insert(keys::DEPENDENCIES.to_owned(), dependencies_value(blind));
        map.insert(keys::SOURCE_DIGEST.to_owned(), Value::String(blind.digest.clone()));
    }
    Ok(Stamped {
        index: new_index,
        manifest: format!("{}\n", pyjson::dumps_indented(&manifest)),
    })
}

/// Replaces `path`'s bytes through a temporary file beside it and a rename, keeping its permissions.
fn replace_file(path: &Path, text: &str) -> Result<()> {
    let name = path
        .file_name()
        .map(|n| n.to_string_lossy().into_owned())
        .unwrap_or_default();
    let temp = path.with_file_name(format!(".{name}{TEMP_INFIX}{}", std::process::id()));
    let put = || -> std::io::Result<()> {
        fs::write(&temp, text)?;
        fs::set_permissions(&temp, fs::metadata(path)?.permissions())?;
        fs::rename(&temp, path)
    };
    put().map_err(|e| {
        let _ = fs::remove_file(&temp);
        error::os(&e, Some(path))
    })
}

/// `numerics stamp`: see the module's docs.
pub fn run_stamp(repo: &Path, out: &mut dyn Write) -> Result<()> {
    let manifest = load_manifest(repo)?;
    let (saved, _) = saved_reads(&manifest)?;
    let reads = overall_digest(&saved);
    let raw = dependency_state(repo, &reads, raw_digest)?;
    let blind = dependency_state(repo, &reads, blind_digest)?;
    let index_path = repo.join(OUTPUT).join(INDEX_MODULE);
    match decide(&manifest, &raw, &blind) {
        Decision::Stale => error::value(STALE),
        Decision::Same => {
            verify_index(&py::read_text(&index_path)?, &blind.digest)?;
            say(out, SAME)
        }
        Decision::Stamp => {
            let manifest_path = repo.join(MANIFEST);
            let stamped = plan_stamp(&py::read_text(&manifest_path)?, &py::read_text(&index_path)?, &blind)?;
            replace_file(&index_path, &stamped.index)?;
            replace_file(&manifest_path, &stamped.manifest)?;
            let shown = blind.digest.get(..SHOWN_DIGITS).unwrap_or(&blind.digest);
            say(
                out,
                &format!(
                    "{STAMPED}: {} dependency digests, source digest {shown}",
                    blind.dependencies.len()
                ),
            )
        }
    }
}

#[cfg(test)]
mod tests {
    use super::*;
    use serde_json::json;
    use std::collections::BTreeMap;

    fn state(deps: &[(&str, &str)], digest: &str) -> State {
        State {
            dependencies: deps
                .iter()
                .map(|(k, v)| ((*k).to_owned(), (*v).to_owned()))
                .collect::<BTreeMap<_, _>>(),
            digest: digest.to_owned(),
        }
    }

    fn manifest_of(state: &State, format: i64) -> Value {
        json!({"formatVersion": format, "dependencies": dependencies_value(state), "sourceDigest": state.digest})
    }

    #[test]
    fn the_decision_follows_what_the_manifest_holds() {
        let raw = state(&[("a.luau", "r1"), ("b.py", "p")], "rd");
        let blind = state(&[("a.luau", "b1"), ("b.py", "p")], "bd");
        assert_eq!(
            decide(&manifest_of(&blind, FORMAT_VERSION), &raw, &blind),
            Decision::Same
        );
        assert_eq!(
            decide(&manifest_of(&raw, FORMAT_VERSION), &raw, &blind),
            Decision::Stamp
        );
        let stale = state(&[("a.luau", "old"), ("b.py", "p")], "od");
        assert_eq!(
            decide(&manifest_of(&stale, FORMAT_VERSION), &raw, &blind),
            Decision::Stale
        );
    }

    #[test]
    fn mixed_or_wrong_format_manifests_are_stale() {
        let raw = state(&[("a.luau", "r1")], "rd");
        let blind = state(&[("a.luau", "b1")], "bd");
        let mut mixed = manifest_of(&raw, FORMAT_VERSION);
        mixed[keys::SOURCE_DIGEST] = json!("bd");
        assert_eq!(decide(&mixed, &raw, &blind), Decision::Stale);
        let mut other = manifest_of(&blind, FORMAT_VERSION);
        other[keys::DEPENDENCIES] = dependencies_value(&raw);
        assert_eq!(decide(&other, &raw, &blind), Decision::Stale);
        assert_eq!(
            decide(&manifest_of(&raw, FORMAT_VERSION + 1), &raw, &blind),
            Decision::Stale
        );
        assert_eq!(
            decide(&manifest_of(&blind, FORMAT_VERSION + 1), &raw, &blind),
            Decision::Stale
        );
        assert_eq!(decide(&json!({}), &raw, &blind), Decision::Stale);
    }

    const OLD: &str = "aaaaaaaaaaaaaaaa";
    const NEW: &str = "bbbbbbbbbbbbbbbb";

    fn fixture(index: &str) -> (String, String) {
        let manifest = json!({
            "formatVersion": FORMAT_VERSION,
            "dependencies": {"a.luau": "r1"},
            "sourceDigest": OLD,
            "moduleBytes": 7,
            "modules": {
                "Index.luau": {"bytes": index.len(), "sha256": sha256_hex(index.as_bytes())},
                "Other.luau": {"bytes": 7, "sha256": "o"}
            },
            "tracks": [],
            "scale": 1.5
        });
        (format!("{}\n", pyjson::dumps_indented(&manifest)), index.to_owned())
    }

    fn index_text() -> String {
        format!("local Index = {{}}\n{}\nreturn Index\n", literal(OLD))
    }

    #[test]
    fn a_stamp_changes_only_the_digests_and_the_index_hash() {
        let (manifest_text, index) = fixture(&index_text());
        let blind = state(&[("a.luau", "b1")], NEW);
        let stamped = plan_stamp(&manifest_text, &index, &blind).unwrap_or_else(|e| panic!("{e}"));
        assert_eq!(stamped.index, index.replace(OLD, NEW));
        let after: Value = serde_json::from_str(&stamped.manifest).unwrap_or_else(|e| panic!("{e}"));
        let mut expected: Value = serde_json::from_str(&manifest_text).unwrap_or_else(|e| panic!("{e}"));
        expected[keys::DEPENDENCIES] = json!({"a.luau": "b1"});
        expected[keys::SOURCE_DIGEST] = json!(NEW);
        expected[keys::MODULES][INDEX_MODULE][keys::SHA256] = json!(sha256_hex(stamped.index.as_bytes()));
        assert_eq!(after, expected);
        assert_eq!(stamped.manifest, format!("{}\n", pyjson::dumps_indented(&expected)));
        verify_index(&stamped.index, NEW).unwrap_or_else(|e| panic!("{e}"));
    }

    #[test]
    fn a_stamp_refuses_what_it_cannot_prove() {
        let (manifest_text, index) = fixture(&index_text());
        let blind = state(&[("a.luau", "b1")], NEW);
        let refused = |manifest: &str, index: &str| plan_stamp(manifest, index, &blind).is_err();
        // Not the form Python writes.
        assert!(refused(&manifest_text.replace("  \"", "    \""), &index));
        assert!(refused(manifest_text.trim_end(), &index));
        // The literal absent, repeated, or the file changed since the manifest recorded it.
        assert!(refused(&manifest_text, "local Index = {}\n"));
        assert!(refused(&manifest_text, &format!("{index}{}\n", literal(OLD))));
        assert!(refused(&manifest_text, &format!("{index}-- more\n")));
        assert!(plan_stamp(&manifest_text, &index, &blind).is_ok());
        // A digest of another length would change the file's size.
        let longer = state(&[("a.luau", "b1")], "bbbbbbbbbbbbbbbbb");
        assert!(plan_stamp(&manifest_text, &index, &longer).is_err());
    }

    #[test]
    fn the_index_is_verified_against_a_digest() {
        let index = index_text();
        assert!(verify_index(&index, OLD).is_ok());
        assert!(verify_index(&index, NEW).is_err());
    }
}
