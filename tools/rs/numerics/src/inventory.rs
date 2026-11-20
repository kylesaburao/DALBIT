//! The generated folder's inventory and the manifest's check of it (generate_numerics.py `directory_inventory` and
//! `verify_modules`): the generated folder holds exactly the manifest's modules, as regular files, each with its recorded size and sha256, and their total is the recorded `moduleBytes`.

use std::collections::BTreeMap;
use std::fs;
use std::path::Path;

use serde_json::Value;

use crate::deps::sha256_hex;
use crate::error::{self, Result};
use crate::names::{OUTPUT, keys};
use crate::py;

/// The generated folder's files and sizes by name, checked against the `expected` names: an unlisted file fails, and a
/// missing one unless `allow_missing` (a generation about to write them); a directory or link in it fails first, in the
/// folder's own order.
pub fn directory_inventory(output: &Path, expected: &[String], allow_missing: bool) -> Result<BTreeMap<String, u64>> {
    let mut actual = BTreeMap::new();
    if output.exists() {
        let entries = fs::read_dir(output).map_err(|e| error::os(&e, Some(output)))?;
        for entry in entries {
            let entry = entry.map_err(|e| error::os(&e, Some(output)))?;
            let path = entry.path();
            let name = entry.file_name().to_string_lossy().into_owned();
            let link = fs::symlink_metadata(&path).map_err(|e| error::os(&e, Some(&path)))?;
            if link.is_symlink() || path.is_dir() {
                return error::value(format!("unexpected generated directory/link: {name}"));
            }
            let size = fs::metadata(&path).map_err(|e| error::os(&e, Some(&path)))?.len();
            actual.insert(name, size);
        }
    }
    let extras: Vec<&str> = actual
        .keys()
        .filter(|n| !expected.contains(n))
        .map(String::as_str)
        .collect();
    let mut missing: Vec<&str> = expected
        .iter()
        .filter(|n| !actual.contains_key(*n))
        .map(String::as_str)
        .collect();
    missing.sort_unstable();
    missing.dedup();
    if !extras.is_empty() || (!missing.is_empty() && !allow_missing) {
        return error::value(format!(
            "generated directory inventory mismatch; unlisted={} missing={} actual_mapped_bytes={}; no files removed",
            py::repr_strs(&extras),
            py::repr_strs(&missing),
            actual.values().sum::<u64>()
        ));
    }
    Ok(actual)
}

/// generate_numerics.py `verify_modules`: the inventory, each module's size and digest, then the byte total.
pub fn verify_modules(repo: &Path, metadata: &Value) -> Result<u64> {
    let modules = py::get(metadata, keys::MODULES)?;
    let names: Vec<String> = py::iter(modules)?.iter().map(py::str_of).collect();
    let output = repo.join(OUTPUT);
    let actual = directory_inventory(&output, &names, false)?;
    for name in &names {
        let row = py::get(modules, name)?;
        let content = py::read_bytes(&output.join(name))?;
        if !py::eq(&Value::from(content.len()), py::get(row, keys::BYTES)?)
            || !py::eq(&Value::String(sha256_hex(&content)), py::get(row, keys::SHA256)?)
        {
            return error::value(format!("missing or modified numerical module: {name}"));
        }
    }
    let total: u64 = actual.values().sum();
    let recorded = match metadata {
        Value::Object(map) => map.get(keys::MODULE_BYTES).cloned().unwrap_or(Value::from(total)),
        _ => Value::from(total),
    };
    if !py::eq(&recorded, &Value::from(total)) {
        return error::value("generated mapped byte total does not match actual directory");
    }
    Ok(total)
}
