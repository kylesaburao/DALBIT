//! The check of the scene-numerics package against the show inputs (generate_numerics.py `check_package`'s steps,
//! with `check_mode`, `manifest_mode`, `compile_tracks`, `first_changed_read` and `validate`, its input comparison
//! narrowed to the show inputs), and the state hook ([`current_state`]) that prints what the check computes.
//!
//! The check: the manifest's Luau mode (a NOTE on native, refused under `--plain`); its format; each show data file
//! ([`show_inputs`]) against its saved digest in `dependencies` ([`is_current`]); the compiler's coverage run on the
//! saved read paths, whose current read digests must equal the saved ones path by path, and whose coverage must equal
//! the saved coverage; the saved tracks against that coverage; the scope; the modules. Then
//! `PASS scene numerical package: exact inputs, keys, scene stages and file hashes current`. The manifest's other
//! dependencies and its `sourceDigest` (and `Index.SourceDigest`, which `Index.luau`'s recorded hash covers) are not
//! compared: a change to code, Kit's text or the tools doesn't make the package stale.

use std::collections::BTreeMap;
use std::io::Write;
use std::path::Path;

use serde_json::Value;

use crate::compiler::{Compiler, say};
use crate::deps::{blind_digest, is_current, kit_files, show_inputs};
use crate::error::{self, Error, Result};
use crate::inventory::verify_modules;
use crate::kitreads::{KitText, read_digests};
use crate::names::{FIRST, FORMAT_VERSION, MANIFEST, MODE_COVERAGE, READ_PATH_SEPARATOR, SCOPE_ALL, SCOPE_FIRST, keys};
use crate::py;

/// The PASS line.
const PASS: &str = "PASS scene numerical package: exact inputs, keys, scene stages and file hashes current";

/// The manifest, decoded.
pub fn load_manifest(repo: &Path) -> Result<Value> {
    let text = py::read_text(&repo.join(MANIFEST))?;
    serde_json::from_str(&text).map_err(|e| Error::Value(e.to_string()))
}

/// generate_numerics.py `manifest_mode`: the recorded mode, native when none is recorded.
#[must_use]
pub fn manifest_mode(metadata: &Value) -> Value {
    metadata
        .get(keys::LUAU_MODE)
        .cloned()
        .unwrap_or_else(|| Value::String(luaubundle::MODE_NATIVE.to_owned()))
}

/// generate_numerics.py `check_mode`: a plain manifest passes; otherwise `--plain` fails and an everyday check notes it.
pub fn check_mode(metadata: &Value, plain: bool, out: &mut dyn Write) -> Result<()> {
    let mode = manifest_mode(metadata);
    if mode.as_str() == Some(luaubundle::MODE_PLAIN) {
        return Ok(());
    }
    let mode = py::str_of(&mode);
    if plain {
        return error::value(format!(
            "numerics generated on {mode} Luau; a delivery generates them with --plain"
        ));
    }
    say(
        out,
        &format!("NOTE scene numerical package: generated on {mode} Luau; a delivery regenerates it with --plain"),
    )
}

/// generate_numerics.py `compile_tracks` in coverage mode: the coverage records and `{read path: digest}` of Kit's
/// values at `read_paths`.
pub fn compile_coverage(
    repo: &Path,
    read_paths: &[String],
    plain: bool,
    out: &mut dyn Write,
) -> Result<(Vec<Value>, BTreeMap<String, String>)> {
    let joined = read_paths.join(READ_PATH_SEPARATOR);
    let compiler = Compiler::new(repo, plain)?;
    let records = compiler.run(None, &[MODE_COVERAGE, joined.as_str()], out)?;
    let mut coverage = Vec::new();
    let mut rows = Vec::new();
    for record in records.coverage {
        if py::contains(&record, keys::KIT_READS)? {
            rows.extend(py::iter(py::get(&record, keys::KIT_READS)?)?);
        } else {
            coverage.push(record);
        }
    }
    let files = kit_files(compiler.snapshot())?;
    let whole: String = files.iter().map(|(_, text)| text.as_str()).collect();
    let entry = files.first().map_or("", |(_, text)| text.as_str());
    let digests = read_digests(&rows, &KitText::new(entry, &whole), out)?;
    Ok((coverage, digests))
}

/// generate_numerics.py `first_changed_read`: the first path, sorted, whose digest differs from the saved one.
#[must_use]
pub fn first_changed_read(saved: &Value, current: &BTreeMap<String, String>) -> Option<String> {
    let saved_map = saved.as_object();
    let mut paths: Vec<&String> = saved_map.map(|m| m.keys().collect()).unwrap_or_default();
    paths.extend(current.keys());
    paths.sort();
    paths.dedup();
    paths
        .into_iter()
        .find(|path| {
            let before = saved_map.and_then(|m| m.get(*path));
            let now = current.get(*path).map(|d| Value::String(d.clone()));
            match (before, now) {
                (None, None) => false,
                (Some(a), Some(b)) => !py::eq(a, &b),
                _ => true,
            }
        })
        .cloned()
}

/// A `(venueId, trackKey)` pair the Python keeps as a tuple of strings.
fn pair(venue: &Value, key: &Value) -> Result<(String, String)> {
    match (venue.as_str(), key.as_str()) {
        (Some(v), Some(k)) => Ok((v.to_owned(), k.to_owned())),
        _ => Err(error::type_error(
            "'<' not supported between instances of a key that isn't str",
        )),
    }
}

/// generate_numerics.py `validate`: the tracks are exactly the coverage's keys (or the first song), each with its
/// coverage entry's scenes, duration and analysis revision and its venue's kind and versions.
pub fn validate(coverage: &[Value], tracks: &Value, first: bool) -> Result<()> {
    let mut expected = Vec::new();
    if first {
        expected.push((FIRST.0.to_owned(), FIRST.1.to_owned()));
    } else {
        for venue in coverage {
            let id = py::get(venue, keys::VENUE_ID)?;
            for key in py::iter(py::get(venue, keys::KEYS)?)? {
                expected.push(pair(id, &key)?);
            }
        }
    }
    let tracks = py::iter(tracks)?;
    let mut actual = Vec::new();
    for track in &tracks {
        actual.push((
            py::get(track, keys::VENUE_ID)?.clone(),
            py::get(track, keys::TRACK_KEY)?.clone(),
        ));
    }
    let in_actual = |(v, k): &(String, String)| {
        actual
            .iter()
            .any(|(a, b)| py::eq(a, &Value::String(v.clone())) && py::eq(b, &Value::String(k.clone())))
    };
    let in_expected = |(a, b): &(Value, Value)| {
        expected
            .iter()
            .any(|(v, k)| a.as_str() == Some(v) && b.as_str() == Some(k))
    };
    if !expected.iter().all(in_actual) || !actual.iter().all(in_expected) {
        let mut absent: Vec<(String, String)> = expected.iter().filter(|p| !in_actual(p)).cloned().collect();
        absent.sort();
        absent.dedup();
        return error::value(format!(
            "missing/extra shipped numerical keys: {}",
            py::repr_pairs(&absent)
        ));
    }
    let mut venues: Vec<(&Value, &Value)> = Vec::new();
    for venue in coverage {
        let id = py::get(venue, keys::VENUE_ID)?;
        venues.retain(|(other, _)| !py::eq(other, id));
        venues.push((id, venue));
    }
    for track in &tracks {
        check_track(track, &venues)?;
    }
    Ok(())
}

/// One track against its venue's coverage entry (the body of `validate`'s last loop).
fn check_track(track: &Value, venues: &[(&Value, &Value)]) -> Result<()> {
    let id = py::get(track, keys::VENUE_ID)?;
    let Some((_, venue)) = venues.iter().find(|(other, _)| py::eq(other, id)) else {
        return Err(Error::Key(py::repr(id)));
    };
    let key = py::get(track, keys::TRACK_KEY)?;
    let required = py::get_by(py::get(venue, keys::TRACKS)?, key)?;
    let name = || {
        key.as_str().map(str::to_owned).ok_or_else(|| {
            error::type_error(&format!(
                "can only concatenate str (not \"{}\") to str",
                py::type_name(key)
            ))
        })
    };
    if !py::eq(py::get(track, keys::SCENES)?, py::get(required, keys::SCENES)?) {
        return error::value(format!("missing/extra numerical scene-stage data: {}", name()?));
    }
    for field in keys::TRACK_FIELDS {
        if !py::eq(py::get(track, field)?, py::get(required, field)?) {
            return error::value(format!("stale numerical track input: {}/{field}", name()?));
        }
    }
    for field in keys::VERSION_FIELDS {
        if !py::eq(py::get(track, field)?, py::get(venue, field)?) {
            return error::value(format!("incompatible numerical data version: {field}"));
        }
    }
    Ok(())
}

/// The saved Kit reads (`metadata.get('kitReads', {})`) and their paths, sorted.
pub(crate) fn saved_reads(metadata: &Value) -> Result<(Value, Vec<String>)> {
    let saved = match metadata {
        Value::Object(map) => map
            .get(keys::KIT_READS)
            .cloned()
            .unwrap_or(Value::Object(serde_json::Map::new())),
        other => {
            return Err(error::type_error(&format!(
                "'{}' object has no attribute 'get'",
                py::type_name(other)
            )));
        }
    };
    let mut paths: Vec<String> = py::iter(&saved)?.iter().map(py::str_of).collect();
    paths.sort();
    Ok((saved, paths))
}

/// The first show data file whose saved digest is missing or not current, in the list's order.
pub fn first_stale_input(repo: &Path, metadata: &Value) -> Result<Option<String>> {
    let saved = py::get(metadata, keys::DEPENDENCIES)?;
    for path in show_inputs(repo)? {
        let bytes = py::read_bytes(&repo.join(&path))?;
        let current = saved
            .get(&path)
            .and_then(Value::as_str)
            .is_some_and(|digest| is_current(digest, &path, &bytes));
        if !current {
            return Ok(Some(path));
        }
    }
    Ok(None)
}

/// The check (see the module's docs).
pub fn check_package(repo: &Path, first: bool, plain: bool, out: &mut dyn Write) -> Result<()> {
    let metadata = load_manifest(repo)?;
    check_mode(&metadata, plain, out)?;
    let (saved, paths) = saved_reads(&metadata)?;
    if !py::eq(py::get(&metadata, keys::FORMAT_VERSION)?, &Value::from(FORMAT_VERSION)) {
        return error::value("stale numerical package format; regenerate saved scene data");
    }
    if let Some(path) = first_stale_input(repo, &metadata)? {
        return error::value(format!(
            "stale numerical show input: {path}; regenerate saved scene data"
        ));
    }
    let (coverage, current) = compile_coverage(repo, &paths, plain, out)?;
    if let Some(path) = first_changed_read(&saved, &current) {
        return error::value(format!("stale numerical Kit read: {path}; regenerate saved scene data"));
    }
    if !py::eq(&Value::Array(coverage.clone()), py::get(&metadata, keys::COVERAGE)?) {
        return error::value("stale numerical key/scene-stage inventory");
    }
    validate(&coverage, py::get(&metadata, keys::TRACKS)?, first)?;
    let scope = if first { SCOPE_FIRST } else { SCOPE_ALL };
    if !py::eq(py::get(&metadata, keys::SCOPE)?, &Value::String(scope.to_owned())) {
        return error::value("first-song numerical experiment is not publish coverage");
    }
    verify_modules(repo, &metadata)?;
    say(out, PASS)
}

/// The state hook: what the check computes from this tree and the saved Kit read paths, as one JSON object
/// `{"dependencies": ..., "kitReads": ...}`: each show data file's comment-blind digest, and the current digest of each
/// saved read path (by the compiler's coverage run), to compare with the manifest's saved values.
pub fn current_state(repo: &Path, plain: bool, out: &mut dyn Write) -> Result<Value> {
    let metadata = load_manifest(repo)?;
    let (_, paths) = saved_reads(&metadata)?;
    let mut inputs = serde_json::Map::new();
    for path in show_inputs(repo)? {
        let digest = blind_digest(&path, &py::read_bytes(&repo.join(&path))?);
        inputs.insert(path, Value::String(digest));
    }
    let (_, current) = compile_coverage(repo, &paths, plain, out)?;
    let reads = Value::Object(current.into_iter().map(|(k, v)| (k, Value::String(v))).collect());
    let mut map = serde_json::Map::new();
    map.insert(keys::DEPENDENCIES.to_owned(), Value::Object(inputs));
    map.insert(keys::KIT_READS.to_owned(), reads);
    Ok(Value::Object(map))
}
