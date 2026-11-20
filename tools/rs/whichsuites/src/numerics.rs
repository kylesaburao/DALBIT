//! The numerics manifest's inputs (`numerics_inputs`), and the show inputs and the README's commands the reminder
//! (`numerics_lines`) reads: a read or parse error becomes its Python repr (OSError, ValueError, KeyError) in the
//! reminder, and a manifest of the wrong shape stops the run.

use std::collections::BTreeSet;

use crate::consts::{
    NUMERICS_DEPENDENCIES, NUMERICS_KIT_READS, NUMERICS_LIST_COMMENT, NUMERICS_MANIFEST, NUMERICS_README,
    NUMERICS_SHOW_INPUTS,
};
use crate::error::Error;
use crate::kitmap::sections::SECTION_DOT;
use crate::patterns::Patterns;
use crate::py::errors::{decode_strict, os_error_repr, str_repr};
use crate::py::json::{self, Value};
use crate::report::NumericsInputs;
use crate::tree::Tree;

/// The manifest's inputs (each its text, or None for a number, bool or null, which Python's set holds too), or the
/// repr of the error Python catches.
pub type Manifest = Result<Vec<Option<String>>, String>;

/// A strict read of a repo file (`open(path, encoding="utf-8").read()`), or the repr of Python's error.
fn read_text(tree: &Tree<'_>, path: &str) -> Result<String, String> {
    match tree.bytes(path) {
        Ok(bytes) => decode_strict(bytes),
        Err(error) => Err(os_error_repr(&error)),
    }
}

fn not_a_set(what: &str) -> Error {
    Error::ManifestType(what.to_owned())
}

/// `numerics_inputs`: `set(json.load(manifest)[NUMERICS_DEPENDENCIES])`.
pub fn numerics_inputs(tree: &Tree<'_>) -> Result<Manifest, Error> {
    let text = match read_text(tree, NUMERICS_MANIFEST) {
        Ok(text) => text,
        Err(repr) => return Ok(Err(repr)),
    };
    let value = match json::loads(&text) {
        Ok(value) => value,
        Err(error) => return Ok(Err(format!("JSONDecodeError({})", str_repr(&error.to_string())))),
    };
    if !matches!(value, Value::Object(_)) {
        return Err(not_a_set("the manifest is not an object"));
    }
    let Some(dependencies) = value.get(NUMERICS_DEPENDENCIES) else {
        return Ok(Err(format!("KeyError({})", str_repr(NUMERICS_DEPENDENCIES))));
    };
    let items = match dependencies {
        Value::Object(pairs) => pairs.iter().map(|(k, _)| Some(k.clone())).collect(),
        Value::Str(text) => text.chars().map(|c| Some(c.to_string())).collect(),
        Value::Array(items) => {
            let mut found = Vec::with_capacity(items.len());
            for item in items {
                match item {
                    Value::Str(text) => found.push(Some(text.clone())),
                    Value::Array(_) | Value::Object(_) => return Err(not_a_set("an input is unhashable")),
                    _ => found.push(None),
                }
            }
            found
        }
        _ => return Err(not_a_set("the dependencies are not a collection")),
    };
    Ok(Ok(items))
}

/// The Kit blocks the show compiler reads: the first key of each of the manifest's NUMERICS_KIT_READS paths
/// (`Kit.ClubLife.Cues` reads ClubLife), or None when the manifest or its reads can't be read.
pub fn show_kit_blocks(tree: &Tree<'_>) -> Option<BTreeSet<String>> {
    let value = json::loads(&read_text(tree, NUMERICS_MANIFEST).ok()?).ok()?;
    let Some(Value::Object(reads)) = value.get(NUMERICS_KIT_READS) else {
        return None;
    };
    let blocks = reads
        .iter()
        .filter_map(|(path, _)| path.split(SECTION_DOT).nth(1))
        .map(str::to_owned)
        .collect();
    Some(blocks)
}

/// The show inputs (NUMERICS_SHOW_INPUTS: only a change to one regenerates the numerics) and the README's commands for
/// `numerics_lines`.
pub fn read_numerics(tree: &Tree<'_>, p: &Patterns) -> Result<NumericsInputs, Error> {
    let inputs: BTreeSet<String> = match read_text(tree, NUMERICS_SHOW_INPUTS) {
        Ok(text) => text
            .lines()
            .map(str::trim)
            .filter(|line| !line.is_empty() && !line.starts_with(NUMERICS_LIST_COMMENT))
            .map(str::to_owned)
            .collect(),
        Err(repr) => return Ok(Err(repr)),
    };
    let readme = match read_text(tree, NUMERICS_README) {
        Ok(text) => text,
        Err(repr) => return Ok(Err(repr)),
    };
    let commands = p
        .numerics_command
        .find_iter(&readme)
        .map(|m| m.as_str().to_owned())
        .collect();
    Ok(Ok((inputs, commands)))
}
